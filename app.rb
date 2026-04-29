# frozen_string_literal: true

require 'sinatra/base'
require_relative 'lib/database'

# Health Hub — main application.
#
# Handles:
#   GET /          → home page listing all available modules
#   GET /health    → health-check endpoint (used by Docker HEALTHCHECK)
#
# Each health-calculator module is a separate Sinatra::Base subclass
# mounted in config.ru at its own path prefix (e.g. /preglac, /bmi).
# See config.ru and the Module Contract in README.md for how to add modules.
class HealthHubApp < Sinatra::Base
  set :root,   File.dirname(__FILE__)
  set :views,  File.join(File.dirname(__FILE__), 'views')
  set :public_folder, File.join(File.dirname(__FILE__), 'public')

  # Registry of mounted modules — populated by each module at require time.
  # Each entry: { path:, name:, description:, icon: }
  MODULES = []

  # ── Routes ────────────────────────────────────────────────────────────────

  get '/' do
    @modules = MODULES
    erb :index
  end

  get '/health' do
    content_type :json
    db_ok = begin
      Database.connection.execute('SELECT 1')
      true
    rescue StandardError
      false
    end

    status db_ok ? 200 : 503
    { status: db_ok ? 'ok' : 'degraded', db: db_ok }.to_json
  end

  # Catch-all 404
  not_found do
    status 404
    erb :not_found, layout: :layout
  end
end
