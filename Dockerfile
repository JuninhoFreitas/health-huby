# syntax=docker/dockerfile:1

# ── Build stage ───────────────────────────────────────────────────────────────
# Install gems in a dedicated stage so they don't bloat the final image.
FROM ruby:3.3-alpine AS builder

# Build dependencies for native gems (sqlite3 compiles a C extension)
RUN apk add --no-cache build-base sqlite-dev

WORKDIR /app

COPY Gemfile Gemfile.lock ./
RUN bundle config set --local frozen true && \
    bundle config set --local without development && \
    bundle install --jobs 4

# ── Runtime stage ─────────────────────────────────────────────────────────────
FROM ruby:3.3-alpine AS runtime

# Runtime-only SQLite library (no compiler needed)
RUN apk add --no-cache sqlite-libs

# Non-root user for security
RUN addgroup -S app && adduser -S app -G app

WORKDIR /app

# Copy installed gems from builder
COPY --from=builder /usr/local/bundle /usr/local/bundle

# Copy application source
COPY --chown=app:app . .

# Data directory writable by the app user
# (overridden by Docker volume in production — see docker-compose.yml)
RUN mkdir -p db/data && chown app:app db/data

USER app

EXPOSE 4567

# Health-check: wget is available on Alpine and needs no extra install
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD wget -qO- http://localhost:4567/health || exit 1

# bin/start.sh seeds on first run then exec's Puma
ENTRYPOINT ["sh", "bin/start.sh"]
