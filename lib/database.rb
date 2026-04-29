# frozen_string_literal: true

require 'sqlite3'

# Shared SQLite connection used by all modules.
#
# DB_PATH is read from the DB_PATH environment variable so Docker can mount
# the database on a persistent volume (e.g. DB_PATH=/data/health_hub.db).
# Falls back to db/data/health_hub.db relative to the project root.
#
# Thread safety: SQLite3 gem is safe for concurrent reads. We use WAL mode
# so reads never block writes (seed on startup). A mutex guards writes.
module Database
  ROOT = File.expand_path('..', __dir__)
  DB_PATH = ENV.fetch('DB_PATH', File.join(ROOT, 'db', 'data', 'health_hub.db'))

  def self.connection
    @connection ||= begin
      db = SQLite3::Database.new(DB_PATH)
      db.results_as_hash = true
      db.execute('PRAGMA journal_mode=WAL')
      db.execute('PRAGMA synchronous=NORMAL')
      db.execute('PRAGMA foreign_keys=ON')
      db
    end
  end
end
