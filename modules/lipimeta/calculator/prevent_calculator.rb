# frozen_string_literal: true

# AHA PREVENT Calculator — Ruby port
#
# Source: Khan SS et al. Circulation. 2023;148(24):1982-2004
#         doi: 10.1161/CIRCULATIONAHA.123.067626
# Faithfully translated from PreventCalculator.kt / AHA_prevent_equations.R

module PreventCalculator
  RISK_LABELS = {
    low:          'Baixo',
    borderline:   'Limítrofe',
    intermediate: 'Intermediário',
    high:         'Alto'
  }.freeze

  # mg/dL → mmol/L
  def self.mmol(mgdl)
    0.02586 * mgdl
  end

  # SDI decile (1-10) → tertile (0, 1, 2)
  def self.sdicat(sdi)
    case sdi
    when 1..3  then 0
    when 4..6  then 1
    when 7..10 then 2
    else raise ArgumentError, 'SDI must be 1-10'
    end
  end

  def self.adjust_uacr(uacr)
    uacr < 0.1 ? 0.1 : uacr
  end

  def self.logodds_to_percent(logor)
    100.0 * Math.exp(logor) / (1.0 + Math.exp(logor))
  end

  # Returns :low, :borderline, :intermediate, :high, or nil
  def self.classify_risk(ascvd10yr)
    return nil if ascvd10yr.nil?

    if    ascvd10yr < 5.0  then :low
    elsif ascvd10yr < 7.5  then :borderline
    elsif ascvd10yr < 20.0 then :intermediate
    else                        :high
    end
  end

  # CKD-EPI 2021 eGFR (without race variable)
  def self.calculate_egfr(creatinine:, age:, sex:)
    kappa      = sex == :female ? 0.7  : 0.9
    alpha      = sex == :female ? -0.241 : -0.302
    sex_factor = sex == :female ? 1.012 : 1.0
    ratio = creatinine / kappa
    142.0 *
      ([ratio, 1.0].min**alpha) *
      ([ratio, 1.0].max**-1.200) *
      (0.9938**age) *
      sex_factor
  end

  def self.calculate_bmi(weight_kg:, height_m:)
    return nil if height_m.nil? || height_m <= 0

    weight_kg / (height_m * height_m)
  end

  # -------------------------------------------------------------------------
  # PREVENT BASE
  # -------------------------------------------------------------------------
  def self.prevent_base(sex:, age:, tc:, hdl:, sbp:, dm:, smoking:, bmi:, egfr:, bptreat:, statin:)
    dm_d  = dm      ? 1.0 : 0.0
    smk_d = smoking ? 1.0 : 0.0
    bp_d  = bptreat ? 1.0 : 0.0
    st_d  = statin  ? 1.0 : 0.0

    age_t  = (age - 55.0) / 10.0
    age_t2 = age_t * age_t

    sbp_low   = sbp  ? ([sbp,  110.0].min - 110.0) / 20.0   : nil
    sbp_high  = sbp  ? ([sbp,  110.0].max - 130.0) / 20.0   : nil
    egfr_low  = egfr ? ([egfr,  60.0].min -  60.0) / (-15.0) : nil
    egfr_high = egfr ? ([egfr,  60.0].max -  90.0) / (-15.0) : nil
    bmi_low   = bmi  ? ([bmi,   30.0].min -  25.0) / 5.0    : nil
    bmi_high  = bmi  ? ([bmi,   30.0].max -  30.0) / 5.0    : nil

    non_hdl_mmol    = (tc && hdl) ? mmol(tc - hdl) - 3.5               : nil
    hdl_mmol        = hdl         ? (mmol(hdl) - 1.3) / 0.3            : nil
    non_hdl_tc_mmol = (tc && hdl) ? (mmol(tc) - mmol(hdl)) - 3.5      : nil

    cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil

    if sbp_low && sbp_high && egfr_low && egfr_high
      if sex == :female

        # CVD 10 — FEMALE
        if non_hdl_mmol && hdl_mmol
          lo = -3.307728 +
               0.7939329  * age_t       + 0.0305239  * non_hdl_mmol  -
               0.1606857  * hdl_mmol    - 0.2394003  * sbp_low       +
               0.3600780  * sbp_high    + 0.8667604  * dm_d          +
               0.5360739  * smk_d       + 0.6045917  * egfr_low      +
               0.0433769  * egfr_high   + 0.3151672  * bp_d          -
               0.1477655  * st_d        - 0.0663612  * bp_d * sbp_high +
               0.1197879  * st_d  * non_hdl_mmol -
               0.0819715  * age_t * non_hdl_mmol + 0.0306769 * age_t * hdl_mmol  -
               0.0946348  * age_t * sbp_high     - 0.2705700 * age_t * dm_d      -
               0.0787150  * age_t * smk_d        - 0.1637806 * age_t * egfr_low
          cvd10 = logodds_to_percent(lo)
        end

        # CVD 30 — FEMALE
        if non_hdl_mmol && hdl_mmol
          lo = -1.318827 +
               0.5503079  * age_t  - 0.0928369  * age_t2        +
               0.0409794  * non_hdl_mmol - 0.1663306 * hdl_mmol -
               0.1628654  * sbp_low      + 0.3299505 * sbp_high  +
               0.6793894  * dm_d         + 0.3196112 * smk_d     +
               0.1857101  * egfr_low     + 0.0553528 * egfr_high +
               0.2894000  * bp_d         - 0.0756880 * st_d      -
               0.0563670  * bp_d  * sbp_high   +
               0.1071019  * st_d  * non_hdl_mmol -
               0.0751438  * age_t * non_hdl_mmol + 0.0301786 * age_t * hdl_mmol  -
               0.0998776  * age_t * sbp_high     - 0.3206166 * age_t * dm_d      -
               0.1607862  * age_t * smk_d        - 0.1450788 * age_t * egfr_low
          cvd30 = logodds_to_percent(lo)
        end

        # ASCVD 10 — FEMALE
        if non_hdl_tc_mmol && hdl_mmol
          lo = -3.819975 +
               0.7198830  * age_t       + 0.1176967  * non_hdl_tc_mmol -
               0.1511850  * hdl_mmol    - 0.0835358  * sbp_low         +
               0.3592852  * sbp_high    + 0.8348585  * dm_d            +
               0.4831078  * smk_d       + 0.4864619  * egfr_low        +
               0.0397779  * egfr_high   + 0.2265309  * bp_d            -
               0.0592374  * st_d        - 0.0395762  * bp_d * sbp_high +
               0.0844423  * st_d  * non_hdl_tc_mmol -
               0.0567839  * age_t * non_hdl_tc_mmol + 0.0325692 * age_t * hdl_mmol  -
               0.1035985  * age_t * sbp_high        - 0.2417542 * age_t * dm_d      -
               0.0791142  * age_t * smk_d           - 0.1671492 * age_t * egfr_low
          ascvd10 = logodds_to_percent(lo)
        end

        # ASCVD 30 — FEMALE
        if non_hdl_tc_mmol && hdl_mmol
          lo = -1.974074 +
               0.4669202  * age_t  - 0.0893118  * age_t2          +
               0.1256901  * non_hdl_tc_mmol - 0.1542255 * hdl_mmol -
               0.0018093  * sbp_low          + 0.3229490 * sbp_high +
               0.6296707  * dm_d             + 0.2682920 * smk_d    +
               0.1001060  * egfr_low         + 0.0499663 * egfr_high +
               0.1875292  * bp_d             + 0.0152476 * st_d      -
               0.0276123  * bp_d  * sbp_high         +
               0.0736147  * st_d  * non_hdl_tc_mmol  -
               0.0521962  * age_t * non_hdl_tc_mmol  + 0.0316918 * age_t * hdl_mmol  -
               0.1046101  * age_t * sbp_high          - 0.2727793 * age_t * dm_d      -
               0.1530907  * age_t * smk_d             - 0.1299149 * age_t * egfr_low
          ascvd30 = logodds_to_percent(lo)
        end

        # HF 10 — FEMALE
        if bmi_low && bmi_high
          lo = -4.310409 +
               0.8998235  * age_t    - 0.4559771  * sbp_low   +
               0.3576505  * sbp_high + 1.0383460  * dm_d      +
               0.5839160  * smk_d   - 0.0072294  * bmi_low   +
               0.2997706  * bmi_high + 0.7451638  * egfr_low  +
               0.0557087  * egfr_high + 0.3534442 * bp_d      -
               0.0981511  * bp_d * sbp_high -
               0.0946663  * age_t * sbp_high  - 0.3581041 * age_t * dm_d   -
               0.1159453  * age_t * smk_d     - 0.0038780 * age_t * bmi_high -
               0.1884289  * age_t * egfr_low
          hf10 = logodds_to_percent(lo)
        end

        # HF 30 — FEMALE
        if bmi_low && bmi_high
          lo = -2.205379 +
               0.6254374  * age_t  - 0.0983038  * age_t2    -
               0.3919241  * sbp_low + 0.3142295  * sbp_high  +
               0.8330787  * dm_d    + 0.3438651  * smk_d     +
               0.0594874  * bmi_low + 0.2525536  * bmi_high  +
               0.2981642  * egfr_low + 0.0667159 * egfr_high +
               0.3339210  * bp_d    - 0.0893177  * bp_d * sbp_high -
               0.0974299  * age_t * sbp_high  - 0.4048550 * age_t * dm_d   -
               0.1982991  * age_t * smk_d     - 0.0035619 * age_t * bmi_high -
               0.1564215  * age_t * egfr_low
          hf30 = logodds_to_percent(lo)
        end

      else # MALE

        # CVD 10 — MALE
        if non_hdl_mmol && hdl_mmol
          lo = -3.031168 +
               0.7688528  * age_t       + 0.0736174  * non_hdl_mmol  -
               0.0954431  * hdl_mmol    - 0.4347345  * sbp_low       +
               0.3362658  * sbp_high    + 0.7692857  * dm_d          +
               0.4386871  * smk_d       + 0.5378979  * egfr_low      +
               0.0164827  * egfr_high   + 0.2888790  * bp_d          -
               0.1337349  * st_d        - 0.0475924  * bp_d * sbp_high +
               0.1502730  * st_d  * non_hdl_mmol -
               0.0517874  * age_t * non_hdl_mmol + 0.0191169 * age_t * hdl_mmol  -
               0.1049477  * age_t * sbp_high     - 0.2251948 * age_t * dm_d      -
               0.0895067  * age_t * smk_d        - 0.1543702 * age_t * egfr_low
          cvd10 = logodds_to_percent(lo)
        end

        # CVD 30 — MALE
        if non_hdl_mmol && hdl_mmol
          lo = -1.148204 +
               0.4627309  * age_t  - 0.0984281  * age_t2        +
               0.0836088  * non_hdl_mmol - 0.1029824 * hdl_mmol -
               0.2140352  * sbp_low      + 0.2904325 * sbp_high  +
               0.5331276  * dm_d         + 0.2141914 * smk_d     +
               0.1155556  * egfr_low     + 0.0603775 * egfr_high +
               0.2327140  * bp_d         - 0.0272112 * st_d      -
               0.0384488  * bp_d  * sbp_high   +
               0.1341920  * st_d  * non_hdl_mmol -
               0.0511759  * age_t * non_hdl_mmol + 0.0165865 * age_t * hdl_mmol  -
               0.1101437  * age_t * sbp_high     - 0.2585943 * age_t * dm_d      -
               0.1566406  * age_t * smk_d        - 0.1166776 * age_t * egfr_low
          cvd30 = logodds_to_percent(lo)
        end

        # ASCVD 10 — MALE
        if non_hdl_tc_mmol && hdl_mmol
          lo = -3.500655 +
               0.7099847  * age_t       + 0.1658663  * non_hdl_tc_mmol -
               0.1144285  * hdl_mmol    - 0.2837212  * sbp_low         +
               0.3239977  * sbp_high    + 0.7189597  * dm_d            +
               0.3956973  * smk_d       + 0.3690075  * egfr_low        +
               0.0203619  * egfr_high   + 0.2036522  * bp_d            -
               0.0865581  * st_d        - 0.0322916  * bp_d * sbp_high +
               0.1145630  * st_d  * non_hdl_tc_mmol -
               0.0300005  * age_t * non_hdl_tc_mmol + 0.0232747 * age_t * hdl_mmol  -
               0.0927024  * age_t * sbp_high        - 0.2018525 * age_t * dm_d      -
               0.0970527  * age_t * smk_d           - 0.1217081 * age_t * egfr_low
          ascvd10 = logodds_to_percent(lo)
        end

        # ASCVD 30 — MALE
        if non_hdl_tc_mmol && hdl_mmol
          lo = -1.736444 +
               0.3994099  * age_t  - 0.0937484  * age_t2          +
               0.1744643  * non_hdl_tc_mmol - 0.1202030 * hdl_mmol -
               0.0665117  * sbp_low          + 0.2753037 * sbp_high +
               0.4790257  * dm_d             + 0.1782635 * smk_d    -
               0.0218789  * egfr_low         + 0.0602553 * egfr_high +
               0.1421182  * bp_d             + 0.0135996 * st_d      -
               0.0218265  * bp_d  * sbp_high         +
               0.1013148  * st_d  * non_hdl_tc_mmol  -
               0.0312619  * age_t * non_hdl_tc_mmol  + 0.0206730 * age_t * hdl_mmol  -
               0.0920935  * age_t * sbp_high          - 0.2159947 * age_t * dm_d      -
               0.1548811  * age_t * smk_d             - 0.0712547 * age_t * egfr_low
          ascvd30 = logodds_to_percent(lo)
        end

        # HF 10 — MALE
        if bmi_low && bmi_high
          lo = -3.946391 +
               0.8972642  * age_t    - 0.6811466  * sbp_low   +
               0.3634461  * sbp_high + 0.9237760  * dm_d      +
               0.5023736  * smk_d   - 0.0485841  * bmi_low   +
               0.3726929  * bmi_high + 0.6926917  * egfr_low  +
               0.0251827  * egfr_high + 0.2980922 * bp_d      -
               0.0497731  * bp_d * sbp_high -
               0.1289201  * age_t * sbp_high  - 0.3040924 * age_t * dm_d   -
               0.1401688  * age_t * smk_d     + 0.0068126 * age_t * bmi_high -
               0.1797778  * age_t * egfr_low
          hf10 = logodds_to_percent(lo)
        end

        # HF 30 — MALE
        if bmi_low && bmi_high
          lo = -1.957510 +
               0.5681541  * age_t  - 0.1048388  * age_t2    -
               0.4761564  * sbp_low + 0.3032400  * sbp_high  +
               0.6840338  * dm_d    + 0.2656273  * smk_d     +
               0.0833107  * bmi_low + 0.2699900  * bmi_high  +
               0.2541805  * egfr_low + 0.0638923 * egfr_high +
               0.2583631  * bp_d    - 0.0391938  * bp_d * sbp_high -
               0.1269124  * age_t * sbp_high  - 0.3273572 * age_t * dm_d   -
               0.2043019  * age_t * smk_d     - 0.0182831 * age_t * bmi_high -
               0.1342618  * age_t * egfr_low
          hf30 = logodds_to_percent(lo)
        end
      end
    end

    cvd10, cvd30, ascvd10, ascvd30, hf10, hf30 =
      nullify(age, tc, hdl, sbp, egfr, bmi, nil, nil, cvd10, cvd30, ascvd10, ascvd30, hf10, hf30)

    build_result(ascvd10, cvd10, cvd30, ascvd30, hf10, hf30)
  end

  # -------------------------------------------------------------------------
  # PREVENT FULL
  # -------------------------------------------------------------------------
  def self.prevent_full(sex:, age:, tc:, hdl:, sbp:, dm:, smoking:, bmi:, egfr:,
                        bptreat:, statin:, uacr: nil, hba1c: nil, sdi: nil)
    dm_d  = dm      ? 1.0 : 0.0
    smk_d = smoking ? 1.0 : 0.0
    bp_d  = bptreat ? 1.0 : 0.0
    st_d  = statin  ? 1.0 : 0.0

    age_t  = (age - 55.0) / 10.0
    age_t2 = age_t * age_t

    sbp_low   = sbp  ? ([sbp,  110.0].min - 110.0) / 20.0   : nil
    sbp_high  = sbp  ? ([sbp,  110.0].max - 130.0) / 20.0   : nil
    egfr_low  = egfr ? ([egfr,  60.0].min -  60.0) / (-15.0) : nil
    egfr_high = egfr ? ([egfr,  60.0].max -  90.0) / (-15.0) : nil
    bmi_low   = bmi  ? ([bmi,   30.0].min -  25.0) / 5.0    : nil
    bmi_high  = bmi  ? ([bmi,   30.0].max -  30.0) / 5.0    : nil

    non_hdl_mmol    = (tc && hdl) ? mmol(tc - hdl) - 3.5          : nil
    hdl_mmol        = hdl         ? (mmol(hdl) - 1.3) / 0.3       : nil
    non_hdl_tc_mmol = (tc && hdl) ? (mmol(tc) - mmol(hdl)) - 3.5  : nil

    sdi_term = lambda do |c1, c2, miss|
      if sdi
        s = sdicat(sdi).to_f
        c1 * (2.0 - s) * s + c2 * (s - 1.0) * (0.5 * s)
      else
        miss
      end
    end

    uacr_term = lambda do |coef, miss|
      uacr ? coef * Math.log(adjust_uacr(uacr)) : miss
    end

    hba1c_term = lambda do |c_dm, c_nodm, miss|
      hba1c ? c_dm * (hba1c - 5.3) * dm_d + c_nodm * (hba1c - 5.3) * (1.0 - dm_d) : miss
    end

    cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil

    if sbp_low && sbp_high && egfr_low && egfr_high
      if sex == :female

        # CVD 10 — FEMALE FULL
        if non_hdl_mmol && hdl_mmol
          lo = -3.860385 +
               0.7716794  * age_t       + 0.0062109  * non_hdl_mmol  -
               0.1547756  * hdl_mmol    - 0.1933123  * sbp_low       +
               0.3071217  * sbp_high    + 0.4967530  * dm_d          +
               0.4666050  * smk_d       + 0.4780697  * egfr_low      +
               0.0529077  * egfr_high   + 0.3034892  * bp_d          -
               0.1556524  * st_d        - 0.0667026  * bp_d * sbp_high +
               0.1061825  * st_d  * non_hdl_mmol -
               0.0742271  * age_t * non_hdl_mmol + 0.0288245 * age_t * hdl_mmol  -
               0.0875188  * age_t * sbp_high     - 0.2267102 * age_t * dm_d      -
               0.0676125  * age_t * smk_d        - 0.1493231 * age_t * egfr_low  +
               sdi_term.call(0.1361989, 0.2261596, 0.1804508) +
               uacr_term.call(0.1645922, 0.0198413) +
               hba1c_term.call(0.1298513, 0.1412555, -0.0031658)
          cvd10 = logodds_to_percent(lo)
        end

        # ASCVD 10 — FEMALE FULL
        if non_hdl_tc_mmol && hdl_mmol
          lo = -4.291503 +
               0.7023067  * age_t       + 0.0898765  * non_hdl_tc_mmol -
               0.1407316  * hdl_mmol    - 0.0256648  * sbp_low         +
               0.3145110  * sbp_high    + 0.4799217  * dm_d            +
               0.4062049  * smk_d       + 0.3847744  * egfr_low        +
               0.0495174  * egfr_high   + 0.2133861  * bp_d            -
               0.0678552  * st_d        - 0.0451416  * bp_d * sbp_high +
               0.0788187  * st_d  * non_hdl_tc_mmol -
               0.0535985  * age_t * non_hdl_tc_mmol + 0.0291762 * age_t * hdl_mmol  -
               0.0961839  * age_t * sbp_high        - 0.2001466 * age_t * dm_d      -
               0.0586472  * age_t * smk_d           - 0.1537791 * age_t * egfr_low  +
               sdi_term.call(0.1413965, 0.2281360, 0.1588908) +
               uacr_term.call(0.1371824, 0.0061613) +
               hba1c_term.call(0.1231920, 0.1410572, 0.0058660)
          ascvd10 = logodds_to_percent(lo)
        end

        # HF 10 — FEMALE FULL
        if bmi_low && bmi_high
          lo = -4.896524 +
               0.8842090  * age_t    - 0.4214740  * sbp_low   +
               0.3002919  * sbp_high + 0.6170359  * dm_d      +
               0.5380269  * smk_d   - 0.0191335  * bmi_low   +
               0.2764302  * bmi_high + 0.5975847  * egfr_low  +
               0.0654197  * egfr_high + 0.3313614 * bp_d      -
               0.1002304  * bp_d * sbp_high -
               0.0845363  * age_t * sbp_high  - 0.2989062 * age_t * dm_d   -
               0.1111354  * age_t * smk_d     + 0.0008104 * age_t * bmi_high -
               0.1666635  * age_t * egfr_low  +
               sdi_term.call(0.1213034, 0.2314147, 0.1819138) +
               uacr_term.call(0.1948135, 0.0395368) +
               hba1c_term.call(0.1766680, 0.1614911, -0.0010583)
          hf10 = logodds_to_percent(lo)
        end

        # CVD 30 — FEMALE FULL
        if non_hdl_mmol && hdl_mmol
          lo = -1.748475 +
               0.5073749  * age_t  - 0.0981751  * age_t2        +
               0.0162303  * non_hdl_mmol - 0.1617147 * hdl_mmol -
               0.1111241  * sbp_low      + 0.2829460 * sbp_high  +
               0.4004069  * dm_d         + 0.2918701 * smk_d     +
               0.1017102  * egfr_low     + 0.0622643 * egfr_high +
               0.2872416  * bp_d         - 0.0768135 * st_d      -
               0.0557282  * bp_d  * sbp_high   +
               0.0917585  * st_d  * non_hdl_mmol -
               0.0679131  * age_t * non_hdl_mmol + 0.0290760 * age_t * hdl_mmol  -
               0.0907755  * age_t * sbp_high     - 0.2702118 * age_t * dm_d      -
               0.1373216  * age_t * smk_d        - 0.1255864 * age_t * egfr_low  +
               sdi_term.call(0.1067741, 0.1853138, 0.1567115) +
               uacr_term.call(0.1028065, -0.0006181) +
               hba1c_term.call(0.0925285, 0.0975598, 0.0101713)
          cvd30 = logodds_to_percent(lo)
        end

        # ASCVD 30 — FEMALE FULL
        if non_hdl_tc_mmol && hdl_mmol
          lo = -2.314066 +
               0.4386739  * age_t  - 0.0921956  * age_t2          +
               0.0977728  * non_hdl_tc_mmol - 0.1453525 * hdl_mmol +
               0.0590925  * sbp_low          + 0.2862862 * sbp_high +
               0.3669136  * dm_d             + 0.2354695 * smk_d    +
               0.0354338  * egfr_low         + 0.0573093 * egfr_high +
               0.1840085  * bp_d             + 0.0117504 * st_d      -
               0.0331945  * bp_d  * sbp_high         +
               0.0664311  * st_d  * non_hdl_tc_mmol  -
               0.0492826  * age_t * non_hdl_tc_mmol  + 0.0288888 * age_t * hdl_mmol  -
               0.0964709  * age_t * sbp_high          - 0.2279648 * age_t * dm_d      -
               0.1204050  * age_t * smk_d             - 0.1157635 * age_t * egfr_low  +
               sdi_term.call(0.1107632, 0.1840367, 0.1308962) +
               uacr_term.call(0.0810739, -0.0147785) +
               hba1c_term.call(0.0794709, 0.1002615, 0.0173010)
          ascvd30 = logodds_to_percent(lo)
        end

        # HF 30 — FEMALE FULL
        if bmi_low && bmi_high
          lo = -2.642208 +
               0.5927507  * age_t  - 0.1028754  * age_t2    -
               0.3593781  * sbp_low + 0.2628556  * sbp_high  +
               0.5113472  * dm_d    + 0.3473440  * smk_d     +
               0.0564656  * bmi_low + 0.2363857  * bmi_high  +
               0.1971295  * egfr_low + 0.0735227 * egfr_high +
               0.3219386  * bp_d    - 0.0880321  * bp_d * sbp_high -
               0.0863132  * age_t * sbp_high  - 0.3425359 * age_t * dm_d   -
               0.1814050  * age_t * smk_d     + 0.0031285 * age_t * bmi_high -
               0.1356989  * age_t * egfr_low  +
               sdi_term.call(0.0847634, 0.1839700, 0.1485802) +
               uacr_term.call(0.1273306, 0.0167008) +
               hba1c_term.call(0.1378342, 0.1138832, 0.0138979)
          hf30 = logodds_to_percent(lo)
        end

      else # MALE FULL

        # CVD 10 — MALE FULL
        if non_hdl_mmol && hdl_mmol
          lo = -3.631387 +
               0.7847578  * age_t       + 0.0534485  * non_hdl_mmol  -
               0.0911282  * hdl_mmol    - 0.4921973  * sbp_low       +
               0.2972415  * sbp_high    + 0.4527054  * dm_d          +
               0.3726641  * smk_d       + 0.3886854  * egfr_low      +
               0.0081661  * egfr_high   + 0.2508052  * bp_d          -
               0.1538484  * st_d        - 0.0474695  * bp_d * sbp_high +
               0.1415382  * st_d  * non_hdl_mmol -
               0.0436455  * age_t * non_hdl_mmol + 0.0199549 * age_t * hdl_mmol  -
               0.1022686  * age_t * sbp_high     - 0.1762507 * age_t * dm_d      -
               0.0715873  * age_t * smk_d        - 0.1428668 * age_t * egfr_low  +
               sdi_term.call(0.0802431, 0.2750730, 0.1447590) +
               uacr_term.call(0.1772853, 0.1095674) +
               hba1c_term.call(0.1165698, 0.1048297, -0.0230072)
          cvd10 = logodds_to_percent(lo)
        end

        # ASCVD 10 — MALE FULL
        if non_hdl_tc_mmol && hdl_mmol
          lo = -3.969788 +
               0.7128741  * age_t       + 0.1465201  * non_hdl_tc_mmol -
               0.1125794  * hdl_mmol    - 0.3387216  * sbp_low         +
               0.2980252  * sbp_high    + 0.3995830  * dm_d            +
               0.3379111  * smk_d       + 0.2582604  * egfr_low        +
               0.0147769  * egfr_high   + 0.1686621  * bp_d            -
               0.1073619  * st_d        - 0.0381038  * bp_d * sbp_high +
               0.1034169  * st_d  * non_hdl_tc_mmol -
               0.0228755  * age_t * non_hdl_tc_mmol + 0.0267453 * age_t * hdl_mmol  -
               0.0897449  * age_t * sbp_high        - 0.1497464 * age_t * dm_d      -
               0.0772060  * age_t * smk_d           - 0.1198368 * age_t * egfr_low  +
               sdi_term.call(0.0651121, 0.2676683, 0.1388492) +
               uacr_term.call(0.1375837, 0.0652944) +
               hba1c_term.call(0.1012820, 0.1092726, -0.0112852)
          ascvd10 = logodds_to_percent(lo)
        end

        # HF 10 — MALE FULL
        if bmi_low && bmi_high
          lo = -4.663513 +
               0.9095703  * age_t    - 0.6765184  * sbp_low   +
               0.3111651  * sbp_high + 0.5535052  * dm_d      +
               0.4326811  * smk_d   - 0.0854286  * bmi_low   +
               0.3551736  * bmi_high + 0.5102245  * egfr_low  +
               0.0154720  * egfr_high + 0.2570964 * bp_d      -
               0.0591177  * bp_d * sbp_high -
               0.1219056  * age_t * sbp_high  - 0.2437577 * age_t * dm_d   -
               0.1053630  * age_t * smk_d     + 0.0037907 * age_t * bmi_high -
               0.1660207  * age_t * egfr_low  +
               sdi_term.call(0.1106372, 0.3371204, 0.1694628) +
               uacr_term.call(0.2164607, 0.1702805) +
               hba1c_term.call(0.1482970, 0.1234088, -0.0234637)
          hf10 = logodds_to_percent(lo)
        end

        # CVD 30 — MALE FULL
        if non_hdl_mmol && hdl_mmol
          lo = -1.504558 +
               0.4427595  * age_t  - 0.1064108  * age_t2        +
               0.0629381  * non_hdl_mmol - 0.1015427 * hdl_mmol -
               0.2542326  * sbp_low      + 0.2549679 * sbp_high  +
               0.3338350  * dm_d         + 0.1873833 * smk_d     +
               0.0246102  * egfr_low     + 0.0552014 * egfr_high +
               0.1979729  * bp_d         - 0.0407714 * st_d      -
               0.0365522  * bp_d  * sbp_high   +
               0.1232822  * st_d  * non_hdl_mmol -
               0.0441334  * age_t * non_hdl_mmol + 0.0177865 * age_t * hdl_mmol  -
               0.1046657  * age_t * sbp_high     - 0.2116113 * age_t * dm_d      -
               0.1277905  * age_t * smk_d        - 0.0955922 * age_t * egfr_low  +
               sdi_term.call(0.0256704, 0.1887637, 0.0892410) +
               uacr_term.call(0.0894596, 0.0710124) +
               hba1c_term.call(0.0676202, 0.0634090, 0.0038783)
          cvd30 = logodds_to_percent(lo)
        end

        # ASCVD 30 — MALE FULL
        if non_hdl_tc_mmol && hdl_mmol
          lo = -1.985368 +
               0.3743566  * age_t  - 0.0995499  * age_t2          +
               0.1544808  * non_hdl_tc_mmol - 0.1215297 * hdl_mmol -
               0.1083968  * sbp_low          + 0.2555179 * sbp_high +
               0.2696998  * dm_d             + 0.1628432 * smk_d    -
               0.0775070  * egfr_low         + 0.0583407 * egfr_high +
               0.1120322  * bp_d             - 0.0025063 * st_d      -
               0.0256116  * bp_d  * sbp_high         +
               0.0886745  * st_d  * non_hdl_tc_mmol  -
               0.0254507  * age_t * non_hdl_tc_mmol  + 0.0244639 * age_t * hdl_mmol  -
               0.0869146  * age_t * sbp_high          - 0.1657450 * age_t * dm_d      -
               0.1244714  * age_t * smk_d             - 0.0624552 * age_t * egfr_low  +
               sdi_term.call(0.0156750, 0.1864231, 0.0845697) +
               uacr_term.call(0.0560171, 0.0252244) +
               hba1c_term.call(0.0501422, 0.0722905, 0.0114945)
          ascvd30 = logodds_to_percent(lo)
        end

        # HF 30 — MALE FULL
        if bmi_low && bmi_high
          lo = -2.425439 +
               0.5478829  * age_t  - 0.1111928  * age_t2    -
               0.4547346  * sbp_low + 0.2527602  * sbp_high  +
               0.4385384  * dm_d    + 0.2397952  * smk_d     +
               0.0640931  * bmi_low + 0.2643081  * bmi_high  +
               0.1354588  * egfr_low + 0.0570689 * egfr_high +
               0.2206660  * bp_d    - 0.0436769  * bp_d * sbp_high -
               0.1168376  * age_t * sbp_high  - 0.2730055 * age_t * dm_d   -
               0.1573691  * age_t * smk_d     - 0.0174998 * age_t * bmi_high -
               0.1128676  * age_t * egfr_low  +
               sdi_term.call(0.0577460, 0.2446441, 0.1076782) +
               uacr_term.call(0.1233486, 0.1274796) +
               hba1c_term.call(0.0985062, 0.0804844, 0.0022806)
          hf30 = logodds_to_percent(lo)
        end
      end
    end

    cvd10, cvd30, ascvd10, ascvd30, hf10, hf30 =
      nullify(age, tc, hdl, sbp, egfr, bmi, uacr, hba1c, cvd10, cvd30, ascvd10, ascvd30, hf10, hf30)

    build_result(ascvd10, cvd10, cvd30, ascvd30, hf10, hf30)
  end

  # -------------------------------------------------------------------------
  # Private helpers
  # -------------------------------------------------------------------------
  def self.nullify(age, tc, hdl, sbp, egfr, bmi, uacr, hba1c,
                   cvd10, cvd30, ascvd10, ascvd30, hf10, hf30)
    if age < 30 || age > 79
      return [nil, nil, nil, nil, nil, nil]
    elsif age > 59
      cvd30 = ascvd30 = hf30 = nil
    end

    if tc.nil?  || tc  < 130 || tc  > 320  then cvd10 = cvd30 = ascvd10 = ascvd30 = nil end
    if hdl.nil? || hdl <  20 || hdl > 100  then cvd10 = cvd30 = ascvd10 = ascvd30 = nil end
    if sbp.nil? || sbp <  90 || sbp > 200  then cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil end
    if egfr.nil? || egfr <= 0              then cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil end
    if bmi.nil?  || bmi < 18.5 || bmi >= 40 then hf10 = hf30 = nil end
    if !uacr.nil?  && uacr  < 0  then cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil end
    if !hba1c.nil? && hba1c <= 0 then cvd10 = cvd30 = ascvd10 = ascvd30 = hf10 = hf30 = nil end

    [cvd10, cvd30, ascvd10, ascvd30, hf10, hf30]
  end
  private_class_method :nullify

  def self.build_result(ascvd10, cvd10, cvd30, ascvd30, hf10, hf30)
    cat = classify_risk(ascvd10)
    {
      cvd10:        cvd10,
      cvd30:        cvd30,
      ascvd10:      ascvd10,
      ascvd30:      ascvd30,
      hf10:         hf10,
      hf30:         hf30,
      risk_category: cat,
      risk_label:    cat ? RISK_LABELS[cat] : 'Indeterminado'
    }
  end
  private_class_method :build_result
end
