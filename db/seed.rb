#!/usr/bin/env ruby
# frozen_string_literal: true

# Database seeder for Health Hub.
#
# Reads planilha-final.csv (semicolon-delimited, UTF-8 BOM, RFC 4180 quoted)
# and inserts all medications into SQLite with a normalized search column.
#
# Run once on first startup via bin/start.sh.
# Safe to re-run: drops and recreates the medications table each time.
#
# Usage:
#   bundle exec ruby db/seed.rb
#   DB_PATH=/data/health_hub.db bundle exec ruby db/seed.rb

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'sqlite3'
require 'fileutils'
require 'csv_parser'

ROOT     = File.expand_path('..', __dir__)
DB_PATH  = ENV.fetch('DB_PATH', File.join(ROOT, 'db', 'data', 'health_hub.db'))
CSV_PATH = ENV.fetch('CSV_PATH', File.join(ROOT, 'modules', 'preglac', 'data', 'planilha-final.csv'))

# ── Helpers ─────────────────────────────────────────────────────────────────

# Removes diacritical marks and lowercases — mirrors Kotlin's normalizeForSearch.
def normalize(text)
  return '' if text.nil? || text.empty?

  text.unicode_normalize(:nfd)
      .gsub(/\p{Mn}/, '') # strip combining marks (accents)
      .downcase
      .strip
end

# Extracts the value after "Pregnancy Category:" or "Lactation Category:"
# from a multiline summary string.
def extract_category(summary, prefix)
  return nil if summary.nil? || summary.empty?

  summary.split("\n").each do |line|
    stripped = line.strip
    next unless stripped.downcase.start_with?(prefix.downcase)

    value = stripped.split(':', 2).last&.strip
    return value unless value.nil? || value.empty?
  end
  nil
end

# Adds a disambiguation label to entries that share the same medication name.
# Mirrors MedicationRepository#ensureUniqueDisplayNames in the original app.
def disambiguate(medications)
  counts = medications.group_by { |m| m[:name] }

  medications.map do |med|
    group = counts[med[:name]]

    if group.size == 1
      med[:display_name]       = med[:name]
      med[:disambiguation_text] = nil
    else
      preg = med[:pregnancy_category]
      lac  = med[:lactation_category]

      label = if preg && !preg.empty?
                "Pregnancy #{preg}"
              elsif lac && !lac.empty?
                "Lactation #{lac}"
              else
                # Fallback: position within the duplicate group
                (group.index(med) + 1).to_s
              end

      med[:display_name]       = "#{med[:name]} (#{label})"
      med[:disambiguation_text] = label
    end

    med
  end
end

# ── Schema ───────────────────────────────────────────────────────────────────

def create_schema(db)
  db.execute(<<~SQL)
    CREATE TABLE IF NOT EXISTS medications (
      id                   INTEGER PRIMARY KEY AUTOINCREMENT,
      name                 TEXT NOT NULL,
      display_name         TEXT NOT NULL,
      disambiguation_text  TEXT,
      pregnancy_category   TEXT,
      lactation_category   TEXT,
      summary              TEXT,
      normalized_search_text TEXT NOT NULL
    )
  SQL

  # Index on normalized text for fast LIKE '%query%' scans (4500 rows = instant)
  db.execute('CREATE INDEX IF NOT EXISTS idx_med_search ON medications(normalized_search_text)')
  db.execute('CREATE INDEX IF NOT EXISTS idx_med_name   ON medications(name)')
end

# ── Parse CSV ────────────────────────────────────────────────────────────────

def parse_medications(csv_path)
  puts "Reading #{csv_path}..."
  raw = File.read(csv_path, encoding: 'bom|utf-8')
  rows = CsvParser.parse(raw, delimiter: ';')

  headers = rows.shift&.map(&:downcase)
  raise "CSV has no headers" if headers.nil?

  # Accept both Portuguese ("Medicamento") and English column names
  name_idx    = headers.index('medicamento') || headers.index('medication')
  summary_idx = headers.index('summary')

  raise "Missing 'Medicamento'/'Medication' column in CSV" if name_idx.nil?
  raise "Missing 'Summary' column in CSV"                  if summary_idx.nil?

  medications = []

  rows.each_with_index do |row, i|
    name    = row[name_idx]&.strip
    summary = row[summary_idx]&.strip

    next if name.nil? || name.empty?

    preg_cat = extract_category(summary, 'Pregnancy Category:')
    lac_cat  = extract_category(summary, 'Lactation Category:')

    medications << {
      name:                 name,
      display_name:         name,      # overwritten by disambiguate
      disambiguation_text:  nil,
      pregnancy_category:   preg_cat,
      lactation_category:   lac_cat,
      summary:              summary,
      normalized_search_text: normalize(name)
    }
  end

  puts "Parsed #{medications.size} medication entries."
  medications
end

# ── Insert ───────────────────────────────────────────────────────────────────

def insert_medications(db, medications)
  stmt = db.prepare(<<~SQL)
    INSERT INTO medications
      (name, display_name, disambiguation_text, pregnancy_category,
       lactation_category, summary, normalized_search_text)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  SQL

  medications.each do |m|
    stmt.execute(
      m[:name],
      m[:display_name],
      m[:disambiguation_text],
      m[:pregnancy_category],
      m[:lactation_category],
      m[:summary],
      m[:normalized_search_text]
    )
  end

  stmt.close
end

# ── Main ─────────────────────────────────────────────────────────────────────

puts "Health Hub — database seed"
puts "DB_PATH:  #{DB_PATH}"
puts "CSV_PATH: #{CSV_PATH}"
puts

FileUtils.mkdir_p(File.dirname(DB_PATH))

db = SQLite3::Database.new(DB_PATH)
db.execute('PRAGMA journal_mode=WAL')

create_schema(db)

# Wipe existing medications so re-seeding is idempotent
db.execute('DELETE FROM medications')
db.execute('DELETE FROM sqlite_sequence WHERE name="medications"')

medications = parse_medications(CSV_PATH)
medications = disambiguate(medications)
medications.sort_by! { |m| m[:display_name].downcase }

db.transaction do
  insert_medications(db, medications)
end

count = db.execute('SELECT COUNT(*) FROM medications').first[0]
puts "Inserted #{count} medications into #{DB_PATH}."
puts "Seed complete."
