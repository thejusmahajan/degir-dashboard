# mod_overview.R — Overview tab (Überblick)

mod_overview_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::fluidRow(
      shiny::column(3, bslib::value_box(
        title = t_("vb_procedures", lang), value = shiny::textOutput(ns("n_procedures")),
        showcase = bsicons::bs_icon("activity"), theme = "primary"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_clinics", lang), value = shiny::textOutput(ns("n_clinics")),
        showcase = bsicons::bs_icon("hospital"), theme = "info"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_complication_rate", lang), value = shiny::textOutput(ns("complication_rate")),
        showcase = bsicons::bs_icon("exclamation-triangle"), theme = "warning"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_success_rate", lang), value = shiny::textOutput(ns("success_rate")),
        showcase = bsicons::bs_icon("check-circle"), theme = "success"
      ))
    ),
    shiny::fluidRow(
      shiny::column(
        8,
        bslib::card(
          bslib::card_header(t_("card_trend", lang)),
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
          bslib::card_header(t_("card_module_dist", lang)),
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
          bslib::card_header(t_("card_top15", lang)),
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

mod_overview_server <- function(id, filtered_data, lang) {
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
      if (nrow(df) == 0) return(empty_plot(lang()))

      monthly <- df %>%
        dplyr::mutate(monat = format(b1_int_behandlungsdatum, "%Y-%m")) %>%
        dplyr::count(monat) %>%
        dplyr::arrange(monat)

      plotly::plot_ly(monthly, x = ~monat, y = ~n, type = "scatter",
                      mode = "lines+markers",
                      line = list(color = degir_colors$primary, width = 2),
                      marker = list(color = degir_colors$primary, size = 6)) %>%
        plotly_layout(xlab = t_("axis_month", lang()), ylab = t_("axis_count_procedures", lang()))
    })

    # Module distribution
    output$module_plot <- plotly::renderPlotly({
      df <- filtered_data()
      if (nrow(df) == 0) return(empty_plot(lang()))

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
      if (nrow(df) == 0) return(empty_plot(lang()))

      top <- df %>%
        dplyr::count(Intervention, sort = TRUE) %>%
        dplyr::slice_head(n = 15) %>%
        dplyr::mutate(Intervention = forcats::fct_reorder(Intervention, n))

      plotly::plot_ly(top, y = ~Intervention, x = ~n, type = "bar",
                      orientation = "h",
                      marker = list(color = degir_colors$primary)) %>%
        plotly_layout(xlab = t_("axis_count", lang()), ylab = "")
    })
  })
}
