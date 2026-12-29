import Flutter
@testable import shared_sqlite_ios
import UIKit
import XCTest

@testable import Runner

private final class ChangeRecorder: SharedSqliteChangeListener {
  let name: String
  private var changes: [Set<String>] = []

  init(name: String) { self.name = name }

  func databaseDidChange(name: String, tables: Set<String>) {
    if name == self.name { changes.append(tables) }
  }

  func reported() -> [Set<String>] {
    defer { changes = [] }
    return changes
  }
}

class RunnerTests: XCTestCase {
  private func openTestDatabase(_ name: String, busyTimeout: Int = 5_000) throws {
    try? SharedSqliteManager.shared.deleteDatabase(name: name)
    _ = try SharedSqliteManager.shared.openDatabase(config: DatabaseConfig(
      name: name,
      onCreate: ["CREATE TABLE a (id INTEGER PRIMARY KEY)"],
      busyTimeout: busyTimeout
    ))
  }

  private func countRows(_ name: String) throws -> Int64? {
    let result = try SharedSqliteManager.shared.query(name: name, sql: "SELECT COUNT(*) FROM a")
    return (result["rows"] as! [[Any?]])[0][0] as? Int64
  }

  func testNativeCallsWaitForFluttersTransaction() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "waiting_xctest"
      try self.openTestDatabase(name)
      defer { try? manager.deleteDatabase(name: name) }

      try manager.beginTransaction(name: name, transactionId: "flutter")
      DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
        _ = try? manager.insert(
          name: name, table: "a", values: ["id": 1], transactionId: "flutter")
        try? manager.endTransaction(name: name, transactionId: "flutter", commit: true)
      }
      _ = try manager.insert(name: name, table: "a", values: ["id": 2])
      try manager.transaction(name: name) { transaction in
        _ = try transaction.insert(table: "a", values: ["id": 3])
        // The transaction's own thread takes part in it.
        _ = try manager.insert(name: name, table: "a", values: ["id": 4])
        XCTAssertThrowsError(try manager.transaction(name: name) { _ in })
      }
      XCTAssertEqual(try self.countRows(name), 4)
    }
  }

  func testWaitingGivesUpAfterTheBusyTimeout() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "timeout_xctest"
      try self.openTestDatabase(name, busyTimeout: 100)
      defer { try? manager.deleteDatabase(name: name) }
      try manager.beginTransaction(name: name, transactionId: "flutter")
      XCTAssertThrowsError(try manager.insert(name: name, table: "a", values: ["id": 1])) {
        XCTAssertEqual(($0 as NSError).code, 5)
      }
      try manager.endTransaction(name: name, transactionId: "flutter", commit: false)
    }
  }

  func testIsolatesTakeTurnsAndAnEndedOneIsRolledBack() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "isolates_xctest"
      try self.openTestDatabase(name)
      defer { try? manager.deleteDatabase(name: name) }
      let replies = DispatchSemaphore(value: 0)
      let secondReplies = DispatchSemaphore(value: 0)
      let first = SharedSqliteBridge { id, _ in
        if id >= 0 { replies.signal() }
      }
      let second = SharedSqliteBridge { id, _ in if id >= 0 { secondReplies.signal() } }

      var owner: SharedSqliteOwner? = SharedSqliteOwner(bridge: first)
      XCTAssertNotNil(owner)

      first.beginTransaction(id: 1, name: name, transactionId: "one")
      second.execute(
        id: 1, name: name, sql: "INSERT INTO a VALUES (2)", arguments: nil, transactionId: nil)
      first.execute(
        id: 2, name: name, sql: "INSERT INTO a VALUES (1)", arguments: nil, transactionId: "one")
      XCTAssertEqual(replies.wait(timeout: .now() + 3), .success)
      XCTAssertEqual(replies.wait(timeout: .now() + 3), .success)
      XCTAssertEqual(secondReplies.wait(timeout: .now() + 0.2), .timedOut)
      first.endTransaction(id: 3, name: name, transactionId: "one", commit: true)
      XCTAssertEqual(secondReplies.wait(timeout: .now() + 3), .success)
      XCTAssertEqual(try self.countRows(name), 2)

      XCTAssertEqual(replies.wait(timeout: .now() + 3), .success)
      first.beginTransaction(id: 4, name: name, transactionId: "two")
      XCTAssertEqual(replies.wait(timeout: .now() + 3), .success)
      owner = nil
      XCTAssertEqual(
        try manager.execute(name: name, sql: "INSERT INTO a VALUES (3)"), 1)
      XCTAssertEqual(try self.countRows(name), 3)
    }
  }

  func testCommittedWritesAreReportedToListeners() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "changes_xctest"
      try? manager.deleteDatabase(name: name)
      defer { try? manager.deleteDatabase(name: name) }
      let recorder = ChangeRecorder(name: name)
      manager.addChangeListener(recorder)
      _ = try manager.openDatabase(config: DatabaseConfig(
        name: name,
        onCreate: [
          "CREATE TABLE a (id INTEGER PRIMARY KEY)",
          "CREATE TABLE b (id INTEGER PRIMARY KEY)",
        ]
      ))

      _ = try manager.insert(name: name, table: "a", values: ["id": 1])
      XCTAssertEqual(recorder.reported(), [["a"]])
      _ = try manager.update(
        name: name, table: "a", values: ["id": 2], whereClause: "id = ?", whereArgs: [1])
      XCTAssertEqual(recorder.reported(), [["a"]])
      _ = try manager.delete(name: name, table: "a", whereClause: "id = ?", whereArgs: [99])
      _ = try manager.query(name: name, sql: "SELECT * FROM a")
      XCTAssertEqual(recorder.reported(), [])
      _ = try manager.execute(name: name, sql: "INSERT INTO b VALUES (1)")
      XCTAssertEqual(recorder.reported(), [[]])

      try manager.transaction(name: name) { transaction in
        _ = try transaction.insert(table: "a", values: ["id": 3])
        _ = try transaction.insert(table: "b", values: ["id": 3])
        XCTAssertEqual(recorder.reported(), [])
      }
      XCTAssertEqual(recorder.reported(), [["a", "b"]])
      XCTAssertThrowsError(
        try manager.transaction(name: name) { transaction in
          _ = try transaction.insert(table: "a", values: ["id": 4])
          throw NSError(domain: "rollback", code: 1)
        })
      XCTAssertEqual(recorder.reported(), [])
    }
  }

  func testSharedSqliteManagerOpenMigrateBindAndErrors() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "manager_xctest"
      try? manager.deleteDatabase(name: name)
      defer { try? manager.deleteDatabase(name: name) }

      let create = "CREATE TABLE values_test (id INTEGER PRIMARY KEY, text_value TEXT, payload BLOB)"
      let first = DatabaseConfig(
        name: name,
        onCreate: [create],
        enableWAL: false
      )
      let path = try manager.openDatabase(config: first)
      XCTAssertTrue(path.hasSuffix("/\(name).db"))
      XCTAssertEqual(
        try manager.execute(
          name: name,
          sql: "INSERT INTO values_test (id, text_value, payload) VALUES (?, ?, ?)",
          arguments: [1, "before\0after", Data()]
        ),
        1
      )

      let result = try manager.query(
        name: name,
        sql: "SELECT text_value, payload FROM values_test WHERE id = ?",
        arguments: [1]
      )
      let row = (result["rows"] as! [[Any?]]).first!
      XCTAssertEqual(row[0] as? String, "before\0after")
      XCTAssertEqual(row[1] as? Data, Data())

      let busy = try manager.query(name: name, sql: "PRAGMA busy_timeout")
      XCTAssertEqual((busy["rows"] as! [[Any?]])[0][0] as? Int64, 5_000)
      let journal = try manager.query(name: name, sql: "PRAGMA journal_mode")
      XCTAssertEqual((journal["rows"] as! [[Any?]])[0][0] as? String, "delete")
      XCTAssertEqual(try manager.execute(name: name, sql: "SELECT 1"), 0)
      XCTAssertThrowsError(try manager.execute(name: name, sql: "SELEC broken"))
      try manager.closeDatabase(name: name)

      let second = DatabaseConfig(
        name: name,
        version: 2,
        onCreate: [create],
        enableWAL: false,
        migrations: [
          2: ["ALTER TABLE values_test ADD COLUMN added INTEGER"]
        ]
      )
      _ = try manager.openDatabase(config: second)
      let version = try manager.query(name: name, sql: "PRAGMA user_version")
      XCTAssertEqual((version["rows"] as! [[Any?]])[0][0] as? Int64, 2)

      _ = try manager.insert(name: name, table: "values_test", values: ["id": 2])
      XCTAssertEqual(
        try manager.delete(name: name, table: "values_test", whereClause: ""),
        2
      )
      XCTAssertThrowsError(
        try manager.delete(name: name, table: "values_test", whereArgs: [1])
      )
    }
  }

  func testNegativeDatabaseVersionIsRejected() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "negative_version_xctest"
      try? manager.deleteDatabase(name: name)
      defer { try? manager.deleteDatabase(name: name) }

      let config = DatabaseConfig(name: name, enableWAL: false)
      _ = try manager.openDatabase(config: config)
      _ = try manager.execute(name: name, sql: "PRAGMA user_version = -2147483648")
      try manager.closeDatabase(name: name)

      XCTAssertThrowsError(try manager.openDatabase(config: config))
    }
  }

  func testGeneratedBatchesOwnTheirTransaction() throws {
    try onBackground {
      let manager = SharedSqliteManager.shared
      let name = "batch_xctest"
      try? manager.deleteDatabase(name: name)
      defer { try? manager.deleteDatabase(name: name) }
      _ = try manager.openDatabase(
        config: DatabaseConfig(
          name: name,
          onCreate: [UserSchema.createTableSql],
          enableWAL: false,
          busyTimeout: 100
        )
      )

      func user(_ email: String, id: Int64? = nil) -> User {
        User(id: id, name: "Ada", email: email, age: 36, isActive: true, createdAt: Date())
      }
      let helper = UserHelper(databaseName: name)
      let ids = try helper.insertBatch([user("a@example.com"), user("b@example.com")])
      XCTAssertEqual(ids.count, 2)
      XCTAssertEqual(try helper.updateBatch([user("c@example.com", id: ids[0])]), 1)

      // The duplicate email fails the batch, which must undo its first row.
      XCTAssertThrowsError(
        try helper.insertBatch([user("d@example.com"), user("b@example.com")])
      )
      XCTAssertEqual(try helper.sum(column: "age"), 72)
      XCTAssertEqual(try helper.insert(user("e@example.com", id: 42)), 42)
      XCTAssertEqual(try helper.delete(id: 42), 1)
      XCTAssertEqual(try helper.findAll().map(\.email).sorted(), ["b@example.com", "c@example.com"])

      // A batch must not join another transaction, but wait and then give up.
      try manager.beginTransaction(name: name, transactionId: "other")
      XCTAssertThrowsError(try helper.deleteBatch(ids: ids))
      try manager.endTransaction(name: name, transactionId: "other", commit: false)
      XCTAssertEqual(try helper.deleteBatch(ids: ids), 2)
    }
  }

  private func onBackground<T>(_ operation: @escaping () throws -> T) throws -> T {
    var outcome: Result<T, Error>!
    let finished = DispatchSemaphore(value: 0)
    DispatchQueue.global(qos: .userInitiated).async {
      outcome = Result { try operation() }
      finished.signal()
    }
    finished.wait()
    return try outcome.get()
  }
}
