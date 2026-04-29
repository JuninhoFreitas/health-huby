# frozen_string_literal: true

# RFC 4180-compliant CSV parser with:
#   - Configurable delimiter (default: semicolon, used by Brazilian locale Excel)
#   - Quoted fields containing delimiters, newlines, and carriage returns
#   - Escaped double-quotes inside quoted fields ("" → ")
#   - UTF-8 BOM stripping
#   - Empty row skipping
#
# This is a direct port of SimpleCsvParser.kt from the original Android app.
module CsvParser
  # Returns an array of rows; each row is an array of field strings.
  def self.parse(content, delimiter: ';')
    # Strip UTF-8 BOM that Excel sometimes writes
    content = content.sub("\xEF\xBB\xBF", '')

    rows = []
    current_row = []
    current_field = +'' # unfrozen string for mutation
    inside_quotes = false
    chars = content.chars
    i = 0

    while i < chars.length
      char = chars[i]

      if inside_quotes
        if char == '"'
          if chars[i + 1] == '"'
            # Escaped quote: "" → "
            current_field << '"'
            i += 2
            next
          else
            inside_quotes = false
          end
        elsif char == "\r" && chars[i + 1] == "\n"
          # Windows-style CRLF inside a quoted field → preserve as \n
          current_field << "\n"
          i += 2
          next
        elsif char == "\r"
          current_field << "\n"
        else
          current_field << char
        end
      else
        if char == '"'
          inside_quotes = true
        elsif char == delimiter
          current_row << current_field.strip
          current_field = +''
          i += 1
          next
        elsif char == "\r" && chars[i + 1] == "\n"
          # CRLF end-of-row
          current_row << current_field.strip
          rows << current_row unless current_row.all?(&:empty?)
          current_row = []
          current_field = +''
          i += 2
          next
        elsif char == "\r" || char == "\n"
          current_row << current_field.strip
          rows << current_row unless current_row.all?(&:empty?)
          current_row = []
          current_field = +''
        else
          current_field << char
        end
      end

      i += 1
    end

    # Flush the last field/row (no trailing newline in some files)
    unless current_field.empty? && current_row.empty?
      current_row << current_field.strip
      rows << current_row unless current_row.all?(&:empty?)
    end

    rows
  end
end
