# frozen_string_literal: true

require 'sinatra/base'
require_relative 'models/medication'
require_relative '../../app'

# PregLac module — medication safety lookup for pregnancy and lactation.
#
# Routes (all prefixed by /preglac when mounted in config.ru):
#   GET /           → search page (full layout)
#   GET /search     → HTMX partial: list of matching medication names
#   GET /medication/:id → HTMX partial: full medication detail card
#
# Views live in views/preglac/ relative to the project root so they can
# share the common views/layout.erb without any path gymnastics.
class PregLacApp < Sinatra::Base
  APP_ROOT = File.expand_path('../..', __dir__)

  set :root,   APP_ROOT
  set :views,  File.join(APP_ROOT, 'views')

  # Self-register in the home page module list at require time.
  HealthHubApp::MODULES << {
    path:        '/preglac',
    name:        'PregLac',
    description: 'Medication safety reference for pregnancy and lactation. ' \
                 'Based on Weiner & Mason, 3rd ed. (2018).',
    icon:        '💊'
  }

  # ── Routes ──────────────────────────────────────────────────────────────

  # Full search page
  get '/' do
    @initial_results = Medication.search('')
    erb :'preglac/index'
  end

  # HTMX partial — called on every keystroke (debounced 300 ms in the view)
  # Returns a fragment of <li> elements, no layout wrapper.
  get '/search' do
    @medications = Medication.search(params[:q])
    erb :'preglac/results', layout: false
  end

  # HTMX partial — called when the user clicks a result
  # Returns a medication detail card fragment, no layout wrapper.
  get '/medication/:id' do
    @medication = Medication.find(params[:id])
    halt 404, 'Not found' if @medication.nil?
    erb :'preglac/detail', layout: false
  end
end
