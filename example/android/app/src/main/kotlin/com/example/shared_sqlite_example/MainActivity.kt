package com.example.shared_sqlite_example

import android.content.Context
import android.net.Uri
import androidx.annotation.Keep
import com.example.shared_sqlite_example.generated.*
import dev.nesmin.shared_sqlite.SharedSqliteManager
import io.flutter.embedding.android.FlutterActivity
import java.time.Duration
import java.time.Instant
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.concurrent.thread
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity()

/** Receives the JSON-encoded result, or the error message, of a [NativeDemo] call. */
@Keep
interface NativeDemoCallback {
    fun onComplete(json: String?, error: String?)
}

/**
 * Handles the example's "Native Integration" screen: the same database the
 * Flutter side uses, accessed from Kotlin through the generated helpers.
 *
 * Dart calls this class directly through JNIgen bindings. Database work must
 * not block the UI thread, so every method runs in the background.
 */
@Keep
class NativeDemo(private val context: Context) {
    private val executor = Executors.newSingleThreadExecutor()

    fun openDatabase(callback: NativeDemoCallback) = run(callback) { open() }

    fun closeDatabase(callback: NativeDemoCallback) = run(callback) {
        DatabaseManager.close()
        null
    }

    fun testNativeAccess(callback: NativeDemoCallback) =
        run(callback) { runAccessTests(UserHelper(open())) }

    fun roundTripModelGallery(callback: NativeDemoCallback) =
        run(callback) { JSONArray(roundTripGalleryModels()) }

    fun scheduleBackgroundSync(callback: NativeDemoCallback) = run(callback) {
        NativeSyncTask.schedulePeriodic(context)
        NativeSyncTask.periodicWorkName
    }

    fun enqueueBackgroundSyncNow(callback: NativeDemoCallback) = run(callback) {
        NativeSyncTask.enqueueNow(context)
        null
    }

    fun runBackgroundSyncNow(callback: NativeDemoCallback) =
        run(callback) { NativeSyncTask.run(context) }

    fun createUser(name: String, email: String, callback: NativeDemoCallback) = run(callback) {
        UserHelper(open()).insert(
            User(name = name, email = email, age = 25, isActive = true, createdAt = Instant.now())
        )
    }

    fun getUsers(callback: NativeDemoCallback) = run(callback) {
        val users = UserHelper(open())
            .findWhere(orderBy = "${UserSchema.CREATED_AT} DESC", limit = 10)
        JSONArray(
            users.map { user ->
                JSONObject()
                    .put("id", checkNotNull(user.id))
                    .put("name", user.name)
                    .put("email", user.email)
                    .put("age", user.age)
            }
        )
    }

    fun createNote(body: String, callback: NativeDemoCallback) =
        run(callback) { NoteHelper(open()).insert(Note(body = body)) }

    /** Inserts 200 users on its own thread while Dart keeps using the database. */
    fun stressNativeWrites(callback: NativeDemoCallback) {
        thread(name = "native-stress") {
            reply(callback) {
                val users = UserHelper(open())
                repeat(200) { index ->
                    users.insert(
                        User(
                            name = "Native stress $index",
                            email = "android-stress-$index-${UUID.randomUUID()}@native.dev",
                            age = 25,
                            isActive = true,
                            createdAt = Instant.now(),
                        )
                    )
                }
                200
            }
        }
    }

    private fun run(callback: NativeDemoCallback, action: () -> Any?) =
        executor.execute { reply(callback, action) }

    private fun reply(callback: NativeDemoCallback, action: () -> Any?) {
        val result = runCatching {
            when (val value = action()) {
                null -> null
                is String -> JSONObject.quote(value)
                else -> value.toString()
            }
        }
        val error = result.exceptionOrNull()
        callback.onComplete(result.getOrNull(), error?.let { it.message ?: it.toString() })
    }

    /** Reuses the connection Flutter opened, or opens and migrates it. */
    private fun open(): String {
        DatabaseManager.init(context)
        return DatabaseManager.currentDatabase
    }

    private fun runAccessTests(users: UserHelper): String = buildString {
        appendLine("Shared SQLite access from Kotlin\n")

        val id = users.insert(
            User(
                name = "Native Android User",
                email = "android${System.currentTimeMillis()}@native.dev",
                age = 30,
                isActive = true,
                createdAt = Instant.now(),
            )
        )
        appendLine("✓ Inserted user #$id")

        val user = checkNotNull(users.findById(id)) { "User #$id not found" }
        appendLine("✓ Read back: ${user.name} <${user.email}>, created ${user.createdAt}")

        val updated = users.update(user.copy(name = "Updated Native User", updatedAt = Instant.now()))
        appendLine("✓ Updated $updated row(s)")

        val active = users.count("${UserSchema.IS_ACTIVE} = ?", listOf(1))
        appendLine("✓ Active users: $active")

        val joined = SharedSqliteManager.Instance.query(
            DatabaseManager.currentDatabase,
            """
            SELECT u.${UserSchema.NAME} AS user_name, COUNT(o.${OrderSchema.ID}) AS order_count
            FROM ${UserSchema.TABLE_NAME} u
            LEFT JOIN ${OrderSchema.TABLE_NAME} o ON o.${OrderSchema.USER_ID} = u.${UserSchema.ID}
            GROUP BY u.${UserSchema.ID} LIMIT 5
            """.trimIndent(),
        )
        @Suppress("UNCHECKED_CAST")
        val rows = joined["rows"] as? List<List<Any?>> ?: emptyList()
        appendLine("✓ JOIN returned ${rows.size} row(s)")
        rows.forEach { appendLine("  - ${it[0]}: ${it[1]} orders") }

        append("\n✅ All native access tests passed")
    }

    /** Exercises every generated native model/helper against the shared DB. */
    private fun roundTripGalleryModels(): List<String> {
        val database = open()
        val suffix = System.nanoTime().toString()
        val now = Instant.now()
        val passed = mutableListOf<String>()

        val users = UserHelper(database)
        val userId = users.insert(
            User(name = "Gallery User", email = "android-gallery-$suffix@example.com", age = 29, isActive = true, createdAt = now)
        )
        check(users.findById(userId)?.name == "Gallery User")
        passed += "User"

        val categories = CategoryHelper(database)
        val categoryId = categories.insert(Category(name = "Android Gallery $suffix", createdAt = now))
        check(categories.findById(categoryId)?.name == "Android Gallery $suffix")
        passed += "Category"

        val products = ProductHelper(database)
        val productId = products.insert(
            Product(name = "Native Product $suffix", price = 19.95, stock = 7, isAvailable = true, categoryId = categoryId, createdAt = now)
        )
        check(products.findById(productId)?.categoryId == categoryId)
        passed += "Product"

        val orders = OrderHelper(database)
        val orderId = orders.insert(
            Order(userId = userId, productId = productId, quantity = 2, totalPrice = 39.90, status = OrderStatus.processing, createdAt = now)
        )
        check(orders.findById(orderId)?.status == OrderStatus.processing)
        passed += "Order"

        val profiles = ProfileHelper(database)
        val profileId = profiles.insert(
            Profile(name = "Native Profile", email = "android-profile-$suffix@example.com", settings = "{\"dark\":true}", tags = "[\"native\"]", metadata = "{\"source\":\"android\"}")
        )
        check(profiles.findById(profileId)?.settings == "{\"dark\":true}")
        passed += "Profile"

        val advanced = AdvancedUserHelper(database)
        val advancedId = advanced.insert(
            AdvancedUser(
                name = "Native Advanced $suffix",
                loginDuration = Duration.ofMinutes(12),
                profileUrl = Uri.parse("https://example.com/$suffix"),
                score = 98.5,
                status = UserStatus.suspended,
                priority = Priority.urgent,
                createdAt = now,
                isVerified = true,
            )
        )
        check(advanced.findById(advancedId)?.priority == Priority.urgent)
        passed += "AdvancedUser"

        val freezed = FreezedAdvancedUserHelper(database)
        val freezedId = freezed.insert(
            FreezedAdvancedUser(
                name = "Native Freezed $suffix",
                loginDuration = Duration.ofSeconds(45),
                profileUrl = Uri.parse("https://example.com/freezed/$suffix"),
                status = UserStatus.active,
                priority = Priority.high,
                createdAt = now,
                isVerified = false,
            )
        )
        check(freezed.findById(freezedId)?.loginDuration == Duration.ofSeconds(45))
        passed += "FreezedAdvancedUser"

        val styled = StyledItemHelper(database)
        val styledId = styled.insert(
            StyledItem(
                name = "Native Styled $suffix",
                backgroundColor = 0xff123456,
                textColor = 0xffabcdef,
                tags = "[\"comma,value\",\"native\"]",
                createdAt = now,
            )
        )
        check(styled.findById(styledId)?.tags == "[\"comma,value\",\"native\"]")
        passed += "StyledItem"

        val notes = NoteHelper(database)
        val noteId = notes.insert(Note(body = "Native Note $suffix"))
        check(notes.findById(noteId)?.body == "Native Note $suffix")
        passed += "Note"

        val attachments = AttachmentHelper(database)
        val bytes = byteArrayOf(0, 1, 2, 127, -128, -1)
        val attachmentId = attachments.insert(Attachment(filename = "native-$suffix.bin", bytes = bytes))
        check(attachments.findById(attachmentId)?.bytes?.contentEquals(bytes) == true)
        passed += "Attachment"

        val tags = TagHelper(database)
        val tagId = tags.insert(Tag(label = "android-gallery-$suffix"))
        check(tags.findById(tagId)?.label == "android-gallery-$suffix")
        passed += "Tag"

        val patients = PatientHelper(database)
        val patient = Patient(
            fullName = "Native Patient $suffix",
            city = "Ankara",
            birthDate = Instant.ofEpochMilli(now.toEpochMilli()),
            weight = 71.5,
            isInsured = true,
            allergies = "[\"pollen\"]",
        )
        val patientId = patients.insertBatch(listOf(patient)).single()
        check(patients.findById(patientId)?.copy(id = null) == patient)
        patients.updatePartial(patientId, mapOf(PatientSchema.FULL_NAME to "Renamed"))
        check(patients.findById(patientId)?.fullName == "Renamed")
        passed += "Patient"

        val comments = CommentHelper(database)
        val parentId = comments.insert(Comment(body = "Native parent $suffix"))
        val childId = comments.insert(Comment(parentId = parentId, body = "Native child $suffix"))
        check(comments.findById(childId)?.parentId == parentId)
        comments.delete(parentId)
        check(comments.findById(childId)?.parentId == null)
        passed += "Comment"

        val syncEvents = SyncEventHelper(database)
        val syncEventId = syncEvents.insertBatch(
            listOf(SyncEvent(source = "native-gallery", message = "Native helper round-trip", createdAt = now))
        ).single()
        check(syncEvents.findById(syncEventId)?.source == "native-gallery")
        passed += "SyncEvent"

        return passed
    }
}
