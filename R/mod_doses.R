# mod_doses.R — Radiation doses tab (Strahlendosen)

mod_doses_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        4,
        shiny::selectInput(
          ns("dose_clinic"), t_("select_own_clinic", lang),
          choices = NULL
        )
      ),
      shiny::column(
        4,
        shiny::selectInput(
          ns("dose_metric"), t_("select_dose_metric", lang),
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
        shiny::numericInput(ns("min_cases"), t_("input_min_cases", lang), value = 10, min = 1)
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_dose_dist", lang)),
      bslib::card_body(
        shiny::p(
          class = "text-muted small",
          t_("dose_note", lang)
        ),
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("dose_boxplot"), height = "550px")
        )
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_dose_summary", lang)),
      bslib::card_body(
        DT::DTOutput(ns("dose_table"))
      )
    )
  )
}

mod_doses_server <- function(id, filtered_data, clinic_choices, global_clinic = NULL, lang) {
  shiny::moduleServer(id, function(input, output, session) {

    # Populate clinic choices when UI is rendered (depends on lang)
    shiny::observe({
      shiny::req(lang())
      shiny::updateSelectInput(session, "dose_clinic",
                               choices = clinic_choices, selected = clinic_choices[1])
    })

    # Sync from global sidebar only when a specific clinic is selected
    if (!is.null(global_clinic)) {
      shiny::observeEvent(global_clinic(), {
        shiny::updateSelectInput(session, "dose_clinic", selected = global_clinic())
      }, ignoreNULL = TRUE)
    }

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
      if (is.null(dd) || nrow(dd) == 0) return(empty_plot(lang()))

      metric <- input$dose_metric
      clinic <- input$dose_clinic

      # Order by case volume, then display ordered by median dose
      int_volume <- dd %>%
        dplyr::count(Intervention) %>%
        dplyr::arrange(dplyr::desc(n))

      # Cap to top 15 by volume to avoid overcrowding
      top_ints <- int_volume %>% dplyr::slice_head(n = 15) %>% dplyr::pull(Intervention)

      # Order axis by median dose for visual clarity
      int_order <- dd %>%
        dplyr::filter(Intervention %in% top_ints) %>%
        dplyr::group_by(Intervention) %>%
        dplyr::summarise(med = stats::median(.data[[metric]], na.rm = TRUE), .groups = "drop") %>%
        dplyr::arrange(med)
      dd <- dd %>% dplyr::filter(Intervention %in% top_ints)
      dd$Intervention <- factor(dd$Intervention, levels = intersect(int_order$Intervention, top_ints))

      # Reference box plots
      p <- plotly::plot_ly(dd, y = ~Intervention, x = ~.data[[metric]],
                           type = "box", orientation = "h",
                           name = t_("legend_all_clinics", lang()),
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
            name = t_("legend_own_median", lang()),
            marker = list(color = degir_colors$own, size = 12, symbol = "diamond"),
            hovertemplate = paste0(
              "%{y}<br>Median: %{x:.1f}<br>n = ",
              own_data$n,
              "<extra>", t_("legend_own_clinic", lang()), "</extra>"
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
            Quelle = t_(label, lang())
          ) %>%
          dplyr::select(Intervention, Quelle, n, `Median (Q1–Q3)`)
      }

      own <- dd %>% dplyr::filter(customer_number == clinic) %>% summary_fn("legend_own_clinic")
      ref <- dd %>% dplyr::filter(customer_number != clinic) %>% summary_fn("legend_reference")

      tbl <- dplyr::bind_rows(own, ref) %>% dplyr::arrange(Intervention, Quelle)
      
      names(tbl)[names(tbl) == "Quelle"] <- t_("col_source", lang())

      dt_lang <- if (lang() == "de") list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json") else list()

      DT::datatable(tbl, options = list(
        pageLength = 20,
        language = dt_lang
      ), rownames = FALSE, filter = "top")
    })
  })
}
