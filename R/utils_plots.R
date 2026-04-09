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
empty_plot <- function(lang = "de") {
  plotly::plot_ly() %>%
    plotly::layout(
      annotations = list(
        text = t_("empty_plot_msg", lang),
        xref = "paper", yref = "paper",
        x = 0.5, y = 0.5,
        showarrow = FALSE,
        font = list(size = 16, color = "#7f8c8d")
      ),
      xaxis = list(visible = FALSE),
      yaxis = list(visible = FALSE)
    )
}
