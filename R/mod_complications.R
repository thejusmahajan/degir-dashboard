# mod_complications.R — Complications tab (Komplikationen)

mod_complications_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    # Key metric cards
    shiny::fluidRow(
      shiny::column(3, bslib::value_box(
        title = t_("vb_complication_rate", lang), value = shiny::textOutput(ns("comp_rate")),
        showcase = bsicons::bs_icon("exclamation-triangle"), theme = "warning"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_major_comp", lang), value = shiny::textOutput(ns("major_rate")),
        showcase = bsicons::bs_icon("exclamation-octagon"), theme = "danger"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_perm_damage", lang), value = shiny::textOutput(ns("damage_rate")),
        showcase = bsicons::bs_icon("bandaid"), theme = "danger"
      )),
      shiny::column(3, bslib::value_box(
        title = t_("vb_mortality", lang), value = shiny::textOutput(ns("mortality_rate")),
        showcase = bsicons::bs_icon("heart-pulse"), theme = "dark"
      ))
    ),
    # Heatmap
    bslib::card(
      bslib::card_header(t_("card_comp_heatmap", lang)),
      bslib::card_body(
        shiny::p(
          class = "text-muted small",
          t_("comp_heatmap_note", lang)
        ),
        shinycssloaders::withSpinner(
          plotly::plotlyOutput(ns("heatmap"), height = "550px")
        )
      )
    ),
    # Detail table
    bslib::card(
      bslib::card_header(t_("card_comp_detail", lang)),
      bslib::card_body(
        DT::DTOutput(ns("comp_table"))
      )
    )
  )
}

mod_complications_server <- function(id, filtered_data, lang) {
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
      if (is.null(hd)) return(empty_plot(lang()))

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
            t_("hover_grade", lang()), " ", colnames(mat)[j], ": ", fmt_pct(mat[i, j]), "<br>",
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
        plotly_layout(xlab = t_("axis_comp_grade", lang()), ylab = "")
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
      names(tbl)[names(tbl) %in% avail_grades] <- paste0(t_("hover_grade", lang()), " ", grade_labels)

      dt_lang <- if (lang() == "de") list(url = "//cdn.datatables.net/plug-ins/1.13.6/i18n/de-DE.json") else list()

      DT::datatable(tbl, options = list(
        pageLength = 20, scrollX = TRUE,
        language = dt_lang
      ), rownames = FALSE)
    })
  })
}
