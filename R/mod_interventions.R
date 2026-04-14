# mod_interventions.R — Interventions tab (Eingriffe)

mod_interventions_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(
        6,
        shiny::selectInput(
          ns("selected_clinic"), t_("select_own_clinic", lang),
          choices = NULL  # populated server-side
        )
      ),
      shiny::column(
        6,
        shiny::downloadButton(ns("download_csv"), t_("btn_download_csv", lang), class = "btn-outline-primary mt-4")
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_int_freq", lang)),
      bslib::card_body(
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("comparison_plot"), height = "500px")
        )
      )
    ),
    bslib::card(
      bslib::card_header(t_("card_detail_table", lang)),
      bslib::card_body(
        DT::DTOutput(ns("detail_table"))
      )
    )
  )
}

mod_interventions_server <- function(id, filtered_data, clinic_choices, global_clinic = NULL, lang) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Populate clinic choices when UI is rendered (depends on lang)
    shiny::observe({
      shiny::req(lang())
      shiny::updateSelectInput(session, "selected_clinic",
                               choices = clinic_choices, selected = clinic_choices[1])
    })

    # Sync from global sidebar only when a specific clinic is selected (ignoreNULL = TRUE skips NULL)
    if (!is.null(global_clinic)) {
      shiny::observeEvent(global_clinic(), {
        shiny::updateSelectInput(session, "selected_clinic", selected = global_clinic())
      }, ignoreNULL = TRUE)
    }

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
      if (is.null(cd) || nrow(cd) == 0) return(empty_plot(lang()))

      top <- cd %>% dplyr::slice_head(n = 20) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, `Eigene Klinik (%)`))

      plotly::plot_ly(top, y = ~Intervention, x = ~`Eigene Klinik (%)`, type = "bar",
                      name = t_("legend_own_clinic", lang()), orientation = "h",
                      marker = list(color = degir_colors$own),
                      hovertemplate = paste0("%{y}: %{x:.1f}%<extra>", t_("legend_own_clinic", lang()), "</extra>")) %>%
        plotly::add_trace(x = ~`Referenz (%)`, name = t_("legend_reference", lang()),
                          marker = list(color = degir_colors$ref),
                          hovertemplate = paste0("%{y}: %{x:.1f}%<extra>", t_("legend_reference", lang()), "</extra>")) %>%
        plotly_layout(xlab = t_("axis_share_pct", lang()), ylab = "") %>%
        plotly::layout(barmode = "group",
                       legend = list(orientation = "h", y = -0.15))
    })

    # Detail table
    output$detail_table <- DT::renderDT({
      cd <- comparison_data()
      if (is.null(cd)) return(DT::datatable(data.frame()))
      tbl <- cd %>% dplyr::select(Intervention, n_eigen, `Eigene Klinik (%)`,
                                   n_ref, `Referenz (%)`)
      
      # Translate column names for display
      names(tbl)[names(tbl) == "Eigene Klinik (%)"] <- t_("col_own_clinic_pct", lang())
      names(tbl)[names(tbl) == "Referenz (%)"] <- t_("col_reference_pct", lang())

      dt_lang <- if (lang() == "de") list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json") else list()

      DT::datatable(tbl, options = list(pageLength = 20, language = dt_lang), rownames = FALSE)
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
