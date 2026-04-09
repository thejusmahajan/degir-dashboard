# Add English/German Language Switching to DeGIR Dashboard — PART 1: Instructions

## Your Role

You are an expert R/Shiny developer. Your task is to add **bilingual support (German / English)** to an existing Shiny dashboard. The user must be able to switch between languages via a dropdown in the top-left of the navbar. All visible UI text must update reactively when the language changes. **You must NOT break any existing functionality.**

**IMPORTANT:** The complete source code of all files is provided in a companion file (`gemini_i18n_prompt_part2.md`). Read BOTH files before starting.

## Context

**What this is:** A Shiny dashboard (bslib + plotly + DT) for exploring German interventional radiology quality registry data (DeGIR). Currently all UI text is in German. The dashboard has 6 tabs, a sidebar with filters, and uses Shiny modules.

**File structure:**
```
degir-dashboard/
├── app.R                    # Main entry point (UI + server)
├── R/
│   ├── utils_plots.R        # Color palette, plotly_layout(), fmt_pct(), empty_plot()
│   ├── utils_filters.R      # Sidebar filter UI + reactive filter chain
│   ├── mod_overview.R       # Overview tab (value boxes, trend, pie, top-15 bar)
│   ├── mod_interventions.R  # Interventions benchmarking tab
│   ├── mod_complications.R  # Complications heatmap tab
│   ├── mod_success.R        # Success rates benchmarking tab
│   ├── mod_doses.R          # Radiation doses tab
│   └── mod_about.R          # About page (static content)
├── data/synthetic_rawdata.rds
├── www/custom.css
└── DESCRIPTION
```

**Deployment:** shinyapps.io (no external i18n packages available — use pure R solution).

---

## Architecture Decision: Reactive Translation Dictionary

Use this pattern. Do NOT use shiny.i18n or any external i18n package.

### Step 1: Create `R/utils_i18n.R`

Create a new file `R/utils_i18n.R` with a single named list containing ALL translations. The function `t_()` takes a key and a language code, returns the translated string.

```r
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
  about_author_period= c(de = " (Dezember 2025 – April 2026)",
                         en = " (December 2025 – April 2026)"),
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
```

---

## CRITICAL RULES — READ BEFORE CODING

### Rule 1: NEVER translate data column names

The underlying data (`synthetic_rawdata.rds`) has German column names. These are used in `dplyr` pipelines, `df$ColumnName` references, and `factor()` levels. **Translating these will crash the app.**

**Column names that must NEVER be changed** (complete list):
- `customer_number`, `Behandlungsjahr`, `Behandlungsmonat`, `Intervention`
- `b1_int_behandlungsdatum`, `b1_int_region`, `ambulant`, `Geschlecht`
- `a_modul_a` through `a_modul_f`
- `Komplikationen`, `Major Komplikationen`
- `Kein Therapiebedarf, keine Konsequenzen`, `Symptomatische Behandlung`
- `Hospitalisation <48h`, `Hospitalisation >48h`
- `Dauerschäden`, `Eingriffsletalität`
- `Erfolg_computed` (and its factor levels: `"Erfolg"`, `"Teilerfolg"`, `"Misserfolg"`)
- `CTDI`, `DFP`, `DLP`, `DLZ`

### Rule 2: NEVER translate R variable names

Internal R variables like `n_eigen`, `n_ref`, `monat`, `Quelle`, etc. are code identifiers. Only translate **user-visible strings** that appear in the UI.

### Rule 3: DT table localization — conditional CDN

Currently tables use `language = list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json")`. When language is English, use `language = list()` (empty = DT default English). When German, keep the existing CDN URL.

### Rule 4: dateRangeInput language parameter

`dateRangeInput()` has a `language` parameter. Set it to `"de"` or `"en"` based on the active language. **This is a static UI element** — since the full UI is re-rendered when language changes, this will work automatically.

### Rule 5: The language selector must be a `selectInput` in the navbar

Place it using `bslib::nav_item()` in the `page_navbar()` call, positioned before the first `nav_panel()`. Use input ID `"lang"` with choices `c("Deutsch" = "de", "English" = "en")`, defaulting to `"de"`.

---

## PHASE 1: Create the translation file

1. Create `R/utils_i18n.R` with the exact code from the Architecture Decision section above.
2. **CHECKPOINT 1:** Verify the file has the `translations` list and the `t_()` function. Count the keys — there should be ~70 keys.

## PHASE 2: Modify `app.R`

### 2a. Source the new file

Add `source("R/utils_i18n.R")` **before** all other `source()` calls (line 20).

### 2b. Rebuild the UI to be server-generated

The UI must be built **inside the server** using `renderUI()` because `page_navbar()` tab titles need to change when the language changes. Replace the static `ui` definition with a minimal bootstrap wrapper:

```r
ui <- function(request) {
  page_fillable(
    theme = bs_theme(
      bootswatch = "flatly",
      base_font = font_google("Source Sans Pro"),
      heading_font = font_google("Source Sans Pro"),
      "navbar-bg" = "#2C3E50"
    ),
    tags$head(tags$link(rel = "stylesheet", href = "custom.css")),
    uiOutput("main_ui")
  )
}
```

### 2c. In the server function, render the full UI reactively

At the top of the server, define the `%||%` operator and the `lang` reactive:

```r
`%||%` <- function(a, b) if (!is.null(a)) a else b

lang <- reactive({ input$lang %||% "de" })
```

Then create `output$main_ui <- renderUI({...})` containing the entire `page_navbar(...)` call. Inside it:

1. **Language selector** — add as the first element:
```r
nav_item(
  selectInput("lang", NULL,
    choices = c("Deutsch" = "de", "English" = "en"),
    selected = isolate(input$lang) %||% "de",
    width = "130px"
  )
),
```

2. **Tab titles** — use `t_()`:
```r
nav_panel(title = t_("tab_overview", lang()), icon = bsicons::bs_icon("speedometer2"),
          mod_overview_ui("overview", lang()))
```
(Repeat for all 6 tabs)

3. **Sidebar** — pass `lang()` to `filter_sidebar_ui()`:
```r
sidebar = sidebar(
  title = t_("sidebar_title", lang()),
  width = 280,
  filter_sidebar_ui(rawdata, lang())
),
```

4. **Footer:**
```r
footer = div(
  class = "text-center text-muted small py-2",
  "DeGIR Quality Registry Explorer | ", t_("footer_synthetic", lang()), " | ",
  tags$a("GitHub", href = "https://github.com/thejusmahajan/degir-dashboard", target = "_blank")
)
```

5. **Pass `lang` to every module server** (the reactive, NOT `lang()`):
```r
mod_overview_server("overview", filtered_data, lang)
mod_interventions_server("interventions", benchmark_data, all_clinics, selected_clinic, lang)
mod_complications_server("complications", filtered_data, lang)
mod_success_server("success", benchmark_data, all_clinics, selected_clinic, lang)
mod_doses_server("doses", benchmark_data, all_clinics, selected_clinic, lang)
mod_about_server("about", lang)
```

**CHECKPOINT 2:** Verify `app.R` sources `utils_i18n.R`, has a `lang` reactive, renders everything with `t_()`, passes `lang` to all modules.

---

## PHASE 3: Modify `R/utils_filters.R`

### 3a. Add `lang` parameter to `filter_sidebar_ui()`

Change signature: `filter_sidebar_ui <- function(data, lang = "de")`

### 3b. Translate all filter labels

- `"Klinik"` → `t_("filter_clinic", lang)`
- `"Alle Kliniken"` → `t_("filter_all_clinics", lang)` (as the display name, value stays `"all"`)
- `"Zeitraum"` → `t_("filter_daterange", lang)`
- `language = "de"` → `language = if (lang == "de") "de" else "en"`
- `separator = " bis "` → `separator = t_("filter_date_sep", lang)`
- `"Intervention"` → `t_("filter_intervention", lang)`
- `"Module"` → `t_("filter_modules", lang)`
- `"Filter zurücksetzen"` → `t_("filter_reset", lang)`

**CHECKPOINT 3:** The `choices` **values** for clinic (`"all"`, clinic IDs), intervention, and modules must remain unchanged — only **display labels** change.

---

## PHASE 4: Modify `R/utils_plots.R`

### 4a. Make `empty_plot()` accept a `lang` parameter

```r
empty_plot <- function(lang = "de") {
  plotly::plot_ly() %>%
    plotly::layout(
      annotations = list(
        text = t_("empty_plot_msg", lang), ...
      ), ...
    )
}
```

**Update ALL call sites** across every module: `empty_plot()` → `empty_plot(lang())`.

**CHECKPOINT 4:** Search for every `empty_plot()` call. Count: `mod_overview.R` has 3, `mod_interventions.R` has 1, `mod_complications.R` has 1, `mod_success.R` has 3, `mod_doses.R` has 1. Total = 9. All must pass `lang()`.

---

## PHASE 5: Modify each module

For EVERY module: add `lang` as the **last parameter** in both `_ui` and `_server` functions. In `_ui`, `lang` is a plain string value. In `_server`, `lang` is a **reactive** — call it as `lang()`.

### 5a. `mod_overview.R`

**UI** — signature becomes `mod_overview_ui <- function(id, lang = "de")`. Replace:
- Value box titles: `"Eingriffe"` → `t_("vb_procedures", lang)`, etc.
- Card headers: `"Eingriffe pro Monat"` → `t_("card_trend", lang)`, etc.

**Server** — signature adds `lang` as last param. Replace axis labels:
- `xlab = "Monat"` → `xlab = t_("axis_month", lang())`
- `ylab = "Anzahl Eingriffe"` → `ylab = t_("axis_count_procedures", lang())`
- `xlab = "Anzahl"` → `xlab = t_("axis_count", lang())`

### 5b. `mod_interventions.R`

**UI** — translate: `"Eigene Klinik auswählen"`, `"Tabelle als CSV"`, card headers.

**Server** — translate:
- Plot trace names: `"Eigene Klinik"` → `t_("legend_own_clinic", lang())`
- `"Referenz"` → `t_("legend_reference", lang())`
- Axis: `"Anteil der Eingriffe (%)"` → `t_("axis_share_pct", lang())`
- Hover `<extra>` tags
- DT language: conditional on `lang()`:
  ```r
  dt_lang <- if (lang() == "de") list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json") else list()
  ```
- **WARNING:** Internal column names like `` `Eigene Klinik (%)` `` created by `dplyr::mutate()` are used downstream in the plot (`~\`Eigene Klinik (%)\``). Either keep these unchanged as internal names, OR rename them consistently in BOTH the mutate AND the plot references. Safest: keep internal names unchanged, only translate display labels in plot traces and DT headers.

### 5c. `mod_complications.R`

**UI** — translate 4 value box titles, 2 card headers, and the heatmap explanatory paragraph.

**Server** — translate:
- Hover: `"Grad "` → `t_("hover_grade", lang())`
- Axis: `"Komplikationsgrad"` → `t_("axis_comp_grade", lang())`
- DT column: `paste0("Grad ", grade_labels)` → `paste0(t_("hover_grade", lang()), " ", grade_labels)`
- DT language: conditional

### 5d. `mod_success.R`

**UI** — translate clinic selector, download button, 3 card headers.

**Server** — translate:
- `calc_rates` label: `"Eigene Klinik"` → `t_("legend_own_clinic", lang())`
- `"Referenz"` → `t_("legend_reference", lang())`
- All plot trace legend names and hover `<extra>` tags
- Axis labels
- The `Quelle` column values will be translated since `calc_rates` sets them
- DT language: conditional

### 5e. `mod_doses.R`

**UI** — translate clinic selector, dose metric label, min cases label, card headers, explanatory note.

**Server** — translate:
- `"Alle Kliniken"` → `t_("legend_all_clinics", lang())`
- `"Eigene Klinik (Median)"` → `t_("legend_own_median", lang())`
- Hover `<extra>` tags
- `summary_fn` labels: `"Eigene Klinik"`, `"Referenz"`
- DT language: conditional

### 5f. `mod_about.R`

**UI** — signature becomes `mod_about_ui <- function(id, lang = "de")`. Replace every German string with the corresponding `t_()` call (~20 strings: headings, paragraphs, list items, pipeline steps).

**CHECKPOINT 5:** Do a global grep for remaining German UI strings in `R/`. The ONLY German that should remain:
1. Data column names in `df$...`, `dplyr::filter(...)`, `factor(..., levels = ...)`
2. R comments
3. The `grade_cols` vector values in `mod_complications.R` (these are data column names)

---

## PHASE 6: Final self-audit

Run these checks BEFORE reporting completion:

### Check A: No broken column references
Search for every `df$` and `dplyr::filter(` and `dplyr::mutate(` call. Confirm none reference a translated string where a data column name is expected.

### Check B: No missing `lang` parameters
Every `_ui` function accepts `lang`. Every `_server` function accepts `lang` as reactive. `t_()` in server uses `lang()` (with parens). `t_()` in UI uses `lang` (without parens).

### Check C: No orphan translation keys
Every key in `t_()` calls exists in the `translations` list.

### Check D: Factor levels unchanged
`Erfolg_computed = factor(..., levels = c("Erfolg", "Teilerfolg", "Misserfolg"))` in `app.R` is unchanged.

### Check E: DT language toggle
Every `DT::datatable()` call has conditional language based on `lang()`.

### Check F: Module signatures match calls
Every module server call in `app.R` passes `lang` as last arg. The function definition accepts it.

### Check G: `%||%` operator defined
Either `rlang` is loaded or `%||%` is defined manually in `app.R`.

---

## Output format

For each file you modify, output the **complete modified file** (not diffs). Label each with its path. Order: `R/utils_i18n.R` (new), `app.R`, then each `R/*.R` alphabetically.

After all files, include a **VERIFICATION REPORT** confirming ✅ or ❌ for Checks A–G.

## ONE FINAL WARNING

**Do NOT modify** `data/`, `www/custom.css`, `DESCRIPTION`, or `.gitignore`. Only modify R source files. Do NOT install new packages. Do NOT rename module IDs (`"overview"`, `"interventions"`, etc.).
