package br.com.preglac.data

enum class AppLanguage(
    val code: String,
    val label: String,
    val assetFileName: String,
    val importedFileName: String
) {
    ENGLISH(
        code = "en",
        label = "English",
        assetFileName = "planilha-final.csv",
        importedFileName = "planilha-final.csv"
    );

    companion object {
        fun fromCode(code: String?): AppLanguage =
            entries.firstOrNull { it.code == code } ?: ENGLISH
    }
}

data class Medication(
    val id: Int,
    val storageKey: String,
    val name: String,
    val summary: String,
    val displayName: String = name,
    val disambiguationText: String? = null,
    val pregnancyCategory: String? = null,
    val lactationCategory: String? = null,
    val normalizedSearchText: String = ""
) {
    fun matchesQuery(normalizedQuery: String): Boolean {
        return normalizedQuery.isBlank() || normalizedSearchText.contains(normalizedQuery)
    }
}
