# frozen_string_literal: true

require 'sinatra/base'

class DosePedApp < Sinatra::Base
  APP_ROOT = File.expand_path('../..', __dir__)
  set :root,  APP_ROOT
  set :views, File.join(APP_ROOT, 'views')

  HealthHubApp::MODULES << {
    path:        '/doseped',
    name:        'DosePed',
    description: 'Calculadora de doses pediátricas por peso corporal.',
    icon:        '👶'
  }

  get '/' do
    @page_title = 'DosePed — Calculadora Pediátrica'
    erb :'doseped/index'
  end

  post '/calculate' do
    peso = parse_num(params[:peso])
    dose = parse_num(params[:dose])
    conc = parse_num(params[:conc])
    freq = parse_num(params[:freq]) || 1.0
    dias = parse_num(params[:dias]) || 1.0

    if [peso, dose, conc].all? { |v| v && v > 0 }
      @total_mg_dia  = peso * dose
      @total_ml_dia  = @total_mg_dia / conc
      @ml_por_dose   = @total_ml_dia / freq
      @total_ml_trat = @total_ml_dia * dias
      @freq_txt      = freq == 1.0 ? '1 vez ao dia' : "#{freq.to_i} vezes ao dia"
      @dias_txt      = dias.to_i
    else
      @error = 'Preencha todos os campos com valores válidos para calcular.'
    end

    erb :'doseped/result', layout: false
  end

  private

  def parse_num(val)
    return nil if val.nil? || val.to_s.strip.empty?
    f = val.to_s.strip.gsub(',', '.').to_f
    (f.nan? || f.infinite? || f <= 0) ? nil : f
  end
end
