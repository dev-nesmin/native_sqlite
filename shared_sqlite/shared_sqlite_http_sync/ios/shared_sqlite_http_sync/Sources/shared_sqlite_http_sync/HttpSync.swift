import BackgroundTasks
import Foundation
import Network
import UIKit
import shared_sqlite_ios

/// A stored sync plan. The engine renews its tokens, so it is shared.
final class HttpSyncPlan {
    private let lock = NSLock()
    private var stored: [String: Any]
    init(_ values: [String: Any]) { stored = values }

    var values: [String: Any] {
        get {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            stored = newValue
        }
    }

    func flag(_ key: String) -> Bool { values[key] as? Bool ?? false }
    var tables: [[String: Any]] { values["tables"] as? [[String: Any]] ?? [] }
}

/// Runs the syncs that Dart's `HttpSync.start` set up, with or without Flutter.
///
/// Changes made through the generated helpers or `SharedSqliteManager` are sent
/// automatically. After raw writes, call `SharedSqliteManager.notifyChanges`.
public final class HttpSync: SharedSqliteChangeListener {
    public static let shared = HttpSync()

    /// The background task to allow in Info.plist, see `registerBackgroundTask`.
    public static let backgroundTaskIdentifier = "dev.nesmin.shared-sqlite.http-sync"

    /// Marks the thread that reports the changes a sync made itself.
    private static let ownerKey = "dev.nesmin.shared_sqlite.http_sync.owner"

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "dev.nesmin.shared_sqlite.http_sync", qos: .utility)
    private let monitor = NWPathMonitor()
    private var isActivated = false
    private var isOnline = true
    private var hasBackgroundTask = false
    private var plans: [String: HttpSyncPlan] = [:]
    private var runLocks: [String: NSLock] = [:]
    private var scheduled: Set<String> = []
    private var failures: [String: Int] = [:]
    private var retries: [String: DispatchWorkItem] = [:]
    private var timers: [String: DispatchSourceTimer] = [:]

    private init() {}

    /// Lets iOS sync while the app is closed. Call it in the app delegate's
    /// `didFinishLaunchingWithOptions`, add `backgroundTaskIdentifier` to
    /// `BGTaskSchedulerPermittedIdentifiers` and `fetch` to `UIBackgroundModes`.
    public static func registerBackgroundTask() {
        shared.hasBackgroundTask = BGTaskScheduler.shared.register(
            forTaskWithIdentifier: backgroundTaskIdentifier, using: shared.queue
        ) { task in
            shared.scheduleBackgroundTask()
            task.expirationHandler = {
                shared.locked { Array(shared.plans.values) }.forEach { HttpSyncEngine.cancel($0) }
            }
            let names = shared.locked { Array(shared.plans.keys) }
            for name in names { shared.runAutomatic(name, pull: true) }
            task.setTaskCompleted(success: true)
        }
        shared.activate()
    }

    /// Sends the waiting changes of the database `name` and, if `pull`, fetches
    /// the server's. Blocks until done, so call it from a background queue.
    ///
    /// Returns the problem that ended it early, or nil. Does nothing if
    /// `HttpSync.start` never ran for this database.
    @discardableResult
    public func sync(name: String, pull: Bool = true) -> String? {
        activate()
        return run(name, pull: pull, automatic: false)?.message
    }

    // MARK: Setup

    func activate() {
        lock.lock()
        defer { lock.unlock() }
        if isActivated { return }
        isActivated = true
        for name in HttpSyncStore.names() {
            if let values = HttpSyncStore.read(name) { plans[name] = HttpSyncPlan(values) }
        }
        SharedSqliteManager.shared.addChangeListener(self)
        monitor.pathUpdateHandler = { [weak self] path in self?.connectionChanged(path) }
        monitor.start(queue: queue)
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil
        ) { [weak self] _ in self?.scheduleBackgroundTask() }
    }

    func start(_ name: String, _ values: [String: Any]) throws {
        activate()
        var values = values
        let configured = (values["auth"] as? [String: Any]).flatMap {
            try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys).base64EncodedString()
        }
        values["configuredAuth"] = configured
        let previous = try locked { () -> HttpSyncPlan? in
            let previous = plans[name]
            // Keeps renewed tokens if the app starts again with the same old ones.
            if let configured, let previous, previous.values["configuredAuth"] as? String == configured {
                values["auth"] = previous.values["auth"]
            }
            try HttpSyncStore.write(name, values)
            plans[name] = HttpSyncPlan(values)
            failures[name] = nil
            retries.removeValue(forKey: name)?.cancel()
            timers.removeValue(forKey: name)?.cancel()
            guard let interval = (values["intervalSeconds"] as? NSNumber)?.doubleValue else { return previous }
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + interval, repeating: interval)
            timer.setEventHandler { [weak self] in self?.runAutomatic(name, pull: true) }
            timer.resume()
            timers[name] = timer
            return previous
        }
        if let previous { HttpSyncEngine.cancel(previous) }
    }

    func stop(_ name: String) {
        let plan = locked { () -> HttpSyncPlan? in
            retries.removeValue(forKey: name)?.cancel()
            timers.removeValue(forKey: name)?.cancel()
            HttpSyncStore.remove(name)
            return plans.removeValue(forKey: name)
        }
        if let plan { HttpSyncEngine.cancel(plan) }
        // Waits for a running sync, which ends before its next request.
        let runLock = runLock(name)
        runLock.lock()
        runLock.unlock()
    }

    func plan(_ name: String) -> HttpSyncPlan? { locked { plans[name] } }

    /// Stores the tokens that `plan` renewed, unless its sync was stopped. Runs
    /// under the lock of `stop`, so nothing is stored again after it.
    private func saveTokens(_ name: String, _ plan: HttpSyncPlan) throws {
        try locked {
            guard let current = plans[name] else { return }
            if current !== plan {
                // Started again meanwhile; other configured tokens win.
                guard current.values["configuredAuth"] as? String == plan.values["configuredAuth"] as? String
                else { return }
                current.values["auth"] = plan.values["auth"]
            }
            try HttpSyncStore.write(name, current.values)
        }
    }

    // MARK: Running

    @discardableResult
    func run(_ name: String, pull: Bool, automatic: Bool) -> SyncStopped? {
        // Asks iOS for time to finish if the user leaves the app meanwhile.
        var task = UIBackgroundTaskIdentifier.invalid
        let taskLock = NSLock()
        func endTask() {
            taskLock.lock()
            defer { taskLock.unlock() }
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
            task = .invalid
        }
        task = UIApplication.shared.beginBackgroundTask(withName: "http-sync") { [weak self] in
            if let plan = self?.plan(name) { HttpSyncEngine.cancel(plan) }
            endTask()
        }
        defer { endTask() }

        let runLock = runLock(name)
        runLock.lock()
        defer { runLock.unlock() }
        guard let plan = plan(name) else { return nil }
        let engine = HttpSyncEngine(
            plan: plan,
            automatic: automatic,
            isActive: { [weak self] in self?.plan(name) === plan },
            saveTokens: { [weak self] in try self?.saveTokens(name, plan) },
            notify: { tables in
                Thread.current.threadDictionary[Self.ownerKey] = true
                SharedSqliteManager.shared.notifyChanges(name: name, tables: tables)
                Thread.current.threadDictionary.removeObject(forKey: Self.ownerKey)
            }
        )
        let stopped = engine.run(pull: pull)
        if stopped?.retry == true, plan.flag("autoSync") {
            retryLater(name, pull: pull, after: stopped?.retryAfter)
        } else {
            locked { failures[name] = nil }
        }
        return stopped
    }

    private func runAutomatic(_ name: String, pull: Bool) {
        locked { retries.removeValue(forKey: name)?.cancel() }
        guard let plan = plan(name) else { return }
        if !pull, !HttpSyncEngine.hasPending(plan) { return }
        run(name, pull: pull, automatic: true)
    }

    private func retryLater(_ name: String, pull: Bool, after: TimeInterval?) {
        locked {
            let count = failures[name] ?? 0
            failures[name] = min(count + 1, 6)
            let work = DispatchWorkItem { [weak self] in self?.runAutomatic(name, pull: pull) }
            retries.removeValue(forKey: name)?.cancel()
            retries[name] = work
            let delay = after ?? min(300, 5 * pow(2, Double(count)))
            queue.asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    private func connectionChanged(_ path: NWPath) {
        let wasOnline = isOnline
        isOnline = path.status == .satisfied
        guard isOnline, !wasOnline else { return }
        for name in locked({ Array(retries.keys) }) { runAutomatic(name, pull: true) }
    }

    public func databaseDidChange(name: String, tables: Set<String>) {
        if Thread.current.threadDictionary[Self.ownerKey] != nil { return }
        locked {
            guard let plan = plans[name], plan.flag("autoSync"),
                  // While a retry is planned, the server or connection is down.
                  retries[name] == nil,
                  tables.isEmpty || plan.tables.contains(where: {
                      $0["push"] as? Bool == true && tables.contains($0["name"] as? String ?? "")
                  }),
                  scheduled.insert(name).inserted else { return }
            // The short delay lets a burst of writes share one run.
            queue.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.locked { _ = self?.scheduled.remove(name) }
                self?.runAutomatic(name, pull: false)
            }
        }
    }

    private func scheduleBackgroundTask() {
        guard hasBackgroundTask, !locked({ plans.isEmpty }) else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private func runLock(_ name: String) -> NSLock {
        locked {
            if let existing = runLocks[name] { return existing }
            let created = NSLock()
            runLocks[name] = created
            return created
        }
    }

    private func locked<T>(_ action: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try action()
    }
}
