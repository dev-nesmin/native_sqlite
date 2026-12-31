package dev.nesmin.shared_sqlite.http_sync

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONObject
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Keeps the sync plans, which contain access tokens, encrypted with a key that
 * never leaves the Android Keystore.
 */
internal class HttpSyncStore(context: Context) {
    private val preferences =
        context.getSharedPreferences("dev.nesmin.shared_sqlite.http_sync", Context.MODE_PRIVATE)

    fun names(): Set<String> = preferences.all.keys

    @Synchronized
    fun read(name: String): JSONObject? {
        val stored = preferences.getString(name, null) ?: return null
        return try {
            val bytes = Base64.decode(stored, Base64.NO_WRAP)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, IV_SIZE))
            JSONObject(String(cipher.doFinal(bytes, IV_SIZE, bytes.size - IV_SIZE), Charsets.UTF_8))
        } catch (_: GeneralSecurityException) {
            // Restored from a backup of another device, which has another key.
            // The app's next start stores a new plan.
            preferences.edit().remove(name).commit()
            null
        }
    }

    @Synchronized
    fun write(name: String, plan: JSONObject) {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val bytes = cipher.iv + cipher.doFinal(plan.toString().toByteArray())
        preferences.edit().putString(name, Base64.encodeToString(bytes, Base64.NO_WRAP)).commit()
    }

    @Synchronized
    fun remove(name: String) {
        preferences.edit().remove(name).commit()
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val purposes = KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).run {
            init(
                KeyGenParameterSpec.Builder(ALIAS, purposes)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build(),
            )
            generateKey()
        }
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "dev.nesmin.shared_sqlite.http_sync"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val IV_SIZE = 12
    }
}
