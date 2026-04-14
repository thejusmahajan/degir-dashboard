# mod_success.R — Success rates tab (Erfolgsraten)

mod_success_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        6,
        shiny::selectInput(
          ns("bench_clinic"), t_("select_own_clinic", lang),
          choices = NULL
        )
      ),
      shiny::column(
        6,
        shiny::downloadButton(ns("download_csv"), t_("btn_download_csv", lang), class = "btn-outline-primary mt-4")
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_success_bench", lang)),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("benchmark_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_stacked", lang)),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("stacked_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_detail_table", lang)),
      bslib::card_body(
        DT::DTOutput(ns("success_table"))
      )
    )
  )
}

mod_success_server <- function(id, filtered_data, clinic_choices, global_clinic = NULL, lang) {
  shiny::moduleServer(id, function(input, output, session) {

    # Populate clinic choices when UI is rendered (depends on lang)
    shiny::observe({
      shiny::req(lang())
      shiny::updateSelectInput(session, "bench_clinic",
                               choices = clinic_choices, selected = clinic_choices[1])
    })

    # Sync from global sidebar only when a specific clinic is selected
    if (!is.null(global_clinic)) {
      shiny::observeEvent(global_clinic(), {
        shiny::updateSelectInput(session, "bench_clinic", selected = global_clinic())
      }, ignoreNULL = TRUE)
    }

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
          dplyr::mutate(Quelle = t_(label, lang()))
      }

      own <- df_valid %>%
        dplyr::filter(customer_number == input$bench_clinic) %>%
        calc_rates("legend_own_clinic")

      ref <- df_valid %>%
        dplyr::filter(customer_number != input$bench_clinic) %>%
        calc_rates("legend_reference")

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
      if (is.null(sd)) return(empty_plot(lang()))

      own <- sd$own %>% dplyr::select(Intervention, n, Eigene = Erfolg)
      ref <- sd$ref %>% dplyr::select(Intervention, Referenz = Erfolg)

      cmp <- dplyr::full_join(own, ref, by = "Intervention") %>%
        tidyr::replace_na(list(n = 0L, Eigene = 0, Referenz = 0)) %>%
        dplyr::arrange(dplyr::desc(n)) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Eigene))

      plotly::plot_ly(cmp, y = ~Intervention) %>%
        plotly::add_trace(x = ~Eigene, name = t_("legend_own_clinic", lang()), type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$own),
                          hovertemplate = paste0("%{y}: %{x:.1%}<extra>", t_("legend_own_clinic", lang()), "</extra>")) %>%
        plotly::add_trace(x = ~Referenz, name = t_("legend_reference", lang()), type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$ref),
                          hovertemplate = paste0("%{y}: %{x:.1%}<extra>", t_("legend_reference", lang()), "</extra>")) %>%
        plotly_layout(xlab = t_("axis_success_rate", lang()), ylab = "") %>%
        plotly::layout(
          barmode = "group",
          xaxis = list(tickformat = ".0%"),
          legend = list(orientation = "h", y = -0.15)
        )
    })

    # Stacked bar: Erfolg / Teilerfolg / Misserfolg
    output$stacked_plot <- plotly::renderPlotly({
      sd <- success_data()
      if (is.null(sd)) return(empty_plot(lang()))

      all_data <- sd$combined %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Erfolg))

      # Use only "Eigene Klinik" for stacked, top 15 by volume
      own <- all_data %>% dplyr::filter(Quelle == t_("legend_own_clinic", lang())) %>%
        dplyr::arrange(dplyr::desc(n)) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, Erfolg))
      if (nrow(own) == 0) return(empty_plot(lang()))

      plotly::plot_ly(own, y = ~Intervention) %>%
        plotly::add_trace(x = ~Erfolg, name = t_("legend_success", lang()), type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$success),
                          hovertemplate = paste0("%{x:.1%}<extra>", t_("legend_success", lang()), "</extra>")) %>%
        plotly::add_trace(x = ~Teilerfolg, name = t_("legend_partial", lang()), type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$partial),
                          hovertemplate = paste0("%{x:.1%}<extra>", t_("legend_partial", lang()), "</extra>")) %>%
        plotly::add_trace(x = ~Misserfolg, name = t_("legend_failure", lang()), type = "bar",
                          orientation = "h",
                          marker = list(color = degir_colors$failure),
                          hovertemplate = paste0("%{x:.1%}<extra>", t_("legend_failure", lang()), "</extra>")) %>%
        plotly_layout(xlab = t_("axis_share", lang()), ylab = "") %>%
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
      
      names(tbl)[names(tbl) == "Quelle"] <- t_("col_source", lang())
      names(tbl)[names(tbl) == "Erfolg"] <- t_("legend_success", lang())
      names(tbl)[names(tbl) == "Teilerfolg"] <- t_("legend_partial", lang())
      names(tbl)[names(tbl) == "Misserfolg"] <- t_("legend_failure", lang())

      dt_lang <- if (lang() == "de") list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json") else list()

      DT::datatable(tbl, options = list(
        pageLength = 20,
        language = dt_lang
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
