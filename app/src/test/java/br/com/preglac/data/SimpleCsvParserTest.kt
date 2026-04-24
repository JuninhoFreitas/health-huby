package br.com.preglac.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SimpleCsvParserTest {
    @Test
    fun parseCsvContent_preservesMultilineSummaryAndCreatesUniqueLabels() {
        val csvContent = """
            Medicamento;Maternal Considerations;Fetal Considerations;Breastfeeding Safety;Summary
            Caffeine;"Linha materna 1
            Linha materna 2";Fetal A;Lactacao A;"Pregnancy Category: C
            Lactation Category: S"
            Caffeine;Maternal B;Fetal B;Lactacao B;"Pregnancy Category: X
            Lactation Category: NS"
        """.trimIndent()

        val medications = MedicationRepository.parseCsvContent(csvContent, AppLanguage.ENGLISH)

        assertEquals(2, medications.size)
        assertEquals("Pregnancy Category: C\nLactation Category: S", medications.first().summary)
        assertTrue(medications.first().displayName.contains("Pregnancy C"))
        assertTrue(medications.last().displayName.contains("Lactation NS"))
    }

    @Test
    fun parseCsvContent_extractsEnglishCategories() {
        val csvContent = """
            Medicamento;Summary
            Caffeine;"Pregnancy Category: B
            Lactation Category: S"
        """.trimIndent()

        val medications = MedicationRepository.parseCsvContent(csvContent, AppLanguage.ENGLISH)

        assertEquals(1, medications.size)
        assertEquals("B", medications.first().pregnancyCategory)
        assertEquals("S", medications.first().lactationCategory)
    }

    @Test
    fun parse_unescapesDoubleQuotesInsideQuotedField() {
        val csvContent = """
            Medicamento;Summary
            Exemplo;"Texto com ""aspas"" internas"
        """.trimIndent()

        val rows = SimpleCsvParser.parse(csvContent)

        assertEquals(2, rows.size)
        assertEquals("Texto com \"aspas\" internas", rows[1][1])
    }
}
