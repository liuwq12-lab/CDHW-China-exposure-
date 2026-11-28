# =====================================================================
# R/plot_fig6.R
# ---------------------------------------------------------------------
# Figure 6: Waterfall decomposition of the change in population
# exposure to compound drought-heatwave (CDHW) events under
# SSP1-2.6, relative to the 1995-2014 baseline.
#
# One row, three panels:
#   Frequency - million person-events
#   Duration  - million person-days
#   Severity  - million person-severity
#
# Each panel: a baseline bar (1995-2014), followed by three future
# periods (P1 2041-2060, P2 2061-2080, P3 2081-2100). For each period
# the total change in exposure is decomposed into additive
# contributions of population, climate, urbanization and their
# interactions (stacked waterfall segments); the last bar of each
# period shows the end-of-period total exposure. The grey dashed
# horizontal line marks the shared 1995-2014 baseline level.
#
# INPUT   data/simulated_data_<metric>.xlsx, sheet "ssp126"
#         columns: scenario, window, E0, E1, pop, clim, urb,
#                  clim_pop, pop_urb, clim_urb, clim_pop_urb
#         (values in raw person units; the script rescales to millions)
#         Replace the values with the real data (same layout) to
#         reproduce the published figure without any modification.
# OUTPUT  output/fig6_SSP126.png  (600 dpi)
#
# NOTE: this script involves no random sampling, so no set.seed() is
#       needed. All paths are relative via here::here() (project root
#       = the folder containing the ".here" sentinel file).
#
# Run:  source(here::here("R", "plot_fig6.R"))
# =====================================================================

suppressPackageStartupMessages({
  library(here)
  library(dplyr)
  library(openxlsx)
  library(ggplot2)
  library(patchwork)
})

# ---------------------------------------------------------------------
# 0. Global configuration
# ---------------------------------------------------------------------
metrics   <- c("frequency", "duration", "severity")
MET_TITLE <- c(frequency = "Frequency",
               duration  = "Duration",
               severity  = "Severity")
MET_UNIT  <- c(frequency = "(million person\u00b7events)",
               duration  = "(million person\u00b7days)",
               severity  = "(million person\u00b7severity)")

SCENARIO <- "ssp126"
SCN_LAB  <- "SSP1-2.6"
WINDOWS  <- c("P1", "P2", "P3")
SCALE    <- 1e6                       # raw person units -> millions

# additive decomposition factors (column names in the workbooks)
FACT <- c("pop", "clim", "urb", "clim_pop", "pop_urb", "clim_urb", "clim_pop_urb")
FACT_LAB <- c(pop           = "Population",
              clim          = "Climate",
              urb           = "Urbanization",
              clim_pop      = "Climate\u00d7Population",
              pop_urb       = "Population\u00d7Urbanization",
              clim_urb      = "Climate\u00d7Urbanization",
              clim_pop_urb  = "Climate\u00d7Population\u00d7Urbanization")
FACT_COL <- c("Population"                            = "#FFCA5A",
              "Climate"                               = "#81B21F",
              "Urbanization"                          = "#AC99D2",
              "Climate\u00d7Population"               = "#FF6347",
              "Population\u00d7Urbanization"          = "#379FB4",
              "Climate\u00d7Urbanization"             = "#DB498E",
              "Climate\u00d7Population\u00d7Urbanization" = "#91191E",
              "Total"                                 = "grey40")
LEV <- c(unname(FACT_LAB), "Total")

base_size <- 8

dir.create(here("output"), recursive = TRUE, showWarnings = FALSE)

# ---------------------------------------------------------------------
# 1. Read input data
# ---------------------------------------------------------------------
read_metric <- function(metric) {
  path <- here("data", paste0("simulated_data_", metric, ".xlsx"))
  if (!file.exists(path)) stop("Workbook not found: ", path)
  d <- read.xlsx(path, sheet = SCENARIO)
  d <- d[d$scenario == SCENARIO & d$window %in% WINDOWS, ]
  d$window <- factor(d$window, levels = WINDOWS)
  d[order(d$window), ]
}
DAT <- setNames(lapply(metrics, read_metric), metrics)

# ---------------------------------------------------------------------
# 2. Build waterfall rectangles for one metric
#    Bar positions: 1 = baseline, 2-8 = P1 factors, 9 = P1 end,
#    10-16 = P2 factors, 17 = P2 end, 18-24 = P3 factors, 25 = P3 end.
# ---------------------------------------------------------------------
build_panel <- function(d, scale = SCALE) {
  e0 <- d$E0[d$window == "P1"][1] / scale
  out <- data.frame(x = 1, ymin = 0, ymax = e0, grp = "Total",
                    stringsAsFactors = FALSE)
  x <- 2
  for (w in WINDOWS) {
    s <- d[d$window == w, ]
    cum <- e0
    for (k in FACT) {
      v <- s[[k]][1] / scale
      out <- rbind(out, data.frame(x = x, ymin = cum, ymax = cum + v,
                                   grp = FACT_LAB[[k]], stringsAsFactors = FALSE))
      cum <- cum + v
      x <- x + 1
    }
    e1 <- s$E1[1] / scale
    out <- rbind(out, data.frame(x = x, ymin = 0, ymax = e1, grp = "Total",
                                 stringsAsFactors = FALSE))
    x <- x + 1
  }
  out$grp <- factor(out$grp, levels = LEV)
  out
}

# ---------------------------------------------------------------------
# 3. One panel (one metric); the rightmost panel keeps the scenario
#    strip, mirroring the multi-panel layout of the full figure.
# ---------------------------------------------------------------------
panel_plot <- function(d, metric, show_strip = FALSE) {
  dd <- build_panel(d)
  dd$scen <- SCN_LAB
  e0 <- d$E0[d$window == "P1"][1] / SCALE
  p <- ggplot(dd) +
    geom_rect(aes(xmin = x - 0.45, xmax = x + 0.45,
                  ymin = pmin(ymin, ymax), ymax = pmax(ymin, ymax), fill = grp),
              colour = NA) +
    geom_hline(yintercept = e0, colour = "grey60", linetype = "dashed",
               linewidth = 0.35) +
    scale_x_continuous(breaks = c(1, 9, 17, 25),
                       labels = c("1995-2014", "2041-2060", "2061-2080", "2081-2100"),
                       limits = c(0.3, 25.7), expand = c(0, 0)) +
    scale_y_continuous(expand = expansion(mult = c(0.02, 0.06))) +
    scale_fill_manual(values = FACT_COL, breaks = LEV, drop = FALSE) +
    facet_wrap(~ scen, ncol = 1, strip.position = "right") +
    labs(title = MET_TITLE[[metric]], subtitle = MET_UNIT[[metric]],
         x = NULL, y = NULL, fill = NULL) +
    theme_bw(base_size = base_size) +
    theme(
      panel.grid         = element_blank(),
      panel.border       = element_rect(colour = "black", linewidth = 0.5),
      axis.text.x        = element_text(size = base_size - 2, colour = "black",
                                        angle = 45, hjust = 1),
      axis.text.y        = element_text(size = base_size - 2, colour = "black"),
      axis.ticks         = element_line(colour = "black", linewidth = 0.4),
      strip.background   = element_blank(),
      strip.text.y.right = if (show_strip)
        element_text(angle = 270, face = "bold", size = base_size + 1,
                     margin = margin(l = 6, r = 2)) else element_blank(),
      plot.title         = element_text(size = base_size + 1, hjust = 0.5),
      plot.subtitle      = element_text(size = base_size, hjust = 0.5,
                                        margin = margin(b = 6))
    )
  p
}

p1 <- panel_plot(DAT$frequency, "frequency", show_strip = FALSE) +
  ylab("Impact on population exposure")
p2 <- panel_plot(DAT$duration,  "duration",  show_strip = FALSE)
p3 <- panel_plot(DAT$severity,  "severity",  show_strip = TRUE)

# ---------------------------------------------------------------------
# 4. Combine the three panels and save
# ---------------------------------------------------------------------
fig <- (p1 | p2 | p3) +
  plot_layout(guides = "collect") &
  theme(legend.position = "bottom",
        legend.text     = element_text(size = base_size - 1),
        legend.key.size = unit(0.3, "cm"),
        legend.margin   = margin(t = 1),
        plot.margin     = margin(2, 3, 2, 3),
        axis.title.y    = element_text(face = "bold", size = base_size + 1,
                                       margin = margin(r = 4))) &
  guides(fill = guide_legend(nrow = 2, byrow = FALSE))

ggsave(here("output", "fig6_SSP126.png"), fig,
       width = 7.5, height = 3.4, dpi = 600, bg = "white")

cat("Figure written: output/fig6_SSP126.png\n")
