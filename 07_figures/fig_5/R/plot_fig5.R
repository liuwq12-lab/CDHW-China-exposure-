# =====================================================================
# R/plot_fig5.R
# ---------------------------------------------------------------------
# Figure 5: spatial maps of population-exposure change (OLS slope) for
# compound drought-heatwave (CDHW) frequency, duration and severity.
#
# Layout: 3 rows (Frequency / Duration / Severity) x 2 columns
#         (Historical / SSP1-2.6) = 6 map panels.
# Each panel contains a main map, an inset map, a scale bar and a
# north arrow. Every row shares one stepped diverging colour scale and
# has its own dedicated legend.
#
# INPUT
#   data/simulated_data_<metric>.xlsx
#       sheet "slope": city, slope_historical, slope_ssp126
#   data/simulated_base_map.geojson
#       synthetic example geometries; layers: city, main_boundary,
#       region_border, inset_line
# OUTPUT
#   output/fig5_ABC.png  (single combined figure, 600 dpi)
#
# Run:  source(here::here("R", "plot_fig5.R"))
# =====================================================================

# Reproducibility: set the seed before any step that could involve
# random number generation. The plotting itself is deterministic.
set.seed(20260501)

suppressPackageStartupMessages({
  library(here)
  library(dplyr)
  library(rlang)
  library(openxlsx)
  library(ggplot2)
  library(patchwork)
  library(sf)
  library(ggspatial)
  library(cowplot)
  library(grid)
})

# ---------------------------------------------------------------------
# 0. Global configuration (all paths are relative to the project root)
# ---------------------------------------------------------------------
MAP_CRS       <- "+proj=laea +lat_0=40 +lon_0=104 +datum=WGS84 +units=m +no_defs"
metric_names  <- c("frequency", "duration", "severity")
scenarios     <- c("historical", "ssp126")
col_labels    <- c("Historical", "SSP1-2.6")
row_labels    <- c("Frequency", "Duration", "Severity")

dir.create(here("output"), recursive = TRUE, showWarnings = FALSE)

# ---------------------------------------------------------------------
# 1. Read the example input data
# ---------------------------------------------------------------------
metric_dfs <- lapply(metric_names, function(m) {
  df <- read.xlsx(here("data", paste0("simulated_data_", m, ".xlsx")),
                  sheet = "slope")
  df$metric <- m
  df
}) %>% bind_rows()

base_map <- st_read(here("data", "simulated_base_map.geojson"), quiet = TRUE) %>%
  st_transform(MAP_CRS)

city_units     <- base_map %>% filter(layer == "city")
main_boundary  <- base_map %>% filter(layer == "main_boundary")
region_borders <- base_map %>% filter(layer == "region_border")
inset_lines    <- base_map %>% filter(layer == "inset_line")

city_all <- city_units %>% left_join(metric_dfs, by = "city")

# ---------------------------------------------------------------------
# 2. Per-metric colour-scale parameters
# ---------------------------------------------------------------------
metric_params <- list(
  frequency = list(
    limits = c(-50000, 50000),
    breaks = c(-50000, -20000, -5000, 0, 5000, 20000, 50000),
    labels = c("<-50", "-20", "-5", "0", "5", "20", ">50"),
    title  = expression(bold("Population exposure change (" * 10^3 * " People-Events/Year)"))
  ),
  duration = list(
    limits = c(-1500000, 1500000),
    breaks = c(-1500000, -500000, -100000, 0, 100000, 500000, 1500000),
    labels = c("<-1.5", "-0.5", "-0.1", "0", "0.1", "0.5", ">1.5"),
    title  = expression(bold("Population exposure change (" * 10^6 * " People-Days/Year)"))
  ),
  severity = list(
    limits = c(-8000000, 8000000),
    breaks = c(-8000000, -2000000, -500000, 0, 500000, 2000000, 8000000),
    labels = c("<-8", "-2", "-0.5", "0", "0.5", "2", ">8"),
    title  = expression(bold("Population exposure change (" * 10^6 * " People-Severity/Year)"))
  )
)

# Cool blue (negative) + cool pink (positive) diverging palette
custom_red_blue <- c(
  "#1A4055", "#3A6075", "#5A8095", "#7AA0B5", "#9AC0D5",
  "#F0B8C8", "#E088A8", "#D06888", "#B04868", "#902848"
)

# Reusable stepped fill scale. The break positions are rescaled to 0-1
# so that colours align exactly with the labelled breakpoints.
stepped_fill <- function(params) {
  scale_fill_stepsn(
    colors = custom_red_blue,
    limits = params$limits,
    breaks = params$breaks,
    labels = params$labels,
    values = scales::rescale(params$breaks, from = params$limits),
    oob    = scales::squish,
    na.value = "white",
    name   = params$title
  )
}

# ---------------------------------------------------------------------
# 3. Six sub-plots: main map + inset map
# ---------------------------------------------------------------------
plots_list <- list()
for (m in metric_names) {
  params    <- metric_params[[m]]
  plot_data <- city_all %>% filter(metric == m)

  for (scn in scenarios) {
    fill_col <- paste0("slope_", scn)

    p_big <- ggplot() +
      geom_sf(data = plot_data, aes(fill = !!sym(fill_col)),
              linewidth = 0.05, color = "black") +
      geom_sf(data = main_boundary, fill = NA, linewidth = 0.4, color = "black") +
      geom_sf(data = region_borders, color = "black", linewidth = 0.8, fill = NA) +
      coord_sf(ylim = c(-2387082, 1654989), crs = MAP_CRS) +
      stepped_fill(params) +
      annotation_scale(location = "bl", width_hint = 0.3, text_cex = 2) +
      annotation_north_arrow(
        location = "tl", which_north = "F",
        style = north_arrow_fancy_orienteering(text_size = 16),
        height = unit(2.5, "cm"), width = unit(2.5, "cm"),
        pad_x = unit(0.3, "cm"), pad_y = unit(0.3, "cm")
      ) +
      theme_minimal() +
      theme(
        legend.position = "none",
        legend.title = element_text(size = 36, face = "bold"),
        legend.text  = element_text(size = 34),
        plot.title   = element_text(hjust = 0.5, face = "bold", size = 36),
        panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
        axis.text    = element_text(size = 25, color = "black"),
        panel.grid.major = element_line(color = "grey60", linewidth = 0.3),
        panel.grid.minor = element_line(color = "grey60", linewidth = 0.2)
      )

    p_inset <- ggplot() +
      geom_sf(data = plot_data, aes(fill = !!sym(fill_col)),
              linewidth = 0.05, color = "black") +
      geom_sf(data = main_boundary, fill = NA, linewidth = 0.4, color = "black") +
      geom_sf(data = inset_lines, color = "black", linewidth = 0.4) +
      stepped_fill(params) +
      coord_sf(ylim = c(-4028017, -1877844),
               xlim = c(117131.4, 2115095), crs = MAP_CRS) +
      theme_void() +
      theme(
        legend.position = "none",
        plot.margin = unit(c(0, 0, 0, 0), "mm"),
        panel.background = element_rect(fill = "white", color = "grey10", linewidth = 0.8)
      ) +
      annotate("rect", xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf,
               fill = NA, color = "black", linewidth = 0.8)

    plots_list[[paste0(m, "_", scn)]] <-
      p_big + inset_element(p_inset,
                            left = 0.82, bottom = 0, right = 0.99, top = 0.23)
  }
}

# ---------------------------------------------------------------------
# 4. One legend per metric
# ---------------------------------------------------------------------
get_feature_legend <- function(target_metric) {
  params <- metric_params[[target_metric]]

  legend_plot <- ggplot(city_all %>% filter(metric == target_metric)) +
    geom_sf(aes(fill = slope_historical)) +
    stepped_fill(params) +
    guides(
      fill = guide_colorsteps(
        title.position = "top",
        title.hjust    = 0.5,
        # 13 cm keeps the same legend / row-width ratio as the 4-column
        # original after the layout was reduced to 2 columns.
        barwidth  = unit(13, "cm"),
        barheight = unit(1.0, "cm"),
        label.position = "bottom",
        label.hjust    = 0.5
        # The limits are already included in `breaks`, so all end ticks
        # are drawn; `show.limits` is not needed with character labels.
      )
    ) +
    theme(
      legend.position   = "bottom",
      legend.title      = element_text(size = 32, face = "bold", margin = margin(b = 15)),
      legend.text       = element_text(size = 28),
      legend.background = element_blank(),
      legend.margin     = margin(t = 5, r = 20, b = 20, l = 20, unit = "mm")
    )

  get_legend(legend_plot)
}

legends <- lapply(metric_names, get_feature_legend)

# ---------------------------------------------------------------------
# 5. Assemble: 3 rows x 2 columns
# ---------------------------------------------------------------------
plots_ordered <- list()
for (m in metric_names) {
  for (scn in scenarios) {
    plots_ordered[[length(plots_ordered) + 1]] <- plots_list[[paste0(m, "_", scn)]]
  }
}

make_row <- function(i, label, legend) {
  row_label <- ggdraw() + draw_label(label, fontface = "bold", size = 45, angle = 90)
  row_plots <- plot_grid(plotlist = plots_ordered[(2*i - 1):(2*i)], ncol = 2)
  row_main  <- plot_grid(row_label, row_plots, ncol = 2, rel_widths = c(0.04, 1))
  plot_grid(row_main, legend, ncol = 1, rel_heights = c(1, 0.15))
}

rows <- lapply(seq_along(metric_names), function(i) {
  make_row(i, row_labels[i], legends[[i]])
})
main_grid <- plot_grid(plotlist = rows, ncol = 1, rel_heights = c(1, 1, 1))

col_title_plots <- lapply(col_labels, function(lbl) {
  ggdraw() + draw_label(lbl, fontface = "bold", size = 45)
})
col_titles <- plot_grid(
  NULL,
  plot_grid(plotlist = col_title_plots, nrow = 1, rel_widths = rep(1, 2)),
  ncol = 2, rel_widths = c(0.04, 1)
)

final_plot <- plot_grid(col_titles, main_grid, ncol = 1, rel_heights = c(0.03, 1))

# ---------------------------------------------------------------------
# 6. Save
# ---------------------------------------------------------------------
# Width was halved from 43 to 22 in because the figure now has 2 columns
# instead of 4; the per-panel size and all font sizes are unchanged.
ggsave(here("output", "fig5_ABC.png"),
       plot = final_plot,
       width = 22,
       height = 33,
       dpi = 600,
       bg = "white",
       limitsize = FALSE,
       device = "png",
       units = "in")

cat("Figure written: output/fig5_ABC.png\n")
