import CryptoKit
import Foundation
import Security

/**
 * Encrypts the values of `@Encrypted` fields. The generated helpers call it;
 * use it yourself for such columns in your own SQL.
 *
 * Values are encrypted with AES-256-GCM. The key is random, created on first
 * use and kept in the Keychain of this device, where it can be read after the
 * first unlock. It is not part of backups, so a database restored on another
 * device can't be decrypted there.
 */
public final class SharedSqliteCipher {
    /// The `NSError` code for a stored value that can't be decrypted on this
    /// device, now or later.
    public static let unreadableValue = -2

    private static let service = "dev.nesmin.shared_sqlite.encryption"
    private static let lock = NSLock()
    private static var keys: [String: SymmetricKey] = [:]

    // The stored form: version, nonce, then the encrypted type and value. The
    // Kotlin implementation uses the same.
    private static let version: UInt8 = 1
    private static let headerSize = 13
    private static let tagSize = 16
    private enum Kind: UInt8 {
        case integer = 1, real, text, blob
    }

    private let appGroup: String?

    /// Uses the key of `appGroup`, which an app and its extensions share, or
    /// the app's own key. Pass the `iosAppGroup` of the database.
    public init(appGroup: String? = nil) {
        self.appGroup = appGroup
    }

    /// Returns the encrypted form of a number, `Bool`, `String` or `Data`,
    /// which has to be stored as it is. Nil stays nil.
    public func encrypt(_ value: Any?) throws -> Data? {
        let kind: Kind
        let bytes: Data
        switch SharedSqliteManager.unwrap(value) {
        case nil:
            return nil
        case let text as String:
            (kind, bytes) = (.text, Data(text.utf8))
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                (kind, bytes) = (.integer, Self.encode(number.boolValue ? 1 : 0))
            } else if CFNumberIsFloatType(number) {
                (kind, bytes) = (.real, Self.encode(number.doubleValue.bitPattern))
            } else {
                (kind, bytes) = (.integer, Self.encode(UInt64(bitPattern: number.int64Value)))
            }
        case let data as Data:
            (kind, bytes) = (.blob, data)
        case let value?:
            throw Self.error("A \(type(of: value)) cannot be encrypted")
        }
        guard let key = try key(create: true) else { throw keychainError(errSecItemNotFound) }
        let box = try AES.GCM.seal(Data([kind.rawValue]) + bytes, using: key)
        return Data([Self.version]) + Data(box.nonce) + box.ciphertext + box.tag
    }

    /// Returns the `Int64`, `Double`, `String` or `Data` in `stored`.
    public func decrypt(_ stored: Any?) throws -> Any? {
        guard let stored = SharedSqliteManager.unwrap(stored) else { return nil }
        guard let data = (stored as? Data).map({ Data($0) }),
              data.count > Self.headerSize + Self.tagSize, data[0] == Self.version else {
            throw Self.error("An encrypted column contains a value that is not encrypted. "
                + "Write it with the generated code or encrypt it first.", code: Self.unreadableValue)
        }
        guard let key = try key(create: false),
              let box = try? AES.GCM.SealedBox(
                nonce: AES.GCM.Nonce(data: data[1..<Self.headerSize]),
                ciphertext: data[Self.headerSize..<(data.count - Self.tagSize)],
                tag: data[(data.count - Self.tagSize)...]
              ),
              let plain = try? AES.GCM.open(box, using: key) else {
            throw Self.error(Self.keyLost, code: Self.unreadableValue)
        }
        let bytes = Data(plain.dropFirst())
        switch plain.first.flatMap(Kind.init) {
        case .integer: return Int64(bitPattern: Self.decode(bytes))
        case .real: return Double(bitPattern: Self.decode(bytes))
        case .text: return String(decoding: bytes, as: UTF8.self)
        case .blob: return bytes
        case nil: throw Self.error("Unknown encrypted value", code: Self.unreadableValue)
        }
    }

    private static func encode(_ bits: UInt64) -> Data {
        withUnsafeBytes(of: bits.bigEndian) { Data($0) }
    }

    private static func decode(_ bytes: Data) -> UInt64 {
        bytes.reduce(0) { $0 << 8 | UInt64($1) }
    }

    private static let keyLost = "An encrypted value cannot be decrypted. It was changed, or "
        + "encrypted with a key this device does not have, for example because the database "
        + "comes from a backup of another device."

    private static func error(_ message: String, code: Int = -1) -> NSError {
        NSError(domain: "SharedSqlite", code: code, userInfo: [NSLocalizedDescriptionKey: message])
    }

    // MARK: - Key

    /// Returns the key, or nil if there is none and it shouldn't be created.
    private func key(create: Bool) throws -> SymmetricKey? {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        let id = appGroup ?? ""
        if let key = Self.keys[id] { return key }
        var key = try read()
        if key == nil, create {
            let new = SymmetricKey(size: .bits256)
            // Another process may have added its key meanwhile, which then counts.
            key = try add(new) ? new : read()
        }
        Self.keys[id] = key
        return key
    }

    private func read() throws -> SymmetricKey? {
        var query = item()
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else {
            throw keychainError(status)
        }
        return SymmetricKey(data: data)
    }

    private func add(_ key: SymmetricKey) throws -> Bool {
        var query = item()
        query[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecDuplicateItem { return false }
        guard status == errSecSuccess else { throw keychainError(status) }
        return true
    }

    private func item() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: appGroup ?? "app",
        ]
        if let appGroup { query[kSecAttrAccessGroup as String] = appGroup }
        return query
    }

    private func keychainError(_ status: OSStatus) -> NSError {
        Self.error(status == errSecInteractionNotAllowed
            ? "The encryption key is not available before the device is unlocked for the first time"
            : "The Keychain refused the encryption key (\(status))")
    }
}
