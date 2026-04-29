# HOW-TO-REFACTOR.md

Prompt template for Plan mode — refactor any Kotlin/Android project into a Health Hub Ruby module.

---

## Prompt (paste into agent Plan mode)

```
I need to refactor a Kotlin/Android project into a Ruby web module and add it to an existing Health Hub platform.

## Target Platform (already exists)

Modular Sinatra rack app. Read CLAUDE.md for full architecture.

Key facts:
- Each module = `Sinatra::Base` subclass in `modules/<name>/<name>_app.rb`
- Mount in `config.ru`: `map('/<name>') { run NameApp }`
- Self-register in `HealthHubApp::MODULES` at require time (home page auto-updates)
- Views in `views/<name>/` — share `views/layout.erb` (Tailwind CDN + HTMX CDN)
- Shared SQLite via `lib/database.rb` (WAL mode, results_as_hash)
- No build step. No JS framework. HTMX for dynamic fragments.

## Module Contract (must follow exactly)

```ruby
class MyApp < Sinatra::Base
  APP_ROOT = File.expand_path('../..', __dir__)
  set :root,  APP_ROOT
  set :views, File.join(APP_ROOT, 'views')

  HealthHubApp::MODULES << {
    path:        '/mymodule',
    name:        'Display Name',
    description: 'One sentence.',
    icon:        '🩺'
  }
end
```

## Your Task

1. Explore the Kotlin project thoroughly — read ALL source files, data files, business logic, UI strings
2. Identify: data models, calculations, search/lookup logic, data sources (CSV/JSON/hardcoded)
3. Plan a Ruby port with:
   - SQLite table(s) if data-driven, or pure Ruby logic if calculator
   - `db/seed_<name>.rb` if needs seeding (check `bin/start.sh` to hook it in)
   - HTMX search/calculate pattern if interactive
   - Views: `views/<name>/index.erb` + partials as needed
4. Produce implementation plan covering:
   - New files list with purpose
   - DB schema (if any)
   - Routes: which are full-page (with layout) vs HTMX fragments (layout: false)
   - Changes to existing files: `config.ru` (mount), `bin/start.sh` (seed hook if needed)
   - NO changes to `app.rb`, `lib/`, or other modules

## Constraints

- Lightweight: no npm, no webpack, no extra gems beyond sinatra/puma/sqlite3/rack
- UI language: match original app (check UI strings in Kotlin source)
- Readable code over clever code
- Docker must still work after adding module (`docker compose up --build`)
- Syntax-check all .rb files before declaring done: `ruby -c <file>`
```

---

## Checklist (after plan approved, before implementation)

- [ ] Read every Kotlin source file — no assumptions
- [ ] Identified all data sources (CSV, JSON, hardcoded constants, API calls)
- [ ] Determined if module needs DB seed or is pure logic
- [ ] Confirmed UI language (check string literals in Kotlin UI code)
- [ ] Listed exact files to create and files to modify
- [ ] Planned HTMX interaction pattern (search? form submit? step-by-step?)

## Checklist (after implementation)

- [ ] `ruby -c` passes on all new `.rb` files
- [ ] `docker compose up --build` succeeds
- [ ] Module appears on home page at `http://localhost:4567`
- [ ] Core feature works end-to-end (search returns results / calculator returns output)
- [ ] No changes made to `app.rb`, `lib/database.rb`, `lib/csv_parser.rb`, other modules
