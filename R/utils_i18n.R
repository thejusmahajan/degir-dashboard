# utils_i18n.R — Internationalization helpers

# Master translation dictionary
translations <- list(

  # ── App-level ──
  app_title          = c(de = "DeGIR Quality Registry Explorer", en = "DeGIR Quality Registry Explorer"),
  footer_synthetic   = c(de = "Synthetische Daten", en = "Synthetic Data"),

  # ── Navbar tabs ──
  tab_overview       = c(de = "Überblick",       en = "Overview"),
  tab_interventions  = c(de = "Eingriffe",       en = "Procedures"),
  tab_complications  = c(de = "Komplikationen",  en = "Complications"),
  tab_success        = c(de = "Erfolgsraten",    en = "Success Rates"),
  tab_doses          = c(de = "Strahlendosen",   en = "Radiation Doses"),
  tab_about          = c(de = "Über",            en = "About"),

  # ── Sidebar filters ──
  sidebar_title      = c(de = "Filter",          en = "Filters"),
  filter_clinic      = c(de = "Klinik",          en = "Clinic"),
  filter_all_clinics = c(de = "Alle Kliniken",   en = "All Clinics"),
  filter_daterange   = c(de = "Zeitraum",        en = "Date Range"),
  filter_date_sep    = c(de = " bis ",           en = " to "),
  filter_intervention= c(de = "Intervention",    en = "Intervention"),
  filter_modules     = c(de = "Module",          en = "Modules"),
  filter_reset       = c(de = "Filter zurücksetzen", en = "Reset Filters"),

  # ── Overview tab ──
  vb_procedures      = c(de = "Eingriffe",           en = "Procedures"),
  vb_clinics         = c(de = "Kliniken",            en = "Clinics"),
  vb_complication_rate= c(de = "Komplikationsrate",  en = "Complication Rate"),
  vb_success_rate    = c(de = "Erfolgsrate",         en = "Success Rate"),
  card_trend         = c(de = "Eingriffe pro Monat", en = "Procedures per Month"),
  card_module_dist   = c(de = "Modulverteilung",     en = "Module Distribution"),
  card_top15         = c(de = "Top 15 Interventionen", en = "Top 15 Interventions"),
  axis_month         = c(de = "Monat",               en = "Month"),
  axis_count_procedures = c(de = "Anzahl Eingriffe", en = "Number of Procedures"),
  axis_count         = c(de = "Anzahl",              en = "Count"),

  # ── Interventions tab ──
  select_own_clinic  = c(de = "Eigene Klinik auswählen", en = "Select Own Clinic"),
  btn_download_csv   = c(de = "Tabelle als CSV",         en = "Download as CSV"),
  card_int_freq      = c(de = "Interventionshäufigkeit: Eigene Klinik vs. Referenz",
                         en = "Intervention Frequency: Own Clinic vs. Reference"),
  card_detail_table  = c(de = "Detailtabelle",           en = "Detail Table"),
  legend_own_clinic  = c(de = "Eigene Klinik",           en = "Own Clinic"),
  legend_reference   = c(de = "Referenz",                en = "Reference"),
  axis_share_pct     = c(de = "Anteil der Eingriffe (%)", en = "Share of Procedures (%)"),
  col_own_clinic_pct = c(de = "Eigene Klinik (%)",       en = "Own Clinic (%)"),
  col_reference_pct  = c(de = "Referenz (%)",            en = "Reference (%)"),

  # ── Complications tab ──
  vb_major_comp      = c(de = "Major-Komplikationen",    en = "Major Complications"),
  vb_perm_damage     = c(de = "Dauerschäden",            en = "Permanent Damage"),
  vb_mortality       = c(de = "Eingriffsletalität",      en = "Procedure Mortality"),
  card_comp_heatmap  = c(de = "Komplikationsschwere nach Intervention",
                         en = "Complication Severity by Intervention"),
  comp_heatmap_note  = c(
    de = paste0(
      "Farbintensität = Anteil der Eingriffe mit dieser Komplikationsschwere. ",
      "A = kein Therapiebedarf, B = symptomatisch, C = Hospitalisation <48h, ",
      "D = Hospitalisation >48h, E = Dauerschäden, F = Eingriffsletalität."
    ),
    en = paste0(
      "Color intensity = proportion of procedures with this complication severity. ",
      "A = no treatment needed, B = symptomatic treatment, C = hospitalization <48h, ",
      "D = hospitalization >48h, E = permanent damage, F = procedure mortality."
    )
  ),
  card_comp_detail   = c(de = "Komplikationsdetails nach Intervention",
                         en = "Complication Details by Intervention"),
  axis_comp_grade    = c(de = "Komplikationsgrad", en = "Complication Grade"),
  hover_grade        = c(de = "Grad",              en = "Grade"),

  # ── Success tab ──
  card_success_bench = c(de = "Erfolgsraten nach Intervention (Eigene Klinik vs. Referenz)",
                         en = "Success Rates by Intervention (Own Clinic vs. Reference)"),
  card_stacked       = c(de = "Erfolg / Teilerfolg / Misserfolg — gestapelt",
                         en = "Success / Partial Success / Failure — Stacked"),
  axis_success_rate  = c(de = "Erfolgsrate",    en = "Success Rate"),
  axis_share         = c(de = "Anteil",         en = "Share"),
  legend_success     = c(de = "Erfolg",         en = "Success"),
  legend_partial     = c(de = "Teilerfolg",     en = "Partial Success"),
  legend_failure     = c(de = "Misserfolg",     en = "Failure"),
  col_source         = c(de = "Quelle",         en = "Source"),

  # ── Doses tab ──
  select_dose_metric = c(de = "Dosismetrik",               en = "Dose Metric"),
  input_min_cases    = c(de = "Min. Fälle pro Intervention", en = "Min. Cases per Intervention"),
  card_dose_dist     = c(de = "Dosisverteilung nach Intervention",
                         en = "Dose Distribution by Intervention"),
  dose_note          = c(
    de = "Box-Plots zeigen die Verteilung aller Kliniken. Blaue Punkte = Median der eigenen Klinik.",
    en = "Box plots show the distribution across all clinics. Blue points = median of own clinic."
  ),
  card_dose_summary  = c(de = "Zusammenfassung: Median (Q1–Q3)",  en = "Summary: Median (Q1–Q3)"),
  legend_all_clinics = c(de = "Alle Kliniken",                     en = "All Clinics"),
  legend_own_median  = c(de = "Eigene Klinik (Median)",            en = "Own Clinic (Median)"),

  # ── About tab ──
  about_title        = c(de = "Über dieses Dashboard",            en = "About This Dashboard"),
  about_notice_label = c(de = "Hinweis:",                         en = "Notice:"),
  about_notice_text  = c(
    de = paste0(
      " Dieses Dashboard verwendet ausschließlich ",
      "synthetische Daten",
      ", die durch Bootstrap-Resampling mit Perturbation aus anonymisierten Registerdaten ",
      "erzeugt wurden. Es enthält keine echten Patientendaten (DSGVO-konform)."
    ),
    en = paste0(
      " This dashboard uses exclusively ",
      "synthetic data",
      ", generated via bootstrap resampling with perturbation from anonymized registry data. ",
      "It contains no real patient data (GDPR compliant)."
    )
  ),
  about_what_title   = c(de = "Was zeigt dieses Dashboard?",      en = "What Does This Dashboard Show?"),
  about_what_text    = c(
    de = paste0(
      "Das DeGIR Quality Registry Explorer Dashboard ermöglicht die interaktive ",
      "Auswertung von Qualitätsdaten der interventionellen Radiologie. ",
      "Es dient als Ergänzung zu den statischen PDF-Jahresberichten und bietet:"
    ),
    en = paste0(
      "The DeGIR Quality Registry Explorer dashboard enables interactive ",
      "analysis of quality data from interventional radiology. ",
      "It serves as a complement to the static PDF annual reports and offers:"
    )
  ),
  about_bullet_1     = c(de = "Überblick über Eingriffszahlen, Komplikations- und Erfolgsraten",
                         en = "Overview of procedure counts, complication and success rates"),
  about_bullet_2     = c(de = "Vergleich der eigenen Klinik mit Referenzkliniken",
                         en = "Comparison of own clinic with reference clinics"),
  about_bullet_3     = c(de = "Interaktive Komplikations-Heatmap nach Schweregrad",
                         en = "Interactive complication heatmap by severity grade"),
  about_bullet_4     = c(de = "Benchmark-Analysen für Erfolgsraten",
                         en = "Benchmark analyses for success rates"),
  about_bullet_5     = c(de = "Strahlendosis-Verteilungen im Klinikvergleich",
                         en = "Radiation dose distributions in clinic comparison"),
  about_pipeline_title = c(de = "Daten-Pipeline",                 en = "Data Pipeline"),
  about_pipeline_text  = c(de = "Die Rohdaten durchlaufen eine mehrstufige Pipeline:",
                           en = "The raw data passes through a multi-stage pipeline:"),
  about_pipe_import  = c(de = "Import:",        en = "Import:"),
  about_pipe_import_t= c(de = " CSV aus samedi\u00AE-Export", en = " CSV from samedi\u00AE export"),
  about_pipe_clean   = c(de = "Bereinigung:",   en = "Cleaning:"),
  about_pipe_clean_t = c(de = " Kodierung, Modulkorrekturen, Ausschlüsse",
                         en = " Encoding, module corrections, exclusions"),
  about_pipe_calc    = c(de = "Berechnung:",    en = "Computation:"),
  about_pipe_calc_t  = c(de = " Komplikationsgrade, Erfolgsraten, abgeleitete Variablen",
                         en = " Complication grades, success rates, derived variables"),
  about_pipe_viz     = c(de = "Visualisierung:", en = "Visualization:"),
  about_pipe_viz_t   = c(de = " Dieses Dashboard / PDF-Berichte",
                         en = " This dashboard / PDF reports"),
  about_tech_title   = c(de = "Technologie",    en = "Technology"),
  about_author_title = c(de = "Autor",          en = "Author"),
  about_author_text  = c(de = "Thejus Mahajan — Praktikant bei ",
                         en = "Thejus Mahajan — Intern at "),
  about_author_period= c(de = " (Februar 2016 – April 2026)",
                         en = " (February 2016 – April 2026)"),
  about_source_title = c(de = "Quellcode",      en = "Source Code"),

  # ── Empty plot message ──
  empty_plot_msg     = c(de = "Keine Daten für die aktuelle Filterauswahl.",
                         en = "No data for the current filter selection.")
)

#' Translate a key to the given language
#' @param key Character key from the translations list
#' @param lang Language code: "de" or "en"
#' @return Translated string, or the key itself if not found
t_ <- function(key, lang = "de") {
  entry <- translations[[key]]
  if (is.null(entry)) return(key)
  result <- entry[[lang]]
  if (is.null(result)) return(entry[["de"]])
  result
}
