package br.com.preglac.data

object SimpleCsvParser {
    fun parse(
        content: String,
        delimiter: Char = ';'
    ): List<List<String>> {
        if (content.isEmpty()) {
            return emptyList()
        }

        val rows = mutableListOf<List<String>>()
        var currentRow = mutableListOf<String>()
        val currentField = StringBuilder()
        var insideQuotes = false
        var index = 0

        while (index < content.length) {
            val currentChar = content[index]

            when {
                currentChar == '"' -> {
                    if (insideQuotes && index + 1 < content.length && content[index + 1] == '"') {
                        currentField.append('"')
                        index++
                    } else {
                        insideQuotes = !insideQuotes
                    }
                }

                currentChar == delimiter && !insideQuotes -> {
                    currentRow.add(currentField.toString())
                    currentField.clear()
                }

                (currentChar == '\n' || currentChar == '\r') && !insideQuotes -> {
                    if (currentChar == '\r' && index + 1 < content.length && content[index + 1] == '\n') {
                        index++
                    }
                    currentRow.add(currentField.toString())
                    currentField.clear()

                    if (currentRow.any { it.isNotBlank() }) {
                        rows.add(currentRow)
                    }
                    currentRow = mutableListOf()
                }

                else -> currentField.append(currentChar)
            }

            index++
        }

        if (currentField.isNotEmpty() || currentRow.isNotEmpty()) {
            currentRow.add(currentField.toString())
            if (currentRow.any { it.isNotBlank() }) {
                rows.add(currentRow)
            }
        }

        return rows
    }
}

