# Health Hub

A modular web platform for clinical reference tools, built with Ruby/Sinatra.

**Current modules:**
- **PregLac** — medication safety reference for pregnancy and lactation

---

## Quick Start (Docker)

```bash
# Build and run (seeds database on first boot)
docker compose up

# Open in browser
open http://localhost:4567
```

To rebuild after code changes:
```bash
docker compose up --build
```

To wipe the database and re-seed:
```bash
docker compose down -v
docker compose up
```

---

## Running Locally (without Docker)

**Prerequisites:** Ruby ≥ 3.1, Bundler, SQLite3 system library

```bash
# Install gems
bundle install

# Seed the database (creates db/data/health_hub.db)
bundle exec ruby db/seed.rb

# Start the server
bundle exec puma -C config/puma.rb
```

Open [http://localhost:4567](http://localhost:4567).

**Development mode with auto-reload:**
```bash
bundle exec rerun --background 'rackup config.ru -p 4567'
```

---

## Tech Stack

| Layer | Technology | Why |
|-------|-----------|-----|
| Web framework | [Sinatra](https://sinatrarb.com) 4 (modular style) | Minimal boilerplate, each module is a self-contained `Sinatra::Base` subclass |
| HTTP server | [Puma](https://puma.io) 6 | Production-ready, multi-threaded, works with SQLite WAL mode |
| Database | SQLite3 | Embedded, zero ops, sufficient for read-heavy reference data |
| Templates | ERB | Built into Ruby stdlib, no extra dependency |
| CSS | [Tailwind CSS](https://tailwindcss.com) via CDN | No build step, full JIT via play CDN |
| Dynamic UI | [HTMX](https://htmx.org) via CDN | Server-driven live search without writing JavaScript |
| Container | Docker (multi-stage, Alpine) | Small image, non-root user, health check |

---

## Project Structure

```
.
├── app.rb                       # Main Sinatra app — home page, /health endpoint
├── config.ru                    # Rack entry point — mounts all module apps
├── Gemfile
├── Dockerfile
├── docker-compose.yml
│
├── config/
│   └── puma.rb                  # Puma thread/port configuration
│
├── lib/
│   ├── database.rb              # Shared SQLite connection (WAL mode)
│   └── csv_parser.rb            # RFC 4180 CSV parser (semicolon delimiter)
│
├── db/
│   ├── seed.rb                  # Parses CSV → populates SQLite
│   └── data/                    # SQLite database file (git-ignored)
│       └── health_hub.db
│
├── modules/
│   └── preglac/                 # PregLac module (self-contained)
│       ├── preglac_app.rb       # Sinatra routes for /preglac/*
│       ├── models/
│       │   └── medication.rb    # SQLite queries for medications
│       └── data/
│           └── planilha-final.csv
│
├── views/
│   ├── layout.erb               # Shared HTML shell (nav, footer, Tailwind, HTMX)
│   ├── index.erb                # Home page — module cards
│   ├── not_found.erb            # 404 page
│   └── preglac/
│       ├── index.erb            # PregLac search page (two-panel layout)
│       ├── results.erb          # HTMX partial — medication list
│       └── detail.erb           # HTMX partial — single medication detail card
│
└── bin/
    └── start.sh                 # Container entrypoint — seeds DB then starts Puma
```

---

## Adding a New Module

A module is a `Sinatra::Base` subclass that handles its own routes and views.
It self-registers in the home page navigation at require time.

### 1. Create the module file

```
modules/
└── bmi/
    ├── bmi_app.rb
    └── views/
        └── index.erb
```

**`modules/bmi/bmi_app.rb`:**

```ruby
require 'sinatra/base'
require_relative '../../app'

class BmiApp < Sinatra::Base
  APP_ROOT = File.expand_path('../..', __dir__)

  set :root,  APP_ROOT
  set :views, File.join(APP_ROOT, 'views')

  # Register in the home page navigation
  HealthHubApp::MODULES << {
    path:        '/bmi',
    name:        'BMI Calculator',
    description: 'Body Mass Index calculator with clinical weight classifications.',
    icon:        '⚖️'
  }

  get '/' do
    erb :'bmi/index'
  end
end
```

### 2. Mount it in config.ru

```ruby
require_relative 'modules/bmi/bmi_app'

map('/bmi') { run BmiApp }
```

### 3. Create the view

`views/bmi/index.erb` — it automatically uses `views/layout.erb`.

**That's it.** No changes to any existing file except `config.ru`.

---

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PORT` | `4567` | HTTP port Puma listens on |
| `RACK_ENV` | `development` | Set to `production` in Docker |
| `DB_PATH` | `db/data/health_hub.db` | SQLite database file path |
| `CSV_PATH` | `modules/preglac/data/planilha-final.csv` | PregLac CSV source (seed only) |

---

## API Endpoints

| Method | Path | Returns | Description |
|--------|------|---------|-------------|
| `GET` | `/` | HTML | Home page |
| `GET` | `/health` | JSON | Health check (`{"status":"ok","db":true}`) |
| `GET` | `/preglac` | HTML | PregLac search page |
| `GET` | `/preglac/search?q=:query` | HTML fragment | HTMX: matching medication list |
| `GET` | `/preglac/medication/:id` | HTML fragment | HTMX: single medication detail card |

---

## Data Source

PregLac data is derived from:

> Weiner, C. P., & Mason, C. (2018). *Drugs for Pregnant and Lactating Women* (3rd ed.). Elsevier.

The CSV (`planilha-final.csv`) was compiled by Paulo Pellin with AI assistance. It contains ~4,500 medication entries with pregnancy and lactation safety categories.

**Pregnancy categories:** A, B, C, D, X (and variants with modifiers like "B (?)")  
**Lactation categories:** S (Safe), NS (Not Safe), L (Limited data), and combinations
