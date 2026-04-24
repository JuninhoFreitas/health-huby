package br.com.preglac.data

import android.content.Context
import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.security.MessageDigest
import java.text.Normalizer
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class MedicationCatalog(
    val medications: List<Medication>,
    val sourceDescription: String,
    val isImported: Boolean,
    val language: AppLanguage
)

class MedicationRepository(
    private val context: Context
) {
    suspend fun loadCatalog(language: AppLanguage = AppLanguage.ENGLISH): MedicationCatalog =
        withContext(Dispatchers.IO) {
            val importedFile = importedFile(language)
            val csvContent: String
            val sourceDescription: String
            val isImported: Boolean

            if (importedFile.exists()) {
                csvContent = importedFile.readText(Charsets.UTF_8)
                sourceDescription =
                    "Custom catalog active - ${language.label} - updated on ${formatDate(importedFile.lastModified())}"
                isImported = true
            } else {
                csvContent = context.assets.open(language.assetFileName).bufferedReader().use { it.readText() }
                sourceDescription = "Default app catalog - ${language.label}"
                isImported = false
            }

            MedicationCatalog(
                medications = parseCsvContent(csvContent, language),
                sourceDescription = sourceDescription,
                isImported = isImported,
                language = language
            )
        }

    suspend fun importCsv(
        language: AppLanguage,
        uri: Uri
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val targetFile = importedFile(language)
            val temporaryFile = File(targetFile.parentFile, "${targetFile.name}.tmp")
            temporaryFile.parentFile?.mkdirs()

            context.contentResolver.openInputStream(uri)?.use { input ->
                temporaryFile.outputStream().use { output ->
                    input.copyTo(output)
                }
            } ?: error("The selected file could not be read.")

            val medications = parseCsvContent(temporaryFile.readText(Charsets.UTF_8), language)
            require(medications.isNotEmpty()) {
                "No medications were found in the imported CSV."
            }

            temporaryFile.copyTo(targetFile, overwrite = true)
            temporaryFile.delete()
            Unit
        }
    }

    suspend fun clearImportedCsv(language: AppLanguage): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val file = importedFile(language)
            if (file.exists()) {
                file.delete()
            }
            Unit
        }
    }

    private fun importedFile(language: AppLanguage): File {
        val languageDirectory = File(File(context.filesDir, IMPORT_DIRECTORY), language.code)
        return File(languageDirectory, language.importedFileName)
    }

    private fun formatDate(timestamp: Long): String {
        return SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.forLanguageTag("pt-BR"))
            .format(Date(timestamp))
    }

    companion object {
        private const val IMPORT_DIRECTORY = "catalog"

        private val medicationHeaderAliases = listOf("Medicamento", "Medication")
        private val summaryHeaderAliases = listOf("Summary")

        private val pregnancyCategoryPrefixes = listOf("Pregnancy Category")
        private val lactationCategoryPrefixes = listOf("Lactation Category")

        internal fun parseCsvContent(
            csvContent: String,
            language: AppLanguage = AppLanguage.ENGLISH
        ): List<Medication> {
            val rows = SimpleCsvParser.parse(csvContent, delimiter = ';')
            if (rows.isEmpty()) {
                return emptyList()
            }

            val headers = rows.first().map { header ->
                header.normalizeCell().removePrefix("\uFEFF")
            }

            val medicationIndex = headers.indexOfFirstAlias(medicationHeaderAliases)
            val summaryIndex = headers.indexOfFirstAlias(summaryHeaderAliases)

            val baseMedications = rows.drop(1).mapIndexedNotNull { rowIndex, row ->
                val name = row.valueFor(medicationIndex).normalizeCell()
                if (name.isBlank()) {
                    null
                } else {
                    val summary = row.valueFor(summaryIndex).normalizeCell()
                    val pregnancyCategory = summary.extractCategory(pregnancyCategoryPrefixes)
                    val lactationCategory = summary.extractCategory(lactationCategoryPrefixes)

                    Medication(
                        id = rowIndex,
                        storageKey = buildStorageKey(language, name, summary, pregnancyCategory, lactationCategory),
                        name = name,
                        summary = summary,
                        pregnancyCategory = pregnancyCategory,
                        lactationCategory = lactationCategory
                    )
                }
            }

            val labeledMedications = ensureUniqueDisplayNames(
                medications = baseMedications.map { medication ->
                    val label = buildDisambiguationLabel(medication, baseMedications)
                    medication.copy(
                        displayName = label?.let { "${medication.name} ($it)" } ?: medication.name,
                        disambiguationText = label
                    )
                }
            )

            return labeledMedications.map { medication ->
                medication.copy(
                    normalizedSearchText = buildNormalizedSearchText(medication)
                )
            }.sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER) { it.displayName })
        }

        internal fun normalizeForSearch(text: String): String {
            val normalized = Normalizer.normalize(text, Normalizer.Form.NFD)
            return normalized
                .replace("\\p{M}+".toRegex(), "")
                .lowercase(Locale.ROOT)
                .trim()
        }

        private fun buildDisambiguationLabel(
            medication: Medication,
            allMedications: List<Medication>
        ): String? {
            val duplicates = allMedications.count {
                it.name.equals(medication.name, ignoreCase = true)
            }
            if (duplicates <= 1) {
                return null
            }

            val labelParts = listOfNotNull(
                medication.pregnancyCategory?.takeIf { it.isNotBlank() }?.let { "Pregnancy $it" },
                medication.lactationCategory?.takeIf { it.isNotBlank() }?.let { "Lactation $it" }
            )

            return if (labelParts.isEmpty()) {
                "Record ${medication.id + 1}"
            } else {
                labelParts.joinToString(" / ")
            }
        }

        private fun ensureUniqueDisplayNames(medications: List<Medication>): List<Medication> {
            val seen = mutableMapOf<String, Int>()

            return medications.map { medication ->
                val currentCount = seen.getOrDefault(medication.displayName, 0) + 1
                seen[medication.displayName] = currentCount

                if (currentCount == 1) {
                    medication
                } else {
                    val label = medication.disambiguationText?.let { "$it - variation $currentCount" }
                        ?: "Variation $currentCount"

                    medication.copy(
                        displayName = "${medication.name} ($label)",
                        disambiguationText = label
                    )
                }
            }
        }

        private fun buildNormalizedSearchText(medication: Medication): String {
            return normalizeForSearch(
                listOfNotNull(
                    medication.name,
                    medication.displayName,
                    medication.disambiguationText,
                    medication.pregnancyCategory,
                    medication.lactationCategory
                ).joinToString(" ")
            )
        }

        private fun buildStorageKey(
            language: AppLanguage,
            name: String,
            summary: String,
            pregnancyCategory: String?,
            lactationCategory: String?
        ): String {
            val plainKey = listOf(
                language.code,
                name,
                pregnancyCategory.orEmpty(),
                lactationCategory.orEmpty(),
                summary
            ).joinToString("|")

            val bytes = MessageDigest.getInstance("SHA-1").digest(plainKey.toByteArray(Charsets.UTF_8))
            return bytes.joinToString(separator = "") { byte ->
                "%02x".format(byte)
            }
        }

        private fun List<String>.indexOfFirstAlias(aliases: List<String>): Int {
            val normalizedAliases = aliases.map(::normalizeForSearch)
            return indexOfFirst { header ->
                normalizeForSearch(header) in normalizedAliases
            }
        }

        private fun List<String>.valueFor(index: Int): String {
            return if (index < 0) {
                ""
            } else {
                getOrNull(index).orEmpty()
            }
        }

        private fun String.normalizeCell(): String {
            return replace("\r\n", "\n")
                .replace('\r', '\n')
                .lineSequence()
                .joinToString("\n") { it.trimEnd() }
                .trim()
        }

        private fun String.extractCategory(prefixes: List<String>): String? {
            val normalizedPrefixes = prefixes.map(::normalizeForSearch)
            return lineSequence()
                .map { it.trim() }
                .firstOrNull { line ->
                    normalizedPrefixes.any { normalizeForSearch(line).startsWith(it) }
                }
                ?.substringAfter(':', "")
                ?.trim()
        }
    }
}
