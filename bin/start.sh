#!/bin/sh
# Container entrypoint.
# Seeds the database on first run, then starts Puma.
set -e

DB_PATH="${DB_PATH:-/app/db/data/health_hub.db}"

echo "Health Hub starting..."
echo "DB_PATH: ${DB_PATH}"

# Create the data directory if the volume wasn't pre-created
mkdir -p "$(dirname "$DB_PATH")"

# Seed only when the DB file doesn't exist yet.
# To force a re-seed: docker compose run web sh -c "rm $DB_PATH && bin/start.sh"
if [ ! -f "$DB_PATH" ]; then
  echo "Database not found — running seed..."
  bundle exec ruby db/seed.rb
  echo "Seed complete."
else
  echo "Database found — skipping seed."
fi

echo "Starting Puma..."
exec bundle exec puma -C config/puma.rb
