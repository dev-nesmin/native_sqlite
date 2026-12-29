package dev.nesmin.shared_sqlite

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class SharedSqliteManagerTest {
    @Test
    fun quoteIdentifierEscapesEmbeddedQuotes() {
        assertEquals("\"order\"", SharedSqliteManager.quoteIdentifier("order"))
        assertEquals("\"odd\"\"name\"", SharedSqliteManager.quoteIdentifier("odd\"name"))
    }

    @Test
    fun requireSingleStatementRejectsOnlyExecutableTails() {
        SharedSqliteManager.requireSingleStatement(
            "SELECT ';' AS value; -- a trailing comment\n"
        )
        SharedSqliteManager.requireSingleStatement(
            "/* leading ; */ SELECT \"semi;colon\" FROM [table;name];"
        )

        assertThrows(IllegalArgumentException::class.java) {
            SharedSqliteManager.requireSingleStatement("SELECT 1; SELECT 2")
        }
    }
}
