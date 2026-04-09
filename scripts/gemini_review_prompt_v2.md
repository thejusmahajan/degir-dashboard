# Deep Code Review — DeGIR Quality Registry Explorer (Post-Fix v2)

You are an expert R/Shiny code reviewer. This is a **second-pass review** of a Shiny dashboard that has already been through one round of review + fixes. Your job is to go **deeper** — find nuanced logic bugs, UI/UX design mistakes, edge cases, reactive graph issues, and subtle data-handling errors that a first-pass review would miss.

## Context

- **What:** Interactive Shiny dashboard for benchmarking interventional radiology clinics against each other using quality registry data.
- **Audience:** German-speaking radiologists comparing their clinic's performance to reference clinics.
- **Data:** Synthetic (10K rows, 19 clinics, 32 interventions, ~30 columns). Loaded from `data/synthetic_rawdata.rds`.
- **Framework:** bslib (Bootstrap 5) with `page_navbar`, plotly charts, DT tables, Shiny modules.
- **Architecture:** Dual-reactive filter system — `filtered` (includes clinic filter) for overview/complications tabs, `benchmark` (excludes clinic filter) for benchmarking tabs that need both own + reference data.

## Previous Fixes Already Applied

These issues have been fixed. Do NOT re-report them:
1. Global clinic filter no longer kills benchmarking tabs (dual-reactive architecture)
2. `bsicons` and `readr` added to DESCRIPTION
3. Interventions tab uses proportions not absolute counts
4. `fmt_pct()` handles NaN/NA safely
5. Heatmap uses dynamic colorscale (zmin/zmax)
6. Success and doses tabs cap at top 15 interventions
7. About page correctly says "Bootstrap-Resampling" not "synthpop"
8. Color palette is now colorblind-friendly (blue-orange)

## Review Checklist — Go Deep

### A. Reactive Graph & Data Flow

1. **Reactive dependency chains:** Trace every reactive from `input$*` through `make_filtered_data()` to each module's output. Are there any circular dependencies, unnecessary invalidations, or missing dependencies?
2. **Race conditions:** When the sidebar clinic selector is "Alle Kliniken" and a benchmark tab's own clinic selector is set, what happens? Does `global_clinic()` return `NULL`? Do the modules handle this correctly?
3. **Module isolation:** The sidebar filter inputs (`clinic`, `daterange`, `intervention`, `modules`, `reset`) are NOT namespaced — they live in the global namespace. The modules access `filtered_data()` and `benchmark_data()` as passed reactives. Is there any namespace collision risk between modules? (e.g., two modules both defining `input$dose_metric`).
4. **Observer lifecycle:** `observe({})` blocks in mod_interventions, mod_success, and mod_doses update their local clinic selector. When does this fire? Could it fire before `full_data` is available? What happens on app startup when `global_clinic()` is `NULL`?
5. **Stale reactive values:** If user changes the global sidebar clinic from "Klinik_01" to "all", the benchmark modules still show their local `selected_clinic` / `bench_clinic` / `dose_clinic` as "Klinik_01". Is this correct behavior or confusing?

### B. Data Correctness & Edge Cases

6. **Empty data propagation:** Trace what happens when filters return 0 rows through EVERY module. Are there any places where `nrow(df) == 0` checks are missing? What about `NULL` checks?
7. **Module filter logic:** `rowSums(df[, input$modules, drop = FALSE], na.rm = TRUE) > 0` — what if a module column contains values other than 0/1 (e.g., NA, 2, -1)? Is this robust?
8. **Date filtering:** `b1_int_behandlungsdatum >= input$daterange[1]` — what if `daterange` contains `NA` (e.g., user clears one of the date fields)?
9. **Factor level consistency:** `Erfolg_computed` is coerced to factor with levels `c("Erfolg", "Teilerfolg", "Misserfolg")` in app.R. What happens if the synthetic data contains values outside these levels (e.g., `NA`, empty string, or a typo)?
10. **Intervention with 0 cases in one group:** In `mod_success.R`, `full_join(own, ref)` could produce `NA` where an intervention exists in reference but not in own clinic. The code uses `replace_na` for the benchmark plot, but does the stacked plot handle this? Does the detail table?
11. **Complication column matching:** `intersect(grade_cols, colnames(df))` matches column VALUES (long German strings) against column names. This is correct only if the columns are literally named "Kein Therapiebedarf, keine Konsequenzen" etc. Verify this assumption is safe.
12. **`if` vs `ifelse` in dplyr mutate:** In `mod_interventions.R` line 65: `if (n_own_total > 0) round(...) else 0`. This is a scalar `if` inside `mutate()`. Does this work correctly when `n_own_total` is a single value? (It should, since it's defined outside the pipe, but verify.)

### C. UI/UX Design

13. **Clinic selector redundancy:** Three tabs (Interventions, Success, Doses) each have their own clinic selector that's pre-populated from the global sidebar. If the user changes the global sidebar clinic, do the module-level selectors update? Or do they only sync on first load?
14. **Reset button scope:** The reset handler in `app.R` resets global sidebar inputs but NOT the module-level clinic selectors. After reset, the global sidebar says "Alle Kliniken" but the Interventions tab still shows the previously selected clinic. Is this intentional?
15. **German localization completeness:** Check ALL user-facing strings. Are there any English strings that should be German? (e.g., DT search labels, plotly hover text, button labels, axis labels)
16. **plotly hover templates:** Check every `hovertemplate` and `hoverinfo` for correctness. Do they show meaningful info? Are units included?
17. **Value box behavior on "Alle Kliniken":** Overview tab value boxes show complication rate and success rate for ALL clinics combined when "Alle Kliniken" is selected. Is this misleading? Should it say "Alle Kliniken" somewhere to clarify scope?
18. **Trend plot x-axis:** The trend plot uses `format(date, "%Y-%m")` as x-axis. With synthetic data spanning potentially many years, does the x-axis become unreadable? Is it sorted correctly as character strings?
19. **Download button placement:** Success and Interventions tabs have download buttons. Complications and Doses tabs don't. Is this inconsistent?
20. **Card header icons:** Overview uses no icons in card headers. Complications tab uses no icons. About tab uses an icon. Is this inconsistent?

### D. Performance & Scalability

21. **`full_data` is passed to 3 modules:** Interventions, Success, and Doses all receive `rawdata` as `full_data` — the full unfiltered dataset (10K rows). This is used only to populate clinic dropdown choices. Is there a more efficient way? Could this cause memory issues on shinyapps.io with larger data?
22. **Repeated clinic list computation:** Each of the 3 benchmark modules computes `sort(unique(full_data$customer_number))` independently inside their `observe()`. Should this be computed once?
23. **Multiple `filtered_data()` calls in one render:** In `mod_overview.R`, the 4 value boxes each call `filtered_data()` independently. Does Shiny cache the reactive value, or does this trigger 4 separate filter computations?
24. **Large DT tables:** Are any DT tables missing server-side processing (`server = TRUE` in `renderDT`)? With 10K rows this is fine, but at scale?

### E. Code Quality & Maintainability

25. **Inconsistent module server signatures:** `mod_complications_server(id, filtered_data)` takes 2 args. `mod_interventions_server(id, filtered_data, full_data, global_clinic)` takes 4 args. `mod_about_server(id)` takes 1 arg. Is there a pattern issue?
26. **Magic numbers:** Check for hardcoded values (e.g., `n >= 5`, `n >= 10`, `slice_head(n = 15)`, `height = "500px"`). Are these consistent across modules? Should any be configurable?
27. **Error handling:** Is there any `tryCatch` or `validate(need(...))` usage? What happens if a column referenced in the code doesn't exist in the data?
28. **CSS specificity:** Does `custom.css` target any classes that might conflict with bslib/Bootstrap 5 internals?

### F. Deployment Readiness

29. **shinyapps.io compatibility:** Are there any file path issues (e.g., case sensitivity)? Any system dependencies not available on shinyapps.io?
30. **DESCRIPTION completeness:** Are ALL packages used in the code listed in DESCRIPTION? (Check every `library()` call and every `pkg::func()` call.)
31. **Font loading:** `font_google("Source Sans Pro")` requires internet access. Does this work offline or on restricted networks?

## Report Format

For each finding, provide:

```
### [SEVERITY] [ID]: [One-line title]

**Location:** file:line_number(s)
**Issue:** Precise description of the problem
**Impact:** What goes wrong and when
**Fix:** Exact code change (before/after)
```

Severity levels: CRITICAL (app crashes or shows wrong data), HIGH (significant UX problem or data distortion), MEDIUM (noticeable but not breaking), LOW (minor polish), INFO (observation, no fix needed).

**Important:** Do NOT report issues already listed in "Previous Fixes Already Applied" above. Focus on NEW findings only.

---

## Source Code (All Files)

### app.R

```r
# app.R — DeGIR Quality Registry Explorer
# Main Shiny application entry point

library(shiny)
library(bslib)
library(plotly)
library(DT)
library(dplyr)
library(tidyr)
library(stringr)
library(forcats)
library(lubridate)
library(scales)
library(shinycssloaders)
library(htmltools)
library(bsicons)
library(readr)

# Source modules and utilities
source("R/utils_plots.R")
source("R/utils_filters.R")
source("R/mod_overview.R")
source("R/mod_interventions.R")
source("R/mod_complications.R")
source("R/mod_success.R")
source("R/mod_doses.R")
source("R/mod_about.R")

# --- Load data ---
rawdata <- readRDS("data/synthetic_rawdata.rds")

# Ensure key columns are correct types
rawdata <- rawdata %>%
  mutate(
    customer_number = as.character(customer_number),
    Intervention = as.character(Intervention),
    b1_int_behandlungsdatum = as.Date(b1_int_behandlungsdatum),
    Behandlungsjahr = as.integer(Behandlungsjahr),
    Behandlungsmonat = as.integer(Behandlungsmonat),
    Erfolg_computed = factor(Erfolg_computed,
                             levels = c("Erfolg", "Teilerfolg", "Misserfolg"))
  )

# --- UI ---
ui <- page_navbar(
  title = "DeGIR Quality Registry Explorer",
  theme = bs_theme(
    bootswatch = "flatly",
    base_font = font_google("Source Sans Pro"),
    heading_font = font_google("Source Sans Pro"),
    "navbar-bg" = "#2C3E50"
  ),
  sidebar = sidebar(
    title = "Filter",
    width = 280,
    filter_sidebar_ui(rawdata)
  ),
  nav_panel(
    title = "Überblick",
    icon = bsicons::bs_icon("speedometer2"),
    mod_overview_ui("overview")
  ),
  nav_panel(
    title = "Eingriffe",
    icon = bsicons::bs_icon("list-task"),
    mod_interventions_ui("interventions")
  ),
  nav_panel(
    title = "Komplikationen",
    icon = bsicons::bs_icon("exclamation-triangle"),
    mod_complications_ui("complications")
  ),
  nav_panel(
    title = "Erfolgsraten",
    icon = bsicons::bs_icon("graph-up"),
    mod_success_ui("success")
  ),
  nav_panel(
    title = "Strahlendosen",
    icon = bsicons::bs_icon("radioactive"),
    mod_doses_ui("doses")
  ),
  nav_panel(
    title = "Über",
    icon = bsicons::bs_icon("info-circle"),
    mod_about_ui("about")
  ),
  header = tags$head(
    tags$link(rel = "stylesheet", href = "custom.css")
  ),
  footer = div(
    class = "text-center text-muted small py-2",
    "DeGIR Quality Registry Explorer | Synthetische Daten | ",
    tags$a("GitHub", href = "https://github.com/thejusmahajan/degir-dashboard",
           target = "_blank")
  )
)

# --- Server ---
server <- function(input, output, session) {

  # Central filtered data reactives
  data_reactives <- make_filtered_data(rawdata, input)
  filtered_data <- data_reactives$filtered       # clinic + all filters
  benchmark_data <- data_reactives$benchmark     # all filters EXCEPT clinic
  selected_clinic <- data_reactives$selected_clinic

  # Reset filters
  observeEvent(input$reset, {
    date_range <- range(rawdata$b1_int_behandlungsdatum, na.rm = TRUE)
    updateSelectInput(session, "clinic", selected = "all")
    updateDateRangeInput(session, "daterange", start = date_range[1], end = date_range[2])
    updateSelectInput(session, "intervention", selected = character(0))
    updateCheckboxGroupInput(session, "modules", selected = character(0))
  })

  # Module servers
  mod_overview_server("overview", filtered_data)
  mod_interventions_server("interventions", benchmark_data, rawdata, selected_clinic)
  mod_complications_server("complications", filtered_data)
  mod_success_server("success", benchmark_data, rawdata, selected_clinic)
  mod_doses_server("doses", benchmark_data, rawdata, selected_clinic)
  mod_about_server("about")
}

# --- Run ---
shinyApp(ui, server)
```

### R/utils_plots.R

```r
# utils_plots.R — Shared plotting helpers

# DeGIR color palette (colorblind-friendly, blue-orange scheme)
degir_colors <- list(
  primary   = "#2C3E50",  # dark blue-grey
  secondary = "#18BC9C",  # teal
  accent    = "#D35400",  # dark orange for warnings
  own       = "#2980B9",  # blue — own clinic
  ref       = "#95A5A6",  # medium grey — reference clinics
  success   = "#2471A3",  # blue — success
  partial   = "#E67E22",  # orange — partial
  failure   = "#C0392B",  # dark red — failure (distinct from orange for deuteranopes)
  grades    = c(           # Complication severity A-F (sequential blue-to-red via orange)
    "A" = "#2980B9",       # blue — no therapy needed
    "B" = "#F4D03F",       # gold — symptomatic treatment
    "C" = "#E67E22",       # orange — hospitalization <48h
    "D" = "#D35400",       # dark orange — hospitalization >48h
    "E" = "#8E44AD",       # purple — permanent damage
    "F" = "#2C3E50"        # near-black — mortality
  )
)

# Consistent plotly layout
plotly_layout <- function(p, title = NULL, xlab = NULL, ylab = NULL) {
  p %>%
    plotly::layout(
      title = list(text = title, font = list(size = 16)),
      xaxis = list(title = xlab),
      yaxis = list(title = ylab),
      font = list(family = "Segoe UI, Helvetica, Arial, sans-serif"),
      paper_bgcolor = "transparent",
      plot_bgcolor = "transparent",
      margin = list(t = 50, b = 50, l = 60, r = 20)
    ) %>%
    plotly::config(
      displaylogo = FALSE,
      modeBarButtonsToRemove = c("lasso2d", "select2d", "autoScale2d")
    )
}

# Format percentage for display (NaN/NA safe)
fmt_pct <- function(x, digits = 1) {
  ifelse(is.na(x) | is.nan(x), "\u2013",
         paste0(formatC(x * 100, format = "f", digits = digits), "%"))
}

# Empty plot placeholder when no data
empty_plot <- function(message = "Keine Daten für die aktuelle Filterauswahl.") {
  plotly::plot_ly() %>%
    plotly::layout(
      annotations = list(
        text = message,
        xref = "paper", yref = "paper",
        x = 0.5, y = 0.5,
        showarrow = FALSE,
        font = list(size = 16, color = "#7f8c8d")
      ),
      xaxis = list(visible = FALSE),
      yaxis = list(visible = FALSE)
    )
}
```

### R/utils_filters.R

```r
# utils_filters.R — Shared filter UI and server helpers

#' Create the global sidebar filter UI
#' @param data The full dataset (for populating choices)
filter_sidebar_ui <- function(data) {
  clinics <- sort(unique(data$customer_number))
  interventions <- sort(unique(data$Intervention[!is.na(data$Intervention)]))
  date_range <- range(data$b1_int_behandlungsdatum, na.rm = TRUE)

  list(
    selectInput(
      "clinic", "Klinik",
      choices = c("Alle Kliniken" = "all", setNames(clinics, clinics)),
      selected = "all"
    ),
    dateRangeInput(
      "daterange", "Zeitraum",
      start = date_range[1], end = date_range[2],
      min = date_range[1], max = date_range[2],
      language = "de", separator = " bis "
    ),
    selectInput(
      "intervention", "Intervention",
      choices = interventions,
      selected = NULL,
      multiple = TRUE
    ),
    checkboxGroupInput(
      "modules", "Module",
      choices = c("A" = "a_modul_a", "B" = "a_modul_b", "C" = "a_modul_c",
                  "D" = "a_modul_d", "E" = "a_modul_e", "F" = "a_modul_f"),
      inline = TRUE
    ),
    hr(),
    actionButton("reset", "Filter zurücksetzen", class = "btn-outline-secondary btn-sm w-100")
  )
}

#' Create filtered data reactives
#' @param data The full dataset
#' @param input Shiny input object
#' @return A list with two reactives:
#'   - filtered: all filters applied (for overview, complications)
#'   - benchmark: date/intervention/module filters only, NO clinic filter
#'     (for benchmarking tabs that need both own + reference data)
make_filtered_data <- function(data, input) {

  # Base filters: date, intervention, module (shared by both)
  base_filtered <- shiny::reactive({
    df <- data

    if (!is.null(input$daterange)) {
      df <- df %>% dplyr::filter(
        b1_int_behandlungsdatum >= input$daterange[1],
        b1_int_behandlungsdatum <= input$daterange[2]
      )
    }

    if (!is.null(input$intervention) && length(input$intervention) > 0) {
      df <- df %>% dplyr::filter(Intervention %in% input$intervention)
    }

    if (!is.null(input$modules) && length(input$modules) > 0) {
      module_mask <- rowSums(df[, input$modules, drop = FALSE], na.rm = TRUE) > 0
      df <- df[module_mask, ]
    }

    df
  })

  # Full filter: base + clinic (for overview/complications)
  filtered <- shiny::reactive({
    df <- base_filtered()
    if (!is.null(input$clinic) && input$clinic != "all") {
      df <- df %>% dplyr::filter(customer_number == input$clinic)
    }
    df
  })

  # The sidebar clinic selection (used by benchmark tabs as default "own clinic")
  selected_clinic <- shiny::reactive({
    if (!is.null(input$clinic) && input$clinic != "all") {
      input$clinic
    } else {
      NULL
    }
  })

  list(
    filtered = filtered,
    benchmark = base_filtered,
    selected_clinic = selected_clinic
  )
}
```

### R/mod_overview.R

```r
# mod_overview.R — Overview tab (Überblick)

mod_overview_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(3, bslib::value_box(
        title = "Eingriffe", value = shiny::textOutput(ns("n_procedures")),
        showcase = bsicons::bs_icon("activity"), theme = "primary"
      )),
      shiny::column(3, bslib::value_box(
        title = "Kliniken", value = shiny::textOutput(ns("n_clinics")),
        showcase = bsicons::bs_icon("hospital"), theme = "info"
      )),
      shiny::column(3, bslib::value_box(
        title = "Komplikationsrate", value = shiny::textOutput(ns("complication_rate")),
        showcase = bsicons::bs_icon("exclamation-triangle"), theme = "warning"
      )),
      shiny::column(3, bslib::value_box(
        title = "Erfolgsrate", value = shiny::textOutput(ns("success_rate")),
        showcase = bsicons::bs_icon("check-circle"), theme = "success"
      ))
    ),
    shiny::fluidRow(
      shiny::column(
        8,
        bslib::card(
          bslib::card_header("Eingriffe pro Monat"),
          bslib::card_body(
            shinycssloaders::withSpinner(
              plotly::plotlyOutput(ns("trend_plot"), height = "350px")
            )
          )
        )
      ),
      shiny::column(
        4,
        bslib::card(
          bslib::card_header("Modulverteilung"),
          bslib::card_body(
            shinycssloaders::withSpinner(
              plotly::plotlyOutput(ns("module_plot"), height = "350px")
            )
          )
        )
      )
    ),
    shiny::fluidRow(
      shiny::column(
        12,
        bslib::card(
          bslib::card_header("Top 15 Interventionen"),
          bslib::card_body(
            shinycssloaders::withSpinner(
              plotly::plotlyOutput(ns("top_interventions_plot"), height = "400px")
            )
          )
        )
      )
    )
  )
}

mod_overview_server <- function(id, filtered_data) {
  shiny::moduleServer(id, function(input, output, session) {

    # Value boxes
    output$n_procedures <- shiny::renderText({
      formatC(nrow(filtered_data()), format = "d", big.mark = ".")
    })

    output$n_clinics <- shiny::renderText({
      length(unique(filtered_data()$customer_number))
    })

    output$complication_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      rate <- mean(df$Komplikationen, na.rm = TRUE)
      fmt_pct(rate)
    })

    output$success_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      n_success <- sum(df$Erfolg_computed == "Erfolg", na.rm = TRUE)
      n_total <- sum(!is.na(df$Erfolg_computed))
      if (n_total == 0) return("–")
      fmt_pct(n_success / n_total)
    })

    # Trend plot — procedures per month
    output$trend_plot <- plotly::renderPlotly({
      df <- filtered_data()
      if (nrow(df) == 0) return(empty_plot())

      monthly <- df %>%
        dplyr::mutate(monat = format(b1_int_behandlungsdatum, "%Y-%m")) %>%
        dplyr::count(monat) %>%
        dplyr::arrange(monat)

      plotly::plot_ly(monthly, x = ~monat, y = ~n, type = "scatter",
                      mode = "lines+markers",
                      line = list(color = degir_colors$primary, width = 2),
                      marker = list(color = degir_colors$primary, size = 6)) %>%
        plotly_layout(xlab = "Monat", ylab = "Anzahl Eingriffe")
    })

    # Module distribution
    output$module_plot <- plotly::renderPlotly({
      df <- filtered_data()
      if (nrow(df) == 0) return(empty_plot())

      module_cols <- c("a_modul_a", "a_modul_b", "a_modul_c",
                       "a_modul_d", "a_modul_e", "a_modul_f")
      module_cols <- intersect(module_cols, colnames(df))

      counts <- sapply(module_cols, function(col) sum(df[[col]] == 1, na.rm = TRUE))
      labels <- toupper(gsub("a_modul_", "", names(counts)))

      plotly::plot_ly(labels = labels, values = counts, type = "pie",
                      hole = 0.4,
                      marker = list(colors = c("#2C3E50", "#2980B9", "#18BC9C",
                                               "#F39C12", "#E74C3C", "#8E44AD")),
                      textinfo = "label+percent",
                      hoverinfo = "label+value+percent") %>%
        plotly_layout()
    })

    # Top interventions
    output$top_interventions_plot <- plotly::renderPlotly({
      df <- filtered_data()
      if (nrow(df) == 0) return(empty_plot())

      top <- df %>%
        dplyr::count(Intervention, sort = TRUE) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, n))

      plotly::plot_ly(top, y = ~Intervention, x = ~n, type = "bar",
                      orientation = "h",
                      marker = list(color = degir_colors$primary)) %>%
        plotly_layout(xlab = "Anzahl", ylab = "")
    })
  })
}
```

### R/mod_interventions.R

```r
# mod_interventions.R — Interventions tab (Eingriffe)

mod_interventions_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        6,
        shiny::selectInput(
          ns("selected_clinic"), "Eigene Klinik auswählen",
          choices = NULL  # populated server-side
        )
      ),
      shiny::column(
        6,
        shiny::downloadButton(ns("download_csv"), "Tabelle als CSV", class = "btn-outline-primary mt-4")
      )
    ),
    bslib::card(
      bslib::card_header("Interventionshäufigkeit: Eigene Klinik vs. Referenz"),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("comparison_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header("Detailtabelle"),
      bslib::card_body(
        DT::DTOutput(ns("detail_table"))
      )
    )
  )
}

mod_interventions_server <- function(id, filtered_data, full_data, global_clinic = NULL) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Populate clinic selector; pre-select from global sidebar if set
    shiny::observe({
      clinics <- sort(unique(full_data$customer_number))
      preselect <- if (!is.null(global_clinic) && !is.null(global_clinic())) {
        global_clinic()
      } else {
        clinics[1]
      }
      shiny::updateSelectInput(session, "selected_clinic",
                               choices = clinics, selected = preselect)
    })

    # Comparison data: own clinic vs reference (using proportions, not absolutes)
    comparison_data <- shiny::reactive({
      df <- filtered_data()
      if (nrow(df) == 0 || is.null(input$selected_clinic)) return(NULL)

      own_df <- df %>% dplyr::filter(customer_number == input$selected_clinic)
      ref_df <- df %>% dplyr::filter(customer_number != input$selected_clinic)

      n_own_total <- nrow(own_df)
      n_ref_total <- nrow(ref_df)

      own <- own_df %>%
        dplyr::count(Intervention) %>%
        dplyr::mutate(`Eigene Klinik (%)` = if (n_own_total > 0) round(n / n_own_total * 100, 1) else 0) %>%
        dplyr::rename(n_eigen = n)

      ref <- ref_df %>%
        dplyr::count(Intervention) %>%
        dplyr::mutate(`Referenz (%)` = if (n_ref_total > 0) round(n / n_ref_total * 100, 1) else 0) %>%
        dplyr::rename(n_ref = n)

      dplyr::full_join(own, ref, by = "Intervention") %>%
        tidyr::replace_na(list(n_eigen = 0, `Eigene Klinik (%)` = 0,
                               n_ref = 0, `Referenz (%)` = 0)) %>%
        dplyr::arrange(dplyr::desc(`Eigene Klinik (%)`))
    })

    # Grouped bar chart (proportions)
    output$comparison_plot <- plotly::renderPlotly({
      cd <- comparison_data()
      if (is.null(cd) || nrow(cd) == 0) return(empty_plot())

      top <- cd %>% dplyr::slice_head(n = 20) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, `Eigene Klinik (%)`))

      plotly::plot_ly(top, y = ~Intervention, x = ~`Eigene Klinik (%)`, type = "bar",
                      name = "Eigene Klinik", orientation = "h",
                      marker = list(color = degir_colors$own)) %>%
        plotly::add_trace(x = ~`Referenz (%)`, name = "Referenz",
                          marker = list(color = degir_colors$ref)) %>%
        plotly_layout(xlab = "Anteil der Eingriffe (%)", ylab = "") %>%
        plotly::layout(barmode = "group",
                       legend = list(orientation = "h", y = -0.15))
    })

    # Detail table
    output$detail_table <- DT::renderDT({
      cd <- comparison_data()
      if (is.null(cd)) return(DT::datatable(data.frame()))
      tbl <- cd %>% dplyr::select(Intervention, n_eigen, `Eigene Klinik (%)`,
                                   n_ref, `Referenz (%)`)
      DT::datatable(tbl, options = list(pageLength = 20, language = list(
        search = "Suchen:", lengthMenu = "Zeige _MENU_ Einträge"
      )), rownames = FALSE)
    })

    # Download
    output$download_csv <- shiny::downloadHandler(
      filename = function() paste0("interventionen_", Sys.Date(), ".csv"),
      content = function(file) {
        readr::write_csv(comparison_data(), file)
      }
    )
  })
}
```

### R/mod_complications.R

```r
# mod_complications.R — Complications tab (Komplikationen)

mod_complications_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    # Key metric cards
    shiny::fluidRow(
      shiny::column(3, bslib::value_box(
        title = "Komplikationsrate", value = shiny::textOutput(ns("comp_rate")),
        showcase = bsicons::bs_icon("exclamation-triangle"), theme = "warning"
      )),
      shiny::column(3, bslib::value_box(
        title = "Major-Komplikationen", value = shiny::textOutput(ns("major_rate")),
        showcase = bsicons::bs_icon("exclamation-octagon"), theme = "danger"
      )),
      shiny::column(3, bslib::value_box(
        title = "Dauerschäden", value = shiny::textOutput(ns("damage_rate")),
        showcase = bsicons::bs_icon("bandaid"), theme = "danger"
      )),
      shiny::column(3, bslib::value_box(
        title = "Eingriffsletalität", value = shiny::textOutput(ns("mortality_rate")),
        showcase = bsicons::bs_icon("heart-pulse"), theme = "dark"
      ))
    ),
    # Heatmap
    bslib::card(
      bslib::card_header("Komplikationsschwere nach Intervention"),
      bslib::card_body(
        shiny::p(
          class = "text-muted small",
          "Farbintensität = Anteil der Eingriffe mit dieser Komplikationsschwere. ",
          "A = kein Therapiebedarf, B = symptomatisch, C = Hospitalisation <48h, ",
          "D = Hospitalisation >48h, E = Dauerschäden, F = Eingriffsletalität."
        ),
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("heatmap"), height = "550px")
        )
      )
    ),
    # Detail table
    bslib::card(
      bslib::card_header("Komplikationsdetails nach Intervention"),
      bslib::card_body(
        DT::DTOutput(ns("comp_table"))
      )
    )
  )
}

mod_complications_server <- function(id, filtered_data) {
  shiny::moduleServer(id, function(input, output, session) {

    # Severity grade mapping
    grade_cols <- c(
      "A" = "Kein Therapiebedarf, keine Konsequenzen",
      "B" = "Symptomatische Behandlung",
      "C" = "Hospitalisation <48h",
      "D" = "Hospitalisation >48h",
      "E" = "Dauerschäden",
      "F" = "Eingriffsletalität"
    )

    # Value boxes
    output$comp_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      fmt_pct(mean(df$Komplikationen, na.rm = TRUE))
    })

    output$major_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      fmt_pct(mean(df$`Major Komplikationen`, na.rm = TRUE))
    })

    output$damage_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      fmt_pct(mean(df$`Dauerschäden`, na.rm = TRUE))
    })

    output$mortality_rate <- shiny::renderText({
      df <- filtered_data()
      if (nrow(df) == 0) return("–")
      fmt_pct(mean(df$`Eingriffsletalität`, na.rm = TRUE))
    })

    # Heatmap data
    heatmap_data <- shiny::reactive({
      df <- filtered_data()
      if (nrow(df) == 0) return(NULL)

      # Only include interventions with enough cases
      int_counts <- df %>% dplyr::count(Intervention) %>% dplyr::filter(n >= 10)
      df <- df %>% dplyr::filter(Intervention %in% int_counts$Intervention)

      if (nrow(df) == 0) return(NULL)

      # Calculate rates per intervention per grade
      avail_grades <- intersect(grade_cols, colnames(df))
      grade_labels <- names(grade_cols)[grade_cols %in% avail_grades]

      rates <- df %>%
        dplyr::group_by(Intervention) %>%
        dplyr::summarise(
          n = dplyr::n(),
          dplyr::across(
            dplyr::all_of(avail_grades),
            ~ mean(.x, na.rm = TRUE)
          ),
          .groups = "drop"
        ) %>%
        dplyr::arrange(dplyr::desc(n))

      list(rates = rates, grade_labels = grade_labels, grade_cols = avail_grades)
    })

    # Heatmap plot
    output$heatmap <- plotly::renderPlotly({
      hd <- heatmap_data()
      if (is.null(hd)) return(empty_plot())

      rates <- hd$rates
      grade_labels <- hd$grade_labels
      avail_grades <- hd$grade_cols

      # Matrix for heatmap (interventions × grades)
      mat <- as.matrix(rates[, avail_grades])
      colnames(mat) <- grade_labels

      # Hover text with actual percentages
      hover_text <- matrix("", nrow = nrow(mat), ncol = ncol(mat))
      for (i in seq_len(nrow(mat))) {
        for (j in seq_len(ncol(mat))) {
          hover_text[i, j] <- paste0(
            rates$Intervention[i], "<br>",
            "Grad ", colnames(mat)[j], ": ", fmt_pct(mat[i, j]), "<br>",
            "n = ", rates$n[i]
          )
        }
      }

      # Dynamic color scaling based on actual data range
      zmax_val <- max(mat, na.rm = TRUE)
      if (is.na(zmax_val) || zmax_val == 0) zmax_val <- 0.01

      plotly::plot_ly(
        z = mat,
        x = colnames(mat),
        y = rates$Intervention,
        type = "heatmap",
        zmin = 0,
        zmax = zmax_val,
        colorscale = list(
          list(0, "#F7F7F7"),
          list(0.25, "#FEE0D2"),
          list(0.5, "#FC9272"),
          list(0.75, "#DE2D26"),
          list(1, "#67000D")
        ),
        hoverinfo = "text",
        text = hover_text,
        colorbar = list(title = "Rate", tickformat = ".1%")
      ) %>%
        plotly_layout(xlab = "Komplikationsgrad", ylab = "")
    })

    # Detail table
    output$comp_table <- DT::renderDT({
      hd <- heatmap_data()
      if (is.null(hd)) return(DT::datatable(data.frame()))

      tbl <- hd$rates
      avail_grades <- hd$grade_cols
      grade_labels <- hd$grade_labels

      # Format as percentages
      for (col in avail_grades) {
        tbl[[col]] <- fmt_pct(tbl[[col]])
      }
      names(tbl)[names(tbl) %in% avail_grades] <- paste0("Grad ", grade_labels)

      DT::datatable(tbl, options = list(
        pageLength = 20, scrollX = TRUE,
        language = list(search = "Suchen:")
      ), rownames = FALSE)
    })
  })
}
```

### R/mod_success.R

```r
# mod_success.R — Success rates tab (Erfolgsraten)

mod_success_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        6,
        shiny::selectInput(
          ns("bench_clinic"), "Eigene Klinik auswählen",
          choices = NULL
        )
      ),
      shiny::column(
        6,
        shiny::downloadButton(ns("download_csv"), "Tabelle als CSV", class = "btn-outline-primary mt-4")
      )
    ),
    bslib::card(
      bslib::card_header("Erfolgsraten nach Intervention (Eigene Klinik vs. Referenz)"),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("benchmark_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header("Erfolg / Teilerfolg / Misserfolg — gestapelt"),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("stacked_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header("Detailtabelle"),
      bslib::card_body(
        DT::DTOutput(ns("success_table"))
      )
    )
  )
}

mod_success_server <- function(id, filtered_data, full_data, global_clinic = NULL) {
  shiny::moduleServer(id, function(input, output, session) {

    shiny::observe({
      clinics <- sort(unique(full_data$customer_number))
      preselect <- if (!is.null(global_clinic) && !is.null(global_clinic())) {
        global_clinic()
      } else {
        clinics[1]
      }
      shiny::updateSelectInput(session, "bench_clinic",
                               choices = clinics, selected = preselect)
    })

    # Success rates by intervention, split own/ref
    success_data <- shiny::reactive({
      df <- filtered_data()
      if (nrow(df) == 0 || is.null(input$bench_clinic)) return(NULL)

      df_valid <- df %>% dplyr::filter(!is.na(Erfolg_computed))
      if (nrow(df_valid) == 0) return(NULL)

      calc_rates <- function(data, label) {
        data %>%
          dplyr::group_by(Intervention) %>%
          dplyr::summarise(
            n = dplyr::n(),
            Erfolg = mean(Erfolg_computed == "Erfolg", na.rm = TRUE),
            Teilerfolg = mean(Erfolg_computed == "Teilerfolg", na.rm = TRUE),
            Misserfolg = mean(Erfolg_computed == "Misserfolg", na.rm = TRUE),
            .groups = "drop"
          ) %>%
          dplyr::mutate(Quelle = label)
      }

      own <- df_valid %>%
        dplyr::filter(customer_number == input$bench_clinic) %>%
        calc_rates("Eigene Klinik")

      ref <- df_valid %>%
        dplyr::filter(customer_number != input$bench_clinic) %>%
        calc_rates("Referenz")

      # Only interventions with min 5 own cases
      valid_ints <- own %>% dplyr::filter(n >= 5) %>% dplyr::pull(Intervention)

      list(
        own = own %>% dplyr::filter(Intervention %in% valid_ints),
        ref = ref %>% dplyr::filter(Intervention %in% valid_ints),
        combined = dplyr::bind_rows(
          own %>% dplyr::filter(Intervention %in% valid_ints),
          ref %>% dplyr::filter(Intervention %in% valid_ints)
        )
      )
    })

    # Benchmark: own success rate vs reference
    output$benchmark_plot <- plotly::renderPlotly({
      sd <- success_data()
      if (is.null(sd)) return(empty_plot())

      own <- sd$own %>% dplyr::select(Intervention, Eigene = Erfolg)
      ref <- sd$ref %>% dplyr::select(Intervention, Referenz = Erfolg)

      cmp <- dplyr::full_join(own, ref, by = "Intervention") %>%
        tidyr::replace_na(list(Eigene = 0, Referenz = 0)) %>%
        dplyr::arrange(dplyr::desc(Eigene)) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Eigene))

      plotly::plot_ly(cmp, y = ~Intervention) %>%
        plotly::add_trace(x = ~Eigene, name = "Eigene Klinik", type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$own),
                          hovertemplate = "%{y}: %{x:.1%}<extra>Eigene Klinik</extra>") %>%
        plotly::add_trace(x = ~Referenz, name = "Referenz", type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$ref),
                          hovertemplate = "%{y}: %{x:.1%}<extra>Referenz</extra>") %>%
        plotly_layout(xlab = "Erfolgsrate", ylab = "") %>%
        plotly::layout(
          barmode = "group",
          xaxis = list(tickformat = ".0%"),
          legend = list(orientation = "h", y = -0.15)
        )
    })

    # Stacked bar: Erfolg / Teilerfolg / Misserfolg
    output$stacked_plot <- plotly::renderPlotly({
      sd <- success_data()
      if (is.null(sd)) return(empty_plot())

      all_data <- sd$combined %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Erfolg))

      # Use only "Eigene Klinik" for stacked, top 15
      own <- all_data %>% dplyr::filter(Quelle == "Eigene Klinik") %>%
        dplyr::arrange(dplyr::desc(Erfolg)) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Erfolg))
      if (nrow(own) == 0) return(empty_plot())

      plotly::plot_ly(own, y = ~Intervention) %>%
        plotly::add_trace(x = ~Erfolg, name = "Erfolg", type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$success),
                          hovertemplate = "%{x:.1%}<extra>Erfolg</extra>") %>%
        plotly::add_trace(x = ~Teilerfolg, name = "Teilerfolg", type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$partial),
                          hovertemplate = "%{x:.1%}<extra>Teilerfolg</extra>") %>%
        plotly::add_trace(x = ~Misserfolg, name = "Misserfolg", type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$failure),
                          hovertemplate = "%{x:.1%}<extra>Misserfolg</extra>") %>%
        plotly_layout(xlab = "Anteil", ylab = "") %>%
        plotly::layout(
          barmode = "stack",
          xaxis = list(tickformat = ".0%"),
          legend = list(orientation = "h", y = -0.15)
        )
    })

    # Detail table
    output$success_table <- DT::renderDT({
      sd <- success_data()
      if (is.null(sd)) return(DT::datatable(data.frame()))

      tbl <- sd$combined %>%
        dplyr::mutate(
          Erfolg = fmt_pct(Erfolg),
          Teilerfolg = fmt_pct(Teilerfolg),
          Misserfolg = fmt_pct(Misserfolg)
        ) %>%
        dplyr::select(Intervention, Quelle, n, Erfolg, Teilerfolg, Misserfolg)

      DT::datatable(tbl, options = list(
        pageLength = 20,
        language = list(search = "Suchen:")
      ), rownames = FALSE, filter = "top")
    })

    # Download
    output$download_csv <- shiny::downloadHandler(
      filename = function() paste0("erfolgsraten_", Sys.Date(), ".csv"),
      content = function(file) {
        readr::write_csv(success_data()$combined, file)
      }
    )
  })
}
```

### R/mod_doses.R

```r
# mod_doses.R — Radiation doses tab (Strahlendosen)

mod_doses_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        4,
        shiny::selectInput(
          ns("dose_clinic"), "Eigene Klinik auswählen",
          choices = NULL
        )
      ),
      shiny::column(
        4,
        shiny::selectInput(
          ns("dose_metric"), "Dosismetrik",
          choices = c(
            "CTDI (mGy)" = "CTDI",
            "DFP (cGy·cm²)" = "DFP",
            "DLP (mGy·cm)" = "DLP",
            "DLZ (min)" = "DLZ"
          ),
          selected = "DFP"
        )
      ),
      shiny::column(
        4,
        shiny::numericInput(ns("min_cases"), "Min. Fälle pro Intervention", value = 10, min = 1)
      )
    ),
    bslib::card(
      bslib::card_header("Dosisverteilung nach Intervention"),
      bslib::card_body(
        shiny::p(
          class = "text-muted small",
          "Box-Plots zeigen die Verteilung aller Kliniken. ",
          "Blaue Punkte = Median der eigenen Klinik."
        ),
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("dose_boxplot"), height = "550px")
        )
      )
    ),
    bslib::card(
      bslib::card_header("Zusammenfassung: Median (Q1–Q3)"),
      bslib::card_body(
        DT::DTOutput(ns("dose_table"))
      )
    )
  )
}

mod_doses_server <- function(id, filtered_data, full_data, global_clinic = NULL) {
  shiny::moduleServer(id, function(input, output, session) {

    shiny::observe({
      clinics <- sort(unique(full_data$customer_number))
      preselect <- if (!is.null(global_clinic) && !is.null(global_clinic())) {
        global_clinic()
      } else {
        clinics[1]
      }
      shiny::updateSelectInput(session, "dose_clinic",
                               choices = clinics, selected = preselect)
    })

    # Filter to interventions with enough non-NA dose data
    dose_data <- shiny::reactive({
      df <- filtered_data()
      metric <- input$dose_metric
      min_n <- input$min_cases
      if (nrow(df) == 0 || is.null(metric)) return(NULL)

      df_valid <- df %>%
        dplyr::filter(!is.na(.data[[metric]]))

      # Keep interventions with enough cases
      int_counts <- df_valid %>% dplyr::count(Intervention) %>% dplyr::filter(n >= min_n)
      df_valid %>% dplyr::filter(Intervention %in% int_counts$Intervention)
    })

    # Box plot with own clinic overlay
    output$dose_boxplot <- plotly::renderPlotly({
      dd <- dose_data()
      if (is.null(dd) || nrow(dd) == 0) return(empty_plot())

      metric <- input$dose_metric
      clinic <- input$dose_clinic

      # Order by median dose
      int_order <- dd %>%
        dplyr::group_by(Intervention) %>%
        dplyr::summarise(med = stats::median(.data[[metric]], na.rm = TRUE), .groups = "drop") %>%
        dplyr::arrange(med)

      # Cap to top 15 by volume to avoid overcrowding
      top_ints <- int_order %>% dplyr::slice_tail(n = 15) %>% dplyr::pull(Intervention)
      dd <- dd %>% dplyr::filter(Intervention %in% top_ints)
      dd$Intervention <- factor(dd$Intervention, levels = intersect(int_order$Intervention, top_ints))

      # Reference box plots
      p <- plotly::plot_ly(dd, y = ~Intervention, x = ~.data[[metric]],
                           type = "box", orientation = "h",
                           name = "Alle Kliniken",
                           marker = list(color = degir_colors$ref),
                           line = list(color = degir_colors$primary),
                           fillcolor = "rgba(189,195,199,0.3)")

      # Own clinic medians as overlay points
      own_data <- dd %>%
        dplyr::filter(customer_number == clinic) %>%
        dplyr::group_by(Intervention) %>%
        dplyr::summarise(
          median_val = stats::median(.data[[metric]], na.rm = TRUE),
          n = dplyr::n(),
          .groups = "drop"
        )

      if (nrow(own_data) > 0) {
        p <- p %>%
          plotly::add_trace(
            data = own_data,
            y = ~Intervention, x = ~median_val,
            type = "scatter", mode = "markers",
            name = "Eigene Klinik (Median)",
            marker = list(color = degir_colors$own, size = 12, symbol = "diamond"),
            hovertemplate = paste0(
              "%{y}<br>Median: %{x:.1f}<br>n = ",
              own_data$n,
              "<extra>Eigene Klinik</extra>"
            )
          )
      }

      metric_labels <- c(
        CTDI = "CTDI (mGy)", DFP = "DFP (cGy·cm²)",
        DLP = "DLP (mGy·cm)", DLZ = "DLZ (min)"
      )

      p %>%
        plotly_layout(xlab = metric_labels[metric], ylab = "") %>%
        plotly::layout(
          legend = list(orientation = "h", y = -0.1),
          showlegend = TRUE
        )
    })

    # Summary table: Median (Q1-Q3) per intervention, own vs ref
    output$dose_table <- DT::renderDT({
      dd <- dose_data()
      if (is.null(dd) || nrow(dd) == 0) return(DT::datatable(data.frame()))

      metric <- input$dose_metric
      clinic <- input$dose_clinic

      summary_fn <- function(data, label) {
        data %>%
          dplyr::group_by(Intervention) %>%
          dplyr::summarise(
            n = dplyr::n(),
            Median = round(stats::median(.data[[metric]], na.rm = TRUE), 1),
            Q1 = round(stats::quantile(.data[[metric]], 0.25, na.rm = TRUE), 1),
            Q3 = round(stats::quantile(.data[[metric]], 0.75, na.rm = TRUE), 1),
            .groups = "drop"
          ) %>%
          dplyr::mutate(
            `Median (Q1–Q3)` = paste0(Median, " (", Q1, "–", Q3, ")"),
            Quelle = label
          ) %>%
          dplyr::select(Intervention, Quelle, n, `Median (Q1–Q3)`)
      }

      own <- dd %>% dplyr::filter(customer_number == clinic) %>% summary_fn("Eigene Klinik")
      ref <- dd %>% dplyr::filter(customer_number != clinic) %>% summary_fn("Referenz")

      tbl <- dplyr::bind_rows(own, ref) %>% dplyr::arrange(Intervention, Quelle)

      DT::datatable(tbl, options = list(
        pageLength = 20,
        language = list(search = "Suchen:")
      ), rownames = FALSE, filter = "top")
    })
  })
}
```

### R/mod_about.R

```r
# mod_about.R — About tab (Über)

mod_about_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::card(
      bslib::card_header(shiny::icon("info-circle"), " Über dieses Dashboard"),
      bslib::card_body(
        shiny::div(
          class = "alert alert-warning",
          shiny::strong("Hinweis:"),
          " Dieses Dashboard verwendet ausschließlich ",
          shiny::strong("synthetische Daten"),
          ", die durch Bootstrap-Resampling mit Perturbation aus anonymisierten Registerdaten ",
          "erzeugt wurden. Es enthält keine echten Patientendaten (DSGVO-konform)."
        ),
        shiny::h4("Was zeigt dieses Dashboard?"),
        shiny::p(
          "Das DeGIR Quality Registry Explorer Dashboard ermöglicht die interaktive ",
          "Auswertung von Qualitätsdaten der interventionellen Radiologie. ",
          "Es dient als Ergänzung zu den statischen PDF-Jahresberichten und bietet:"
        ),
        shiny::tags$ul(
          shiny::tags$li("Überblick über Eingriffszahlen, Komplikations- und Erfolgsraten"),
          shiny::tags$li("Vergleich der eigenen Klinik mit Referenzkliniken"),
          shiny::tags$li("Interaktive Komplikations-Heatmap nach Schweregrad"),
          shiny::tags$li("Benchmark-Analysen für Erfolgsraten"),
          shiny::tags$li("Strahlendosis-Verteilungen im Klinikvergleich")
        ),
        shiny::h4("Daten-Pipeline"),
        shiny::p(
          "Die Rohdaten durchlaufen eine mehrstufige Pipeline:"
        ),
        shiny::tags$ol(
          shiny::tags$li(shiny::strong("Import:"), " CSV aus samedi\u00AE-Export"),
          shiny::tags$li(shiny::strong("Bereinigung:"), " Kodierung, Modulkorrekturen, Ausschlüsse"),
          shiny::tags$li(shiny::strong("Berechnung:"), " Komplikationsgrade, Erfolgsraten, abgeleitete Variablen"),
          shiny::tags$li(shiny::strong("Visualisierung:"), " Dieses Dashboard / PDF-Berichte")
        ),
        shiny::h4("Technologie"),
        shiny::tags$ul(
          shiny::tags$li(shiny::code("R"), " + ", shiny::code("Shiny"), " + ", shiny::code("bslib"),
                         " (Bootstrap 5)"),
          shiny::tags$li(shiny::code("plotly"), " für interaktive Grafiken"),
          shiny::tags$li("Bootstrap-Resampling + Perturbation für synthetische Datenerzeugung"),
          shiny::tags$li(shiny::code("DT"), " für durchsuchbare Tabellen")
        ),
        shiny::h4("Autor"),
        shiny::p(
          "Thejus Mahajan — Praktikant bei ",
          shiny::a("HealthTwiSt GmbH", href = "https://www.healthtwist.de", target = "_blank"),
          " (Dezember 2025 – April 2026)"
        ),
        shiny::h4("Quellcode"),
        shiny::p(
          shiny::a(
            shiny::icon("github"), " github.com/thejusmahajan/degir-dashboard",
            href = "https://github.com/thejusmahajan/degir-dashboard",
            target = "_blank"
          )
        )
      )
    )
  )
}

mod_about_server <- function(id) {
  shiny::moduleServer(id, function(input, output, session) {
    # Static content — no server logic needed
  })
}
```

### www/custom.css

```css
/* custom.css — Minor overrides for DeGIR Dashboard */

/* Value box text alignment */
.bslib-value-box .value-box-value {
  font-size: 1.8rem;
  font-weight: 700;
}

/* Card spacing */
.card {
  margin-bottom: 1rem;
}

/* Sidebar filter spacing */
.sidebar .form-group {
  margin-bottom: 0.75rem;
}

/* DT table styling */
.dataTables_wrapper {
  font-size: 0.9rem;
}

/* Footer */
footer {
  border-top: 1px solid #ecf0f1;
}

/* Plotly charts — remove excess padding */
.plotly .main-svg {
  overflow: visible;
}

/* Alert banner in About tab */
.alert-warning {
  border-left: 4px solid #f39c12;
}

/* Responsive adjustments */
@media (max-width: 768px) {
  .bslib-value-box .value-box-value {
    font-size: 1.4rem;
  }
}
```

### DESCRIPTION

```
Type: ShinyApp
Title: DeGIR Quality Registry Explorer
Version: 0.1.0
Description: Interactive dashboard for exploring interventional radiology
    quality registry data (DeGIR). Uses synthetic data only (GDPR compliant).
Authors@R: person("Thejus", "Mahajan", role = c("aut", "cre"))
Depends:
    shiny,
    bslib,
    bsicons,
    plotly,
    DT,
    dplyr,
    tidyr,
    stringr,
    forcats,
    lubridate,
    scales,
    readr,
    shinycssloaders,
    htmltools
```

### .gitignore

```
# R / RStudio
.Rproj.user
.Rhistory
.RData
.Ruserdata
*.Rproj

# Data (keep synthetic_rawdata.rds in repo, but not real data)
data/rawdata*.RDS
data/rawdata*.rds
!data/synthetic_rawdata.rds

# OS
.DS_Store
Thumbs.db

# Deploy
rsconnect/
```

---

## Synthetic Data Schema (for reference)

The synthetic data (`data/synthetic_rawdata.rds`) has 10,000 rows and these 30 columns:

| Column | Type | Example values |
|--------|------|----------------|
| customer_number | character | "Klinik_01" .. "Klinik_15", "Klinik_Ref_A" .. "Klinik_Ref_E" |
| Behandlungsjahr | integer | 2023, 2024 |
| Behandlungsmonat | integer | 1..12 |
| b1_int_behandlungsdatum | Date | 2023-01-15 |
| Intervention | character | 32 unique procedure codes |
| b1_int_region | character | body regions |
| ambulant | logical/integer | 0/1 |
| Geschlecht | character | "männlich", "weiblich" |
| a_modul_a .. a_modul_f | integer | 0/1 binary flags |
| Komplikationen | integer | 0/1 |
| Major Komplikationen | integer | 0/1 |
| Dauerschäden | integer | 0/1 |
| Eingriffsletalität | integer | 0/1 |
| Kein Therapiebedarf, keine Konsequenzen | integer | 0/1 |
| Symptomatische Behandlung | integer | 0/1 |
| Hospitalisation <48h | integer | 0/1 |
| Hospitalisation >48h | integer | 0/1 |
| Erfolg_computed | factor | "Erfolg", "Teilerfolg", "Misserfolg" |
| b4_te_technischer-erfolg | character | various |
| CTDI | numeric | dose values (mGy) |
| DFP | numeric | dose-area product (cGy·cm²) |
| DLP | numeric | dose-length product (mGy·cm) |
| DLZ | numeric | fluoroscopy time (min) |
| filter_summary | character | "in"/"out" |

**Note:** 19 clinics total: 15 named (Klinik_01–Klinik_15) + 4-5 reference buckets (Klinik_Ref_A–Klinik_Ref_E). Reference buckets contain grouped smaller clinics → each bucket has disproportionately many rows.

---

End of prompt. Please produce your detailed review report.
