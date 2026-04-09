# mod_about.R — About tab (Über)

mod_about_ui <- function(id, lang = "de") {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::card(
      bslib::card_header(bsicons::bs_icon("info-circle"), " ", t_("about_title", lang)),
      bslib::card_body(
        shiny::div(
          class = "alert alert-warning",
          shiny::strong(t_("about_notice_label", lang)),
          t_("about_notice_text", lang)
        ),
        shiny::h4(t_("about_what_title", lang)),
        shiny::p(
          t_("about_what_text", lang)
        ),
        shiny::tags$ul(
          shiny::tags$li(t_("about_bullet_1", lang)),
          shiny::tags$li(t_("about_bullet_2", lang)),
          shiny::tags$li(t_("about_bullet_3", lang)),
          shiny::tags$li(t_("about_bullet_4", lang)),
          shiny::tags$li(t_("about_bullet_5", lang))
        ),
        shiny::h4(t_("about_pipeline_title", lang)),
        shiny::p(
          t_("about_pipeline_text", lang)
        ),
        shiny::tags$ol(
          shiny::tags$li(shiny::strong(t_("about_pipe_import", lang)), t_("about_pipe_import_t", lang)),
          shiny::tags$li(shiny::strong(t_("about_pipe_clean", lang)), t_("about_pipe_clean_t", lang)),
          shiny::tags$li(shiny::strong(t_("about_pipe_calc", lang)), t_("about_pipe_calc_t", lang)),
          shiny::tags$li(shiny::strong(t_("about_pipe_viz", lang)), t_("about_pipe_viz_t", lang))
        ),
        shiny::h4(t_("about_tech_title", lang)),
        shiny::tags$ul(
          shiny::tags$li(shiny::code("R"), " + ", shiny::code("Shiny"), " + ", shiny::code("bslib"),
                         " (Bootstrap 5)"),
          shiny::tags$li(shiny::code("plotly"), " für interaktive Grafiken"),
          shiny::tags$li("Bootstrap-Resampling + Perturbation für synthetische Datenerzeugung"),
          shiny::tags$li(shiny::code("DT"), " für durchsuchbare Tabellen")
        ),
        shiny::h4(t_("about_author_title", lang)),
        shiny::p(
          t_("about_author_text", lang),
          shiny::a("HealthTwiSt GmbH", href = "https://www.healthtwist.de", target = "_blank"),
          t_("about_author_period", lang)
        ),
        shiny::h4(t_("about_source_title", lang)),
        shiny::p(
          shiny::a(
            bsicons::bs_icon("github"), " github.com/thejusmahajan/degir-dashboard",
            href = "https://github.com/thejusmahajan/degir-dashboard",
            target = "_blank"
          )
        )
      )
    )
  )
}

mod_about_server <- function(id, lang) {
  shiny::moduleServer(id, function(input, output, session) {
    # Static content — no server logic needed
  })
}
