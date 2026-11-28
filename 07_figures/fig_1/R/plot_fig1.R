# =====================================================================
# R/plot_fig1.R
# ---------------------------------------------------------------------
# Figure 1 (A-F): Historical-future time series of compound
# drought-heatwave (CDHW) frequency, duration and severity over China.
# Merged from the original A-C and D-F scripts into ONE pipeline that
# outputs a single 6-panel figure.
#
#   A/B/C (left column): national area-weighted ensemble time series
#     - A Frequency (annual number of CDHW events)
#     - B Duration  (annual total number of CDHW days)
#     - C Severity  (event-accumulated daily severity, city-year mean;
#                    unitless index)
#     Black line : ERA5-Land-derived historical estimates, 1980-2022
#     Colour lines: ensemble means of 10 NEX-GDDP-CMIP6 GCMs under
#                   SSP1-2.6 / SSP2-4.5 / SSP5-8.5, 2023-2100
#     Shading    : inter-model 25th-75th percentile range (IQR), NOT a CI
#     Statistical order: per GCM -> annual national area-weighted mean ->
#     ensemble mean & inter-model IQR across the 10 GCMs. The ERA5-Land
#     record and the GCM projections are NEVER concatenated (no smoothing
#     or trend is fitted across the data-source boundary).
#
#   D/E/F (right column): areal-threshold exceedance series (SSP5-8.5)
#     For every year the city-level values (future: 10-GCM ensemble mean
#     per city, equivalent to the 10MME average files of the original
#     analysis) are sorted in descending order and the value exceeded
#     over 20% / 40% / 60% / 80% of the total (area-weighted) urban
#     territory is recorded; curves are smoothed with a 7-year centered
#     moving average computed SEPARATELY within each data-source segment
#     (Historical ERA5 / Future GCM), so no window crosses the 2022/2023
#     boundary.
#
# INPUT   data/simulated_data_<metric>.xlsx (sheets: city_areas,
#         ERA5_1980_2022, GCM_2023_2100); replace the values with the
#         real data (same layout) to reproduce the published figure.
# OUTPUT  output/fig1_ABCDEF.png  (single 6-panel figure, 600 dpi)
#
# Run:  source(here::here("R", "plot_fig1.R"))
# =====================================================================

suppressPackageStartupMessages({
  library(here)
  library(dplyr); library(tidyr)
  library(openxlsx)
  library(zoo)
  library(ggplot2); library(patchwork)
})

# ---------------------------------------------------------------------
# 0. Global configuration (all paths relative to the project root)
# ---------------------------------------------------------------------
models    <- c("ACCESS-CM2", "ACCESS-ESM1-5", "BCC-CSM2-MR", "CanESM5", "EC-Earth3",
               "EC-Earth3-Veg-LR", "MIROC6", "MPI-ESM1-2-HR", "MPI-ESM1-2-LR", "MRI-ESM2-0")
scenarios <- c("ssp126", "ssp245", "ssp585")
years     <- 2023:2100
year_cols <- paste0(years)
metrics   <- c("frequency", "duration", "severity")

vline_data_source <- 2022.5   # ERA5-Land (to 2022) vs GCM (from 2023)
vline_mid         <- 2060     # mid-century marker in the D-F panels
DEF_SCENARIO      <- "ssp585" # scenario shown in the D-F panels

dir.create(here("output"), recursive = TRUE, showWarnings = FALSE)

# ---------------------------------------------------------------------
# 1. A-C: per-metric area-weighted national ensemble series
#    (per GCM -> annual area-weighted mean -> ensemble mean + IQR)
# ---------------------------------------------------------------------
compute_metric <- function(metric) {
  wb_path <- here("data", paste0("simulated_data_", metric, ".xlsx"))
  if (!file.exists(wb_path)) stop("Workbook not found: ", wb_path)

  areas <- read.xlsx(wb_path, sheet = "city_areas")

  # ---- 1.1 per model-scenario: area-weighted national annual mean ----
  gcm <- read.xlsx(wb_path, sheet = "GCM_2023_2100") %>%
    left_join(areas, by = "city")
  n_unmatched <- sum(is.na(gcm$area_km2))
  if (n_unmatched > 0) warning(sprintf("[%s] %d city rows without area", metric, n_unmatched))

  gcm_long <- gcm %>%
    pivot_longer(all_of(year_cols), names_to = "year", values_to = "value") %>%
    mutate(year = as.integer(year))

  model_avg <- gcm_long %>%
    group_by(model, scenario, year) %>%
    summarise(value = sum(value * area_km2, na.rm = TRUE) / sum(area_km2, na.rm = TRUE),
              .groups = "drop") %>%
    arrange(scenario, model, year)

  # ---- 1.2 ensemble mean (across GCMs, per scenario) and inter-model IQR ----
  summary_future <- model_avg %>%
    group_by(year, scenario) %>%
    summarise(
      mean = mean(value, na.rm = TRUE),
      q25  = quantile(value, 0.25, na.rm = TRUE),   # 25th percentile across GCMs
      q75  = quantile(value, 0.75, na.rm = TRUE),   # 75th percentile across GCMs
      .groups = "drop"
    ) %>%
    mutate(scenario = factor(scenario, levels = scenarios))

  # ---- 1.3 ERA5-Land historical series (area-weighted, complete pairs only) ----
  era5_summary <- read.xlsx(wb_path, sheet = "ERA5_1980_2022") %>%
    left_join(areas, by = "city") %>%
    pivot_longer(-c(city, area_km2), names_to = "year", values_to = "value") %>%
    mutate(year = as.integer(year)) %>%
    filter(!is.na(value), !is.na(area_km2)) %>%
    group_by(year) %>%
    summarise(mean = sum(value * area_km2) / sum(area_km2), .groups = "drop") %>%
    mutate(scenario = "ERA5")

  list(future_summary = summary_future, era5_summary = era5_summary)
}

res <- list()
for (m in metrics) res[[m]] <- compute_metric(m)

# ---------------------------------------------------------------------
# 2. D-F: areal-threshold exceedance series (per metric)
#    city-level values sorted desc -> value exceeded over X% of total area
#    (future: 10-GCM ensemble mean per city = 10MME average equivalent)
# ---------------------------------------------------------------------
threshold_fracs <- c(0.2, 0.4, 0.6, 0.8)

value_at_cutoff <- function(d_sorted, total_area, frac) {
  v <- d_sorted %>%
    filter(cumulative_area >= total_area * frac) %>%
    slice(1) %>%
    pull(value)
  if (length(v) == 0) max(d_sorted$value) else v
}

compute_def_metric <- function(metric) {
  wb_path <- here("data", paste0("simulated_data_", metric, ".xlsx"))
  areas <- read.xlsx(wb_path, sheet = "city_areas")

  # ---- 2.1 historical city-year values (ERA5-Land, 1980-2022) ----
  hist_long <- read.xlsx(wb_path, sheet = "ERA5_1980_2022") %>%
    left_join(areas, by = "city") %>%
    mutate(area_km2 = ifelse(is.na(area_km2), 0, area_km2)) %>%
    pivot_longer(-c(city, area_km2), names_to = "year", values_to = "value") %>%
    mutate(year = as.numeric(year)) %>%
    select(city, year, value, area_km2) %>%
    mutate(period = "Historical")

  # ---- 2.2 future city-year values (ensemble mean across the 10 GCMs) ----
  fut_long <- read.xlsx(wb_path, sheet = "GCM_2023_2100") %>%
    left_join(areas, by = "city") %>%
    mutate(area_km2 = ifelse(is.na(area_km2), 0, area_km2)) %>%
    pivot_longer(all_of(year_cols), names_to = "year", values_to = "value") %>%
    mutate(year = as.numeric(year)) %>%
    filter(scenario == DEF_SCENARIO) %>%
    group_by(city, year) %>%
    summarise(value = mean(value, na.rm = TRUE),
              area_km2 = dplyr::first(area_km2), .groups = "drop") %>%
    select(city, year, value, area_km2) %>%
    mutate(period = "Future")

  # ---- 2.3 areal thresholds per year -> segment-wise 7-yr centered mean ----
  bind_rows(hist_long, fut_long) %>%
    group_by(year) %>%
    group_modify(~ {
      total_area <- sum(.x$area_km2, na.rm = TRUE)
      d_sorted <- .x %>% arrange(desc(value)) %>%
        mutate(cumulative_area = cumsum(replace_na(area_km2, 0)))
      tibble(
        threshold_20 = value_at_cutoff(d_sorted, total_area, threshold_fracs[1]),
        threshold_40 = value_at_cutoff(d_sorted, total_area, threshold_fracs[2]),
        threshold_60 = value_at_cutoff(d_sorted, total_area, threshold_fracs[3]),
        threshold_80 = value_at_cutoff(d_sorted, total_area, threshold_fracs[4])
      )
    }) %>%
    ungroup() %>%
    mutate(period = ifelse(year <= 2022, "Historical", "Future")) %>%
    arrange(year) %>%
    group_by(period) %>%   # smooth separately within each data-source segment
    mutate(across(starts_with("threshold_"),
                  ~ zoo::rollmean(.x, k = 7, fill = "extend", align = "center"),
                  .names = "smooth_{.col}")) %>%
    ungroup()
}

res_def <- list()
for (m in metrics) res_def[[m]] <- compute_def_metric(m)

# ---------------------------------------------------------------------
# 3. Plotting (one shared theme -> identical styling across panels)
# ---------------------------------------------------------------------
panel_theme <- theme_minimal() +
  theme(
    panel.grid.major.x = element_blank(),
    panel.grid.major.y = element_line(color = alpha("grey50", 0.6), linewidth = 0.3, linetype = "dashed"),
    panel.grid.minor = element_blank(),
    legend.position = "bottom",
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
    axis.title  = element_text(size = 18, face = "bold"),
    axis.text   = element_text(size = 14),
    axis.ticks  = element_line(color = "black", linewidth = 0.5),
    axis.ticks.length = unit(3, "pt"),
    legend.title = element_blank(),
    legend.text  = element_text(size = 14),
    axis.text.x  = element_text(margin = margin(t = 5)),
    plot.margin  = margin(10, 20, 10, 10)
  )

legend_labels <- c("ERA5-Land", "SSP1-2.6", "SSP2-4.5", "SSP5-8.5")
legend_names  <- c("ERA5", "ssp126", "ssp245", "ssp585")

area_levels   <- c("20% Area", "40% Area", "60% Area", "80% Area")
area_colors   <- c("20% Area" = "#88C4E8", "40% Area" = "#DB6968",
                   "60% Area" = "#93CC82", "80% Area" = "#EFCA72")

# ---- 3.1 A-C panels ----
make_abc_panel <- function(era5_summary, future_summary, y_label) {
  ggplot() +
    geom_line(data = era5_summary,
              aes(x = year, y = mean, color = scenario), linewidth = 1.2) +
    geom_ribbon(data = future_summary,
                aes(x = year, ymin = q25, ymax = q75, fill = scenario),
                alpha = 0.2, color = NA, show.legend = FALSE) +
    geom_line(data = future_summary,
              aes(x = year, y = mean, color = scenario), linewidth = 1) +
    scale_color_manual(values = c("ERA5" = "black", "ssp126" = "#00BA38",
                                  "ssp245" = "#619CFF", "ssp585" = "#F8766D"),
                       labels = legend_labels, breaks = legend_names, name = "Scenario / Data source") +
    scale_fill_manual(values = c("ssp126" = "#00BA38", "ssp245" = "#619CFF", "ssp585" = "#F8766D"),
                      labels = c("SSP1-2.6", "SSP2-4.5", "SSP5-8.5"), name = "Scenario") +
    geom_vline(xintercept = vline_data_source, linetype = "dashed", color = "gray50", linewidth = 0.8) +
    scale_x_continuous(limits = c(1980, NA), expand = c(0, 0),
                       breaks = seq(1980, 2100, 20),
                       labels = function(x) format(x, scientific = FALSE)) +
    labs(x = "Year", y = y_label) +
    panel_theme +
    guides(color = guide_legend(nrow = 1, byrow = TRUE))
}

# ---- 3.2 D-F panels ----
make_def_panel <- function(sm, y_label) {
  plot_dat <- sm %>%
    pivot_longer(cols = matches("^smooth_threshold_"),
                 names_to = "p", values_to = "smooth") %>%
    mutate(p = factor(recode(p,
      smooth_threshold_20 = "20% Area", smooth_threshold_40 = "40% Area",
      smooth_threshold_60 = "60% Area", smooth_threshold_80 = "80% Area"),
      levels = area_levels))

  ggplot(plot_dat, aes(x = year)) +
    geom_vline(xintercept = vline_data_source, linetype = "dashed", color = "gray50", linewidth = 0.8) +
    geom_vline(xintercept = vline_mid,         linetype = "dashed", color = "gray50", linewidth = 0.8) +
    geom_ribbon(aes(ymin = 0, ymax = smooth, fill = p), alpha = 0.8) +
    geom_line(aes(y = smooth, color = p), linewidth = 1) +
    scale_color_manual(values = area_colors, name = NULL) +
    scale_fill_manual(values = area_colors, name = NULL) +
    scale_x_continuous(limits = c(1980, NA), expand = c(0, 0),
                       breaks = seq(1980, 2100, 20),
                       labels = function(x) format(x, scientific = FALSE)) +
    labs(x = "Year", y = y_label) +
    panel_theme +
    guides(color = guide_legend(nrow = 1, byrow = TRUE),
           fill  = guide_legend(nrow = 1, byrow = TRUE))
}

P_frequency <- make_abc_panel(res$frequency$era5_summary, res$frequency$future_summary, "Frequency")
P_duration  <- make_abc_panel(res$duration$era5_summary,  res$duration$future_summary,  "Duration")
P_severity  <- make_abc_panel(res$severity$era5_summary,  res$severity$future_summary,  "Severity")

P_area_frequency <- make_def_panel(res_def$frequency, "Frequency")
P_area_duration  <- make_def_panel(res_def$duration,  "Duration")
P_area_severity  <- make_def_panel(res_def$severity,  "Severity")

# ---------------------------------------------------------------------
# 4. Assemble the 6-panel figure: (A|D) / (B|E) / (C|F)
#    Custom tag vector so labels follow the panel positions.
# ---------------------------------------------------------------------
no_x_title <- theme(axis.title.x = element_blank())

combined_plot <-
  (P_frequency    + no_x_title | P_area_frequency + no_x_title) /
  (P_duration     + no_x_title | P_area_duration  + no_x_title) /
  (P_severity                  | P_area_severity) +
  plot_layout(guides = "collect") &
  theme(legend.position = "bottom")

combined_plot <- combined_plot +
  plot_annotation(tag_levels = list(c("A", "D", "B", "E", "C", "F"))) &
  theme(plot.tag = element_text(size = 18, face = "bold", hjust = -0.5, vjust = 1.5))

ggsave(here("output", "fig1_ABCDEF.png"), combined_plot, width = 12.5, height = 11.5, dpi = 600)

cat("Figure written: output/fig1_ABCDEF.png\n")
