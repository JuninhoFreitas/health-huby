# frozen_string_literal: true

require 'sinatra/base'
require_relative 'calculator/prevent_calculator'
require_relative 'calculator/therapy_recommendation'
require_relative '../../app'

# LipiMeta — AHA PREVENT cardiovascular risk calculator with integrated therapy guidance.
#
# Routes (all prefixed by /lipimeta when mounted in config.ru):
#   GET /            → calculator form (full layout)
#   POST /calculate  → HTMX partial: result card (layout: false)
class LipiMetaApp < Sinatra::Base
  APP_ROOT = File.expand_path('../..', __dir__)

  set :root,  APP_ROOT
  set :views, File.join(APP_ROOT, 'views')

  HealthHubApp::MODULES << {
    path:        '/lipimeta',
    name:        'LipiMeta',
    description: 'Calculadora de risco cardiovascular AHA PREVENT 2023 com orientação terapêutica integrada.',
    icon:        '❤️'
  }

  helpers do
    def fmt_pct(val)
      val ? format('%.1f%%', val).gsub('.', ',') : nil
    end
  end

  get '/' do
    @page_title = 'LipiMeta — Risco Cardiovascular'
    erb :'lipimeta/index'
  end

  post '/calculate' do
    sex     = params[:sex] == 'female' ? :female : :male
    model   = params[:model] == 'full'  ? :full   : :base
    age     = parse_decimal(params[:age])
    tc      = parse_decimal(params[:tc])
    hdl     = parse_decimal(params[:hdl])
    sbp     = parse_decimal(params[:sbp])
    dm      = params[:dm]      == '1'
    smoking = params[:smoking] == '1'
    bptreat = params[:bptreat] == '1'
    statin  = params[:statin]  == '1'

    bmi = if params[:bmi_mode] == 'manual'
            parse_decimal(params[:bmi])
          else
            w = parse_decimal(params[:weight])
            h = parse_decimal(params[:height])
            (w && h && h > 0) ? PreventCalculator.calculate_bmi(weight_kg: w, height_m: h) : nil
          end

    egfr = if params[:egfr_mode] == 'manual'
             parse_decimal(params[:egfr])
           else
             cr = parse_decimal(params[:creatinine])
             (cr && cr > 0 && age) ? PreventCalculator.calculate_egfr(creatinine: cr, age: age, sex: sex) : nil
           end

    uacr  = (model == :full && params[:use_uacr]  == '1') ? parse_decimal(params[:uacr])  : nil
    hba1c = (model == :full && params[:use_hba1c] == '1') ? parse_decimal(params[:hba1c]) : nil
    sdi   = if model == :full && params[:use_sdi] == '1'
              v = params[:sdi].to_s.strip.to_i
              (1..10).include?(v) ? v : nil
            end

    calc_args = {
      sex: sex, age: age || 0, tc: tc, hdl: hdl, sbp: sbp,
      dm: dm, smoking: smoking, bmi: bmi, egfr: egfr,
      bptreat: bptreat, statin: statin
    }

    @result = if model == :full
                PreventCalculator.prevent_full(**calc_args, uacr: uacr, hba1c: hba1c, sdi: sdi)
              else
                PreventCalculator.prevent_base(**calc_args)
              end

    @recommendation = TherapyRecommendation.classify(
      ascvd10:             @result[:ascvd10],
      has_extreme_risk:    params[:has_extreme]     == '1',
      has_very_high_risk:  params[:has_very_high]   == '1',
      has_high_risk:       params[:has_high]        == '1',
      has_aggravating_factor: params[:has_aggravating] == '1'
    )

    @model_label    = model == :full ? 'PREVENT Full' : 'PREVENT Base'
    @bmi_display    = bmi  ? format('%.1f', bmi)  : nil
    @egfr_display   = egfr ? format('%.1f', egfr) : nil

    erb :'lipimeta/result', layout: false
  end

  private

  def parse_decimal(val)
    return nil if val.nil? || val.to_s.strip.empty?

    f = val.to_s.strip.gsub(',', '.').to_f
    f.nan? || f.infinite? ? nil : f
  end
end
