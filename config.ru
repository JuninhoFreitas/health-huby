# frozen_string_literal: true

# Rack entry point.
#
# How to add a new module:
#   1. Create modules/<name>/<name>_app.rb (see Module Contract in README.md)
#   2. require_relative it below
#   3. Add a map block mounting it at '/<name>'
#   4. The module self-registers in HealthHubApp::MODULES at require time
#
# Modules run as independent Rack apps — no shared state except the DB.

require_relative 'app'
require_relative 'modules/preglac/preglac_app'
require_relative 'modules/lipimeta/lipimeta_app'
require_relative 'modules/doseped/doseped_app'

# Mount modules at their path prefixes
map('/preglac')  { run PregLacApp }
map('/lipimeta') { run LipiMetaApp }
map('/doseped')  { run DosePedApp }

# Home + health-check live at root
map('/')        { run HealthHubApp }
