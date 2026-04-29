# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Install dependencies
bundle install

# Seed the database (required before first run; safe to re-run — truncates and re-inserts)
bundle exec ruby db/seed.rb

# Run the server (production-style)
bundle exec puma -C config/puma.rb

# Run with auto-reload (development)
bundle exec rerun --background 'rackup config.ru -p 4567'

# Docker (recommended for full environment parity)
docker compose up --build
docker compose down -v && docker compose up   # wipe DB and re-seed
```

No test suite exists yet. Syntax check:
```bash
ruby -c <file.rb>
```

## Architecture

**Modular Sinatra rack app.** Each health tool is an independent `Sinatra::Base` subclass mounted at its own path prefix in `config.ru`. Modules share only the SQLite connection (`lib/database.rb`) and the ERB layout (`views/layout.erb`).

**Request flow:**
1. `config.ru` — Rack mounts each module app at its prefix (`/preglac`, etc.) and `HealthHubApp` at `/`
2. `app.rb` (`HealthHubApp`) — home page lists all modules; holds the `MODULES` registry array
3. Each module's `*_app.rb` — pushes its own metadata into `MODULES` at require time (self-registration)
4. `lib/database.rb` — lazy singleton SQLite3 connection with WAL mode
5. `db/seed.rb` — parses `planilha-final.csv` → SQLite; run once via `bin/start.sh` in Docker

**UI pattern:** HTMX + Tailwind via CDN (no build step). Search routes (`/preglac/search`, `/preglac/medication/:id`) return bare HTML fragments (`layout: false`) consumed by HTMX on the client.

**Search normalization:** Both `db/seed.rb` and `modules/preglac/models/medication.rb` normalize text identically (NFD decomposition → strip combining marks → downcase). If you change one, change the other.

## Adding a New Module

1. Create `modules/<name>/<name>_app.rb` as a `Sinatra::Base` subclass
2. Set `views` to `APP_ROOT/views` so it shares `layout.erb`
3. Push into `HealthHubApp::MODULES` at require time
4. Add `require_relative` + `map` block in `config.ru`
5. Create views under `views/<name>/`

No changes to `app.rb` needed.

## Environment Variables

| Variable | Default | Notes |
|----------|---------|-------|
| `DB_PATH` | `db/data/health_hub.db` | Override for Docker volume mount |
| `CSV_PATH` | `modules/preglac/data/planilha-final.csv` | Seed input only |
| `PORT` | `4567` | Puma listen port |
| `RACK_ENV` | `development` | Set `production` in Docker |
