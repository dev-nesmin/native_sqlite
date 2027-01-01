import Foundation

/**
 * Schema constants for Patient table.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Generated from: lib/models/patient.dart
 */
public enum PatientSchema {
    public static let tableName = "patients"

    // Column names
    public static let id = "id"
    public static let fullName = "full_name"
    public static let city = "city"
    public static let birthDate = "birth_date"
    public static let weight = "weight"
    public static let isInsured = "is_insured"
    public static let allergies = "allergies"

    // Same statements as the Dart PatientSchema
    public static let createTableSql = "CREATE TABLE \"patients\" (\"id\" INTEGER PRIMARY KEY AUTOINCREMENT, \"full_name\" TEXT ENCRYPTED NOT NULL, \"city\" TEXT NOT NULL, \"birth_date\" INTEGER ENCRYPTED NOT NULL, \"weight\" REAL ENCRYPTED, \"is_insured\" INTEGER ENCRYPTED NOT NULL, \"allergies\" TEXT ENCRYPTED NOT NULL)"

    public static let indexSql: [String] = [
        "CREATE INDEX \"idx_patients_city\" ON \"patients\" (\"city\")",
    ]

    /// Columns stored encrypted. PatientHelper handles them.
    public static let encryptedColumns: Set<String> = [
        fullName,
        birthDate,
        weight,
        isInsured,
        allergies,
    ]
}
