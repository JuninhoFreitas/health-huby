# PregLac Module

Medication safety reference for pregnancy and lactation.

Mounted at `/preglac` in Health Hub.

---

## Data Format

**File:** `data/planilha-final.csv`  
**Encoding:** UTF-8 with BOM (Excel default)  
**Delimiter:** `;` (semicolon — Brazilian locale)  
**Quoting:** RFC 4180 — fields containing delimiters or newlines are quoted with `"`

### Column headers

| Column | Aliases accepted | Description |
|--------|-----------------|-------------|
| `Medicamento` | `Medication` | Medication name |
| `Summary` | — | Multiline clinical summary |

### Summary format

```
Pregnancy Category: B
Lactation Category: S (likely)
• Clinical bullet point one.
• Clinical bullet point two.
Additional narrative text...
```

The seeder extracts categories from lines that start with `Pregnancy Category:` or
`Lactation Category:` (case-insensitive). Everything after the `:` is the category value.

**Common category values:**

| Scope | Value | Meaning |
|-------|-------|---------|
| Pregnancy | A | Adequate studies show no risk |
| Pregnancy | B | Animal studies show no risk; no adequate human studies |
| Pregnancy | C | Animal studies show risk or unknown; no adequate human studies |
| Pregnancy | D | Evidence of human risk; benefits may outweigh risks |
| Pregnancy | X | Contraindicated in pregnancy |
| Lactation | S | Safe |
| Lactation | NS | Not safe |
| Lactation | S (likely) | Probably safe |
| Lactation | NS (likely) | Probably not safe |

### Duplicate medication names

When two CSV rows share the same name (e.g., one with a pregnancy category and one with
a lactation category), the seeder adds a disambiguation suffix:

- `Caffeine` → `Caffeine (Pregnancy C)` and `Caffeine (Lactation NS)`

The disambiguation text also appears as a subtitle in the result list and detail card.

---

## Replacing / updating the CSV

1. Place the new file at `modules/preglac/data/planilha-final.csv`
2. Re-run the seeder:

   ```bash
   # Locally
   bundle exec ruby db/seed.rb

   # In Docker (wipes and re-seeds)
   docker compose down -v && docker compose up
   ```

The seeder is idempotent: it always drops and recreates the medications table.

---

## Database table

```sql
CREATE TABLE medications (
  id                   INTEGER PRIMARY KEY AUTOINCREMENT,
  name                 TEXT NOT NULL,
  display_name         TEXT NOT NULL,       -- name + disambiguation suffix
  disambiguation_text  TEXT,               -- e.g. "Pregnancy C"
  pregnancy_category   TEXT,
  lactation_category   TEXT,
  summary              TEXT,
  normalized_search_text TEXT NOT NULL     -- lowercased, accent-stripped
);
```

Search uses `LIKE '%query%'` on `normalized_search_text` — fast enough for 4,500 rows
without any full-text search index.
