package dev.nesmin.shared_sqlite

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.security.GeneralSecurityException
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/** A stored value can't be decrypted on this device, now or later. */
class UnreadableValueException internal constructor(message: String, cause: Throwable? = null) :
    IllegalStateException(message, cause)

/**
 * Encrypts the values of `@Encrypted` fields. The generated helpers call it;
 * use it yourself for such columns in your own SQL.
 *
 * Values are encrypted with AES-256-GCM. The key is random, created on first
 * use and stored in the app's private files, itself encrypted by a key that
 * never leaves the Android Keystore. It is not part of backups, so a database
 * restored on another device can't be decrypted there.
 */
class SharedSqliteCipher internal constructor(private val context: Context) {
    /**
     * Returns the encrypted form of a Long, Double, String, ByteArray or
     * Boolean, which has to be stored as it is. Null stays null.
     */
    fun encrypt(value: Any?): ByteArray? {
        val plain = when (value) {
            null -> return null
            is Boolean -> number(INTEGER, if (value) 1L else 0L)
            is Long, is Int, is Short, is Byte -> number(INTEGER, (value as Number).toLong())
            is Double, is Float ->
                number(REAL, (value as Number).toDouble().toRawBits())
            is String -> byteArrayOf(TEXT) + value.toByteArray()
            is ByteArray -> byteArrayOf(BLOB) + value
            else -> throw IllegalArgumentException(
                "A ${value.javaClass.simpleName} cannot be encrypted",
            )
        }
        val cipher = checkNotNull(ciphers.get())
        cipher.init(Cipher.ENCRYPT_MODE, requireNotNull(key(create = true)))
        return byteArrayOf(VERSION) + cipher.iv + cipher.doFinal(plain)
    }

    /** Returns the Long, Double, String or ByteArray that [stored] contains. */
    fun decrypt(stored: Any?): Any? {
        if (stored == null) return null
        if (stored !is ByteArray || stored.size <= HEADER_SIZE || stored[0] != VERSION) {
            throw UnreadableValueException(
                "An encrypted column contains a value that is not encrypted. Write " +
                    "it with the generated code or encrypt it first.",
            )
        }
        val key = key(create = false) ?: throw UnreadableValueException(KEY_LOST)
        val plain = try {
            val cipher = checkNotNull(ciphers.get())
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, stored, 1, IV_SIZE))
            cipher.doFinal(stored, HEADER_SIZE, stored.size - HEADER_SIZE)
        } catch (error: AEADBadTagException) {
            throw UnreadableValueException(KEY_LOST, error)
        }
        return when (plain[0]) {
            INTEGER -> ByteBuffer.wrap(plain, 1, Long.SIZE_BYTES).long
            REAL -> ByteBuffer.wrap(plain, 1, Long.SIZE_BYTES).double
            TEXT -> String(plain, 1, plain.size - 1, Charsets.UTF_8)
            BLOB -> plain.copyOfRange(1, plain.size)
            else -> throw UnreadableValueException("Unknown encrypted value")
        }
    }

    private fun number(type: Byte, bits: Long): ByteArray =
        ByteBuffer.allocate(1 + Long.SIZE_BYTES).put(type).putLong(bits).array()

    /** Returns the key, or null if there is none and it shouldn't [create] it. */
    private fun key(create: Boolean): SecretKey? {
        cachedKey?.let { return it }
        synchronized(lock) {
            cachedKey?.let { return it }
            // Other processes of the app use the same file.
            val file = File(context.noBackupFilesDir, KEY_FILE)
            if (!create && !file.exists()) return null
            RandomAccessFile(file, "rwd").use { access ->
                access.channel.lock().use {
                    val key = read(access) ?: if (create) write(access) else return null
                    cachedKey = key
                    return key
                }
            }
        }
    }

    /** Returns null if the key is gone for good; other problems are thrown. */
    private fun read(file: RandomAccessFile): SecretKey? {
        // A shorter file was never completed, so nothing was encrypted with it.
        if (file.length() != KEY_FILE_SIZE) return null
        val bytes = ByteArray(KEY_FILE_SIZE.toInt())
        file.seek(0)
        file.readFully(bytes)
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        return try {
            // Not containsAlias: it also returns false if the Keystore fails,
            // and then a new key would replace one that is still needed.
            val wrapper = store.getKey(ALIAS, null) as SecretKey? ?: return null
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, wrapper, GCMParameterSpec(TAG_BITS, bytes, 0, IV_SIZE))
            SecretKeySpec(cipher.doFinal(bytes, IV_SIZE, bytes.size - IV_SIZE), "AES")
        } catch (_: AEADBadTagException) {
            null
        } catch (_: KeyPermanentlyInvalidatedException) {
            null
        }
    }

    private fun write(file: RandomAccessFile): SecretKey {
        val key = ByteArray(KEY_SIZE).also(SecureRandom()::nextBytes)
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, createWrapper())
        val bytes = cipher.iv + cipher.doFinal(key)
        if (bytes.size.toLong() != KEY_FILE_SIZE) {
            throw GeneralSecurityException("Unexpected size of the encrypted key")
        }
        file.setLength(0)
        file.write(bytes)
        file.fd.sync()
        return SecretKeySpec(key, "AES")
    }

    private fun createWrapper(): SecretKey {
        val purposes = KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).run {
            init(
                KeyGenParameterSpec.Builder(ALIAS, purposes)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(KEY_SIZE * 8)
                    .build(),
            )
            generateKey()
        }
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "dev.nesmin.shared_sqlite.encryption"
        const val KEY_FILE = "dev.nesmin.shared_sqlite.key"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val KEY_LOST = "An encrypted value cannot be decrypted. It was " +
            "changed, or encrypted with a key this device does not have, for " +
            "example because the database comes from a backup of another device."

        const val KEY_SIZE = 32
        const val IV_SIZE = 12
        const val TAG_BITS = 128
        const val KEY_FILE_SIZE = (IV_SIZE + KEY_SIZE + TAG_BITS / 8).toLong()

        // The stored form: version, IV, then the encrypted type and value. The
        // Swift implementation uses the same.
        const val VERSION: Byte = 1
        const val HEADER_SIZE = 1 + IV_SIZE
        const val INTEGER: Byte = 1
        const val REAL: Byte = 2
        const val TEXT: Byte = 3
        const val BLOB: Byte = 4

        private val lock = Any()

        // Finding the implementation takes longer than encrypting a value.
        private val ciphers = object : ThreadLocal<Cipher>() {
            override fun initialValue(): Cipher = Cipher.getInstance(TRANSFORMATION)
        }

        @Volatile
        private var cachedKey: SecretKey? = null
    }
}
