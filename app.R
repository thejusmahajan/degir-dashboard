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
source("R/utils_i18n.R")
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

# --- Server ---
server <- function(input, output, session) {

  `%||%` <- function(a, b) if (!is.null(a)) a else b
  lang <- reactive({ input$lang %||% "de" })

  output$main_ui <- renderUI({
    shiny::req(lang())
    page_navbar(
      title = t_("app_title", lang()),
      nav_item(
        selectInput("lang", NULL,
          choices = c("Deutsch" = "de", "English" = "en"),
          selected = isolate(input$lang) %||% "de",
          width = "130px"
        )
      ),
      sidebar = sidebar(
        title = t_("sidebar_title", lang()),
        width = 280,
        filter_sidebar_ui(rawdata, lang())
      ),
      nav_panel(
        title = t_("tab_overview", lang()),
        icon = bsicons::bs_icon("speedometer2"),
        mod_overview_ui("overview", lang())
      ),
      nav_panel(
        title = t_("tab_interventions", lang()),
        icon = bsicons::bs_icon("list-task"),
        mod_interventions_ui("interventions", lang())
      ),
      nav_panel(
        title = t_("tab_complications", lang()),
        icon = bsicons::bs_icon("exclamation-triangle"),
        mod_complications_ui("complications", lang())
      ),
      nav_panel(
        title = t_("tab_success", lang()),
        icon = bsicons::bs_icon("graph-up"),
        mod_success_ui("success", lang())
      ),
      nav_panel(
        title = t_("tab_doses", lang()),
        icon = bsicons::bs_icon("radioactive"),
        mod_doses_ui("doses", lang())
      ),
      nav_panel(
        title = t_("tab_about", lang()),
        icon = bsicons::bs_icon("info-circle"),
        mod_about_ui("about", lang())
      ),
      footer = div(
        class = "text-center text-muted small py-2",
        "DeGIR Quality Registry Explorer | ", t_("footer_synthetic", lang()), " | ",
        tags$a("GitHub", href = "https://github.com/thejusmahajan/degir-dashboard", target = "_blank")
      )
    )
  })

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

  # Clinic list (computed once, shared across benchmark modules)
  all_clinics <- sort(unique(rawdata$customer_number))

  # Module servers
  mod_overview_server("overview", filtered_data, lang)
  mod_interventions_server("interventions", benchmark_data, all_clinics, selected_clinic, lang)
  mod_complications_server("complications", filtered_data, lang)
  mod_success_server("success", benchmark_data, all_clinics, selected_clinic, lang)
  mod_doses_server("doses", benchmark_data, all_clinics, selected_clinic, lang)
  mod_about_server("about", lang)
}

# --- Run ---
shinyApp(ui, server)
