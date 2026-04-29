# frozen_string_literal: true

require_relative '../../../lib/database'

# Medication — read-only model backed by SQLite.
#
# All queries run against the `medications` table populated by db/seed.rb.
# Search uses a pre-normalized column + LIKE so it works accent- and
# case-insensitively without any extra SQLite compile flags.
module Medication
  # Number of results returned for an empty query (browse mode)
  BROWSE_LIMIT = 30
  # Max results for a non-empty search
  SEARCH_LIMIT = 40

  # Returns medications whose normalized_search_text contains the query.
  # Empty query returns the first BROWSE_LIMIT medications alphabetically.
  def self.search(query)
    db = Database.connection
    q  = normalize(query.to_s)

    if q.empty?
      db.execute(
        'SELECT id, display_name, disambiguation_text, pregnancy_category, lactation_category FROM medications ORDER BY display_name LIMIT ?',
        [BROWSE_LIMIT]
      )
    else
      db.execute(
        'SELECT id, display_name, disambiguation_text, pregnancy_category, lactation_category FROM medications WHERE normalized_search_text LIKE ? ORDER BY display_name LIMIT ?',
        ["%#{q}%", SEARCH_LIMIT]
      )
    end
  end

  # Returns a single medication by id, or nil if not found.
  def self.find(id)
    db = Database.connection
    db.execute(
      'SELECT * FROM medications WHERE id = ? LIMIT 1',
      [id.to_i]
    ).first
  end

  # Strips accents and lowercases — must match the normalization in db/seed.rb.
  def self.normalize(text)
    return '' if text.nil? || text.empty?

    text.unicode_normalize(:nfd)
        .gsub(/\p{Mn}/, '')
        .downcase
        .strip
  end
end
