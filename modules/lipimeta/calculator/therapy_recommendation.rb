# frozen_string_literal: true

# Therapy risk stratification — port of TherapyRiskCategory enum + calculateRecommendation
# from LipiMeta/MainActivity.kt
module TherapyRecommendation
  CATEGORIES = {
    low: {
      title:            'Baixo risco',
      primary_target:   'Meta de LDL-c: < 115 mg/dL',
      reduction_target: 'Redução mínima do LDL-c: ≥ 30%',
      non_hdl_target:   'Meta de não-HDL-c: < 145 mg/dL',
      therapy_summary:  'Priorizar mudança de estilo de vida. Se o LDL-c permanecer ≥ 145 mg/dL apesar das medidas não farmacológicas, considerar início de estatina como primeira opção.',
      statin_summary:   "Recomendação:\nestatina de baixa intensidade.\n\nExemplos:\nsinvastatina 10 mg\npravastatina 10–20 mg\nlovastatina 20 mg\nfluvastatina 20–40 mg",
      when_to_escalate: 'Se houver agravantes, o risco pode ser reclassificado. Em geral, a diretriz reserva intensificação maior para categorias superiores.'
    },
    intermediate: {
      title:            'Risco intermediário',
      primary_target:   'Meta de LDL-c: < 100 mg/dL',
      reduction_target: 'Redução mínima do LDL-c: ≥ 30%',
      non_hdl_target:   'Meta de não-HDL-c: < 130 mg/dL',
      therapy_summary:  'Reforçar estilo de vida e considerar estatina como terapia de primeira linha para atingir a meta lipídica.',
      statin_summary:   "Recomendação:\nestatina de intensidade moderada.\n\nExemplos:\natorvastatina 10–20 mg\nrosuvastatina 5–10 mg\nsinvastatina 20–40 mg\npravastatina 40–80 mg\nlovastatina 40–80 mg\nfluvastatina XL 80 mg ou 40 mg 2×/dia\npitavastatina 1–4 mg",
      when_to_escalate: 'Na presença de fator agravante, o paciente deve ser reclassificado para alto risco.'
    },
    high: {
      title:            'Alto risco',
      primary_target:   'Meta de LDL-c: < 70 mg/dL',
      reduction_target: 'Redução mínima do LDL-c: ≥ 50%',
      non_hdl_target:   'Meta de não-HDL-c: < 100 mg/dL',
      therapy_summary:  'Indicar terapia hipolipemiante de alta intensidade. A diretriz recomenda estatina de alta potência como primeira escolha, podendo iniciar já associada à ezetimiba.',
      statin_summary:   "Recomendação:\nestatina de alta intensidade.\n\nExemplos:\natorvastatina 40–80 mg\nrosuvastatina 20–40 mg",
      when_to_escalate: 'Se a meta não for atingida com estatina na dose máxima tolerada e ezetimiba, considerar terapia anti-PCSK9 ou ácido bempedoico.'
    },
    very_high: {
      title:            'Muito alto risco',
      primary_target:   'Meta de LDL-c: < 50 mg/dL',
      reduction_target: 'Redução mínima do LDL-c: ≥ 50%',
      non_hdl_target:   'Meta de não-HDL-c: < 80 mg/dL',
      therapy_summary:  'Preferir terapia inicial com estatina de alta intensidade + ezetimiba. Em muitos casos, é apropriado considerar desde o início a necessidade de anti-PCSK9.',
      statin_summary:   "Recomendação:\nestatina de alta intensidade.\n\nExemplos:\natorvastatina 40–80 mg\nrosuvastatina 20–40 mg",
      when_to_escalate: 'Se ainda acima da meta, intensificar com terapia anti-PCSK9; ácido bempedoico pode ser alternativa conforme tolerância e objetivo terapêutico.'
    },
    extreme: {
      title:            'Risco extremo',
      primary_target:   'Meta de LDL-c: < 40 mg/dL',
      reduction_target: 'Redução mínima do LDL-c: ≥ 50%',
      non_hdl_target:   'Meta de não-HDL-c: < 70 mg/dL',
      therapy_summary:  'A diretriz favorece terapia inicial intensiva com estatina de alta potência + ezetimiba + terapia anti-PCSK9 para busca precoce de meta muito rigorosa.',
      statin_summary:   "Recomendação:\nestatina de alta intensidade.\n\nExemplos:\natorvastatina 40–80 mg\nrosuvastatina 20–40 mg",
      when_to_escalate: 'Manter estratégia combinada máxima tolerada e individualizar outras opções conforme resposta e contexto clínico.'
    }
  }.freeze

  # Returns { category_key:, category:, rationale: } or nil if ascvd10 is nil
  def self.classify(ascvd10:, has_extreme_risk:, has_very_high_risk:, has_high_risk:, has_aggravating_factor:)
    return nil if ascvd10.nil?

    key = if has_extreme_risk
            :extreme
          elsif has_very_high_risk
            :very_high
          elsif has_high_risk
            :high
          elsif ascvd10 >= 20.0
            :high
          elsif ascvd10 >= 5.0 && has_aggravating_factor
            :high
          elsif ascvd10 >= 5.0
            :intermediate
          elsif has_aggravating_factor
            :intermediate
          else
            :low
          end

    rationale = if has_extreme_risk
                  'Classificado como risco extremo por condição clínica que supera o valor isolado do PREVENT.'
                elsif has_very_high_risk
                  'Classificado como muito alto risco por doença aterosclerótica estabelecida ou equivalente.'
                elsif has_high_risk
                  'Classificado como alto risco por critério clínico adicional da diretriz.'
                elsif ascvd10 >= 20.0
                  'PREVENT ≥ 20% em 10 anos enquadra o paciente como alto risco.'
                elsif ascvd10 >= 5.0 && has_aggravating_factor
                  'PREVENT entre 5% e <20% com fator agravante reclassifica para alto risco.'
                elsif ascvd10 >= 5.0
                  'PREVENT entre 5% e <20% sem reclassificador informa risco intermediário.'
                elsif has_aggravating_factor
                  'PREVENT < 5% com fator agravante reclassifica para risco intermediário.'
                else
                  'PREVENT < 5% sem agravantes mantém classificação de baixo risco.'
                end

    { category_key: key, category: CATEGORIES[key], rationale: rationale }
  end
end
