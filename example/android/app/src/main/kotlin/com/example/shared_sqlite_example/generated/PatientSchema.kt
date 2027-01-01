package com.example.shared_sqlite_example.generated

/**
 * Schema constants for Patient table.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Generated from: lib/models/patient.dart
 */
object PatientSchema {
    const val TABLE_NAME = "patients"

    // Column names
    const val ID = "id"
    const val FULL_NAME = "full_name"
    const val CITY = "city"
    const val BIRTH_DATE = "birth_date"
    const val WEIGHT = "weight"
    const val IS_INSURED = "is_insured"
    const val ALLERGIES = "allergies"

    // Same statements as the Dart PatientSchema
    const val CREATE_TABLE_SQL = "CREATE TABLE \"patients\" (\"id\" INTEGER PRIMARY KEY AUTOINCREMENT, \"full_name\" TEXT ENCRYPTED NOT NULL, \"city\" TEXT NOT NULL, \"birth_date\" INTEGER ENCRYPTED NOT NULL, \"weight\" REAL ENCRYPTED, \"is_insured\" INTEGER ENCRYPTED NOT NULL, \"allergies\" TEXT ENCRYPTED NOT NULL)"

    val INDEX_SQL: List<String> = listOf(
        "CREATE INDEX \"idx_patients_city\" ON \"patients\" (\"city\")",
    )

    /** Columns stored encrypted. PatientHelper handles them. */
    val ENCRYPTED_COLUMNS: Set<String> = setOf(
        FULL_NAME,
        BIRTH_DATE,
        WEIGHT,
        IS_INSURED,
        ALLERGIES,
    )
}
