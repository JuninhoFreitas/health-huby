# Puma configuration
# See: https://puma.io/puma/file.configuration.html

# Bind to all interfaces so Docker can expose the port.
# Use PORT env var to change the port (default: 4567).
bind "tcp://0.0.0.0:#{ENV.fetch('PORT', 4567)}"

# Thread pool: min 1, max 4 (SQLite is fine with this)
threads     1, 4

# Single worker — SQLite doesn't need multiple processes
workers     0

# Log to stdout (Docker-friendly)
stdout_redirect nil, nil, true

# Graceful shutdown timeout
worker_timeout 30

# Preload app for faster worker boot (single process mode, so this is a no-op)
preload_app!

on_worker_boot do
  # Re-open DB connection per worker if workers > 0
end
