# utils_filters.R — Shared filter UI and server helpers

#' Create the global sidebar filter UI
#' @param data The full dataset (for populating choices)
filter_sidebar_ui <- function(data, lang = "de") {
  clinics <- sort(unique(data$customer_number))
  interventions <- sort(unique(data$Intervention[!is.na(data$Intervention)]))
  date_range <- range(data$b1_int_behandlungsdatum, na.rm = TRUE)

  list(
    selectInput(
      "clinic", t_("filter_clinic", lang),
      choices = c(setNames("all", t_("filter_all_clinics", lang)), setNames(clinics, clinics)),
      selected = "all"
    ),
    dateRangeInput(
      "daterange", t_("filter_daterange", lang),
      start = date_range[1], end = date_range[2],
      min = date_range[1], max = date_range[2],
      language = if (lang == "de") "de" else "en",
      separator = t_("filter_date_sep", lang)
    ),
    selectInput(
      "intervention", t_("filter_intervention", lang),
      choices = interventions,
      selected = NULL,
      multiple = TRUE
    ),
    checkboxGroupInput(
      "modules", t_("filter_modules", lang),
      choices = c("A" = "a_modul_a", "B" = "a_modul_b", "C" = "a_modul_c",
                  "D" = "a_modul_d", "E" = "a_modul_e", "F" = "a_modul_f"),
      inline = TRUE
    ),
    hr(),
    actionButton("reset", t_("filter_reset", lang), class = "btn-outline-secondary btn-sm w-100")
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
      dt_start <- input$daterange[1]
      dt_end   <- input$daterange[2]
      df <- df %>% dplyr::filter(
        is.na(dt_start) | b1_int_behandlungsdatum >= dt_start,
        is.na(dt_end)   | b1_int_behandlungsdatum <= dt_end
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
