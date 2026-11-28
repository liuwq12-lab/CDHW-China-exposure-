# =============================================================================
# Figure 2: Boxplots of changes (Delta) in CDHW event characteristics
#            by region under three SSP scenarios and three future periods
#
# Reference run: R 4.6.0 -- see renv.lock / sessionInfo.txt for package versions
#
# Pipeline:
#   (1) Read simulated input data (two Excel workbooks in data/)
#   (2) Compute period means, city-level deltas vs. the 1980-2014 baseline
#   (3) Apply area weights within each region; remove outliers (3-sigma rule)
#   (4) Draw boxplots (9 boxes per panel: 3 scenarios x 3 periods) with
#       region-level area-weighted mean diamonds
#
# NOTE ON SCOPE: the full figure contains 18 regional sub-panels. For this
#   provided code package the input data cover only 3 illustrative regions
#   ("Region A/B/C", placeholder codes) so the figure shows 9 panels.
#   The script is data-driven: adding more regions to the input workbooks
#   automatically extends the figure, with no code changes.
#
# NOTE ON RANDOMNESS: this script contains no stochastic step (no sampling,
#   no bootstrap); the set.seed() below is kept only as a reproducibility
#   convention. The simulated data in data/ were generated once with
#   seed 2026 and are shipped as fixed files.
# =============================================================================

set.seed(2026)

# 0. Environment ---------------------------------------------------------------
if (.Platform$OS.type == "windows") {
  invisible(try(Sys.setlocale("LC_ALL", "English_United States.utf8"), silent = TRUE))
}

# Locate the package root (the folder that contains R/, data/ and output/
# and the .here sentinel). Three ways of running the code are supported:
#   (1) Rscript R/plot_fig2.R      -> the --file argument gives the script path
#   (2) source(".../R/plot_fig2.R") -> the file path is recovered from the
#       source() call frame
#   (3) code pasted into the console -> either setwd() to the package root
#       first, or set `package_root` below to the package root path;
#       otherwise the script stops with an explicit error
package_root <- NULL   # e.g. "C:/path/to/fig_2"; NULL = auto-detect

find_root_from <- function(dir) {
  dir <- normalizePath(dir, mustWork = FALSE)
  repeat {
    if (file.exists(file.path(dir, ".here"))) return(dir)
    up <- dirname(dir)
    if (identical(up, dir)) {
      stop("No .here sentinel found above: ", dir, call. = FALSE)
    }
    dir <- up
  }
}

resolve_root <- function() {
  # (0) explicit user override wins over auto-detection
  if (!is.null(package_root)) {
    return(find_root_from(package_root))
  }
  # (1) Rscript / knitr: --file argument
  f <- grep(r"{^--file=}", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(f) == 1) {
    return(find_root_from(dirname(sub(r"{^--file=}", "", f[1]))))
  }
  # (2) source(): recover the file argument from the innermost source() call
  for (i in rev(seq_len(sys.nframe()))) {
    cl <- sys.call(i)
    if (is.call(cl) && identical(cl[[1]], as.name("source"))) {
      fl <- tryCatch(eval(cl$file, envir = sys.frame(i)), error = function(e) NULL)
      if (!is.null(fl)) {
        p <- normalizePath(as.character(fl), mustWork = FALSE)
        if (file.exists(p)) return(find_root_from(dirname(p)))
      }
    }
  }
  # (3) interactive paste: fall back to the working directory
  if (file.exists(file.path(getwd(), ".here"))) return(getwd())
  stop("Package root not found. Run the code as a file (Rscript or ",
       "source(...)) or setwd() to the package root (the folder containing ",
       ".here) before running the code.", call. = FALSE)
}

setwd(resolve_root())

suppressPackageStartupMessages({
  library(here)        # project-root-relative paths
  library(tidyverse)   # data handling + ggplot2
  library(readxl)      # read xlsx
  library(scales)
  library(patchwork)
  library(grid)
})

# 1. Paths (all relative to the package root, resolved by here::here()) --------
data_hist_xlsx <- here("data", "simulated_historical.xlsx")
data_fut_xlsx  <- here("data", "simulated_future.xlsx")
out_dir        <- here("output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# Fail fast with an explicit message if the working data cannot be found
# (e.g. the code was run against the wrong project root)
if (!file.exists(data_hist_xlsx) || !file.exists(data_fut_xlsx)) {
  stop("Input data not found under the resolved package root: ",
       getwd(), "\nExpected: ", data_hist_xlsx, " and ", data_fut_xlsx,
       "\nMake sure you are running the code inside the fig_2 package folder.",
       call. = FALSE)
}

# 2. Read input data -----------------------------------------------------------
# 2.1 City areas (km2, Albers equal-area) used for within-region weighting
china_city_area <- read_excel(data_hist_xlsx, sheet = "city_areas") %>%
  select(city, group, area_km2) %>%
  distinct()

# 2.2 Historical MME series, 1980-2014 (one sheet per feature)
read_hist <- function(feature) {
  df <- read_excel(data_hist_xlsx, sheet = feature)
  names(df) <- sub(r"{^\.{3}}", "", names(df))   # readxl may prefix "..." to numeric headers
  df %>%
    pivot_longer(
      cols = matches(r"{^(19|20)\d{2}$}"),        # year columns 1980-2014
      names_to = "year", values_to = "value"
    ) %>%
    mutate(
      year    = as.numeric(year),
      period  = "historical",
      scenario = "HIST",
      feature = feature
    ) %>%
    filter(!is.na(city), !is.na(group))
}

hist_combined <- bind_rows(
  read_hist("frequency"),
  read_hist("duration"),
  read_hist("severity")
)

# 2.3 Future scenario series, 2023-2100 (one sheet per scenario x feature)
read_fut <- function(sheet, scenario, feature_type) {
  read_excel(data_fut_xlsx, sheet = sheet) %>%
    pivot_longer(
      cols = starts_with("X"),                    # year columns X2023-X2100
      names_to = "year", values_to = "value"
    ) %>%
    mutate(
      year   = as.numeric(str_remove(year, r"{^X}")),
      period = case_when(
        year >= 2041 & year <= 2060 ~ "p2041_2060",
        year >= 2061 & year <= 2080 ~ "p2061_2080",
        year >= 2081 & year <= 2100 ~ "p2081_2100",
        TRUE ~ NA_character_
      ),
      scenario = scenario,
      feature  = feature_type
    ) %>%
    filter(!is.na(city), !is.na(group), !is.na(period))
}

fut_combined <- bind_rows(
  read_fut("ssp126_frequency", "ssp126", "frequency"),
  read_fut("ssp126_duration",  "ssp126", "duration"),
  read_fut("ssp126_severity",  "ssp126", "severity"),
  read_fut("ssp245_frequency", "ssp245", "frequency"),
  read_fut("ssp245_duration",  "ssp245", "duration"),
  read_fut("ssp245_severity",  "ssp245", "severity"),
  read_fut("ssp585_frequency", "ssp585", "frequency"),
  read_fut("ssp585_duration",  "ssp585", "duration"),
  read_fut("ssp585_severity",  "ssp585", "severity")
)

# 3. Period means and area weights ---------------------------------------------
period_mean <- bind_rows(hist_combined, fut_combined) %>%
  group_by(city, group, scenario, period, feature) %>%
  summarise(mean_value = mean(value, na.rm = TRUE), .groups = "drop") %>%
  left_join(china_city_area, by = c("city", "group")) %>%
  mutate(area_km2 = ifelse(is.na(area_km2), 0, area_km2))

region_total_area <- period_mean %>%
  select(city, group, area_km2) %>%
  distinct() %>%
  group_by(group) %>%
  summarise(total_area = sum(area_km2, na.rm = TRUE), .groups = "drop") %>%
  filter(total_area > 0)

city_weight <- period_mean %>%
  select(city, group, area_km2) %>%
  distinct() %>%
  left_join(region_total_area, by = "group") %>%
  mutate(area_weight = area_km2 / total_area) %>%
  select(city, group, area_weight) %>%
  filter(!is.na(area_weight))

# 4. Area-weighted changes relative to the historical baseline -----------------
# 4.1 Historical baseline (1980-2014 mean, per city)
hist_baseline <- period_mean %>%
  filter(scenario == "HIST", period == "historical") %>%
  select(city, group, feature, hist_mean = mean_value)

# 4.2 Scenario / period definitions
period_defs <- tribble(
  ~period,      ~period_label,
  "p2041_2060", "2041-2060",
  "p2061_2080", "2061-2080",
  "p2081_2100", "2081-2100"
)

scenario_defs <- tribble(
  ~scenario, ~scenario_label,
  "ssp126",  "SSP1-2.6",
  "ssp245",  "SSP2-4.5",
  "ssp585",  "SSP5-8.5"
)

# Factor levels: period is the outer level, scenario the inner level
# (3 consecutive boxes per period)
scenario_levels <- unlist(lapply(period_defs$period_label, function(pl) {
  paste0(scenario_defs$scenario_label, " (", pl, ")")
}), use.names = FALSE)

# 4.3 City-level delta, 3-sigma outlier removal within
#     (region x scenario-period x feature)
city_delta <- period_mean %>%
  filter(scenario != "HIST") %>%
  left_join(hist_baseline, by = c("city", "group", "feature")) %>%
  mutate(delta_value = mean_value - hist_mean) %>%
  left_join(city_weight, by = c("city", "group")) %>%
  filter(!is.na(delta_value), !is.na(area_weight)) %>%
  left_join(period_defs, by = "period") %>%
  left_join(scenario_defs, by = "scenario") %>%
  mutate(
    scenario_period = paste0(scenario_label, " (", period_label, ")"),
    scenario_period = factor(scenario_period, levels = scenario_levels)
  ) %>%
  group_by(group, scenario_period, feature) %>%
  mutate(mu = mean(delta_value, na.rm = TRUE),
         sigma = sd(delta_value, na.rm = TRUE)) %>%
  filter(abs(delta_value - mu) <= 3 * sigma) %>%
  ungroup()

# 4.4 Region-level area-weighted mean delta (diamond points)
region_weighted_delta <- city_delta %>%
  group_by(group, scenario_period, feature) %>%
  summarise(weighted_delta = sum(delta_value * area_weight, na.rm = TRUE),
            .groups = "drop")

# 5. Plot parameters -------------------------------------------------------------
# 9-color scheme: light -> dark within each scenario = near -> far period
scenario_colors <- c(
  "SSP1-2.6 (2041-2060)" = "#E8F4C0",
  "SSP2-4.5 (2041-2060)" = "#CDEEF7",
  "SSP5-8.5 (2041-2060)" = "#FCDCE3",
  "SSP1-2.6 (2061-2080)" = "#9CCB5B",
  "SSP2-4.5 (2061-2080)" = "#55AAD6",
  "SSP5-8.5 (2061-2080)" = "#EE7C93",
  "SSP1-2.6 (2081-2100)" = "#1F6B2E",
  "SSP2-4.5 (2081-2100)" = "#08406B",
  "SSP5-8.5 (2081-2100)" = "#A00B31"
)

# Regions are derived from the input data (placeholder codes here:
# Region A / Region B / Region C). Add more regions in the workbooks to
# extend the figure.
regions <- sort(unique(city_delta$group))

region_data <- lapply(regions, function(rg) {
  pick_city <- function(f) {
    city_delta %>%
      filter(group == rg, feature == f) %>%
      mutate(scenario_period = factor(scenario_period, levels = scenario_levels))
  }
  pick_w <- function(f) {
    region_weighted_delta %>%
      filter(group == rg, feature == f) %>%
      mutate(scenario_period = factor(scenario_period, levels = scenario_levels))
  }
  list(
    city = list(frequency = pick_city("frequency"),
                duration  = pick_city("duration"),
                severity  = pick_city("severity")),
    weighted = list(frequency = pick_w("frequency"),
                    duration  = pick_w("duration"),
                    severity  = pick_w("severity"))
  )
})
names(region_data) <- regions

# Global y-axis range per feature (shared across all region panels)
calculate_global_limits <- function(feature_name) {
  vals <- unlist(lapply(region_data, function(d) {
    c(d$city[[feature_name]]$delta_value, d$weighted[[feature_name]]$weighted_delta)
  }), use.names = FALSE)
  c(floor(min(vals, na.rm = TRUE) * 1.1), ceiling(max(vals, na.rm = TRUE) * 1.1))
}

global_limits <- list(
  frequency = calculate_global_limits("frequency"),
  duration  = calculate_global_limits("duration"),
  severity  = calculate_global_limits("severity")
)

print(global_limits)

# Summary function for median lines: explicit ymin/ymax so that errorbar
# draws a zero-height horizontal segment
median_df <- function(v) {
  m <- median(v, na.rm = TRUE)
  data.frame(y = m, ymin = m, ymax = m)
}

# 6. One-feature panel -----------------------------------------------------------
plot_cdhw_feature <- function(data, weighted_data, feature_name, show_title = FALSE,
                              region_title = NULL, show_y_label = TRUE,
                              tag_letter = NULL, show_x_label = FALSE) {
  # Plotmath for the Delta symbol (robust across PNG devices); second line
  # is the unit, in parentheses and slightly smaller
  y_label <- switch(
    feature_name,
    frequency = expression(atop(bold(Delta ~ "Frequency"),
                                scriptstyle("(" * "events yr"^-1 * ")"))),
    duration  = expression(atop(bold(Delta ~ "Duration"),
                                scriptstyle("(" * "days yr"^-1 * ")"))),
    severity  = expression(atop(bold(Delta ~ "Severity"),
                                scriptstyle("(" * "severity yr"^-1 * ")")))
  )

  # x-axis: period labels centered under the middle box of each 3-box group
  x_breaks <- if (show_x_label) scenario_levels[c(2, 5, 8)] else NULL
  x_labels <- if (show_x_label) as.character(period_defs$period_label) else waiver()

  p <- ggplot(data, aes(x = scenario_period, y = delta_value, fill = scenario_period)) +
    # separators between the three periods (9 boxes -> 3 groups)
    geom_vline(xintercept = c(3.5, 6.5), linetype = "dotted",
               color = "grey15", linewidth = 0.8) +
    # whiskers first so the boxes cover the parts inside the box
    stat_boxplot(geom = "errorbar", width = 0.28, linewidth = 0.9) +
    geom_boxplot(
      color = "black", linewidth = 0.9,
      outlier.shape = 19, outlier.size = 1.6, outlier.color = "black",
      median.linewidth = 0
    ) +
    # median line: white under-stroke first for the dark (2081-2100) boxes,
    # then the black line on top for all boxes
    stat_summary(data = data[grepl("2081-2100", as.character(data$scenario_period)), ],
                 fun.data = median_df, geom = "errorbar", width = 0.60, linewidth = 1.5,
                 color = "white", show.legend = FALSE) +
    stat_summary(fun.data = median_df, geom = "errorbar", width = 0.60, linewidth = 0.9,
                 color = "black", show.legend = FALSE) +
    # region-level area-weighted mean: black diamond with white outline
    geom_point(
      data = weighted_data, aes(y = weighted_delta),
      shape = 23, fill = "black", color = "white",
      size = 2.9, stroke = 0.6
    ) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "gray50", linewidth = 0.7) +
    labs(
      title = if (show_title) region_title else "",
      x = NULL,
      y = if (show_y_label) y_label else "",
      fill = NULL
    ) +
    # legend: one row per scenario, three light-to-dark shades within a row,
    # scenario name at the end of the row
    scale_fill_manual(
      values = scenario_colors, drop = FALSE,
      breaks = scenario_levels[c(1, 4, 7, 2, 5, 8, 3, 6, 9)],
      labels = c("", "", "SSP1-2.6",
                 "", "", "SSP2-4.5",
                 "", "", "SSP5-8.5")
    ) +
    scale_x_discrete(expand = expansion(add = 0.6),
                     breaks = x_breaks, labels = x_labels) +
    scale_y_continuous(limits = global_limits[[feature_name]],
                       expand = expansion(mult = c(0, 0))) +
    theme_bw() +
    theme(
      plot.title = element_text(hjust = 0.5, size = 32, face = "bold", margin = margin(b = 10)),
      axis.title = element_text(size = 32, face = "bold"),
      axis.text.x  = if (show_x_label) {
        element_text(size = 21, color = "black", angle = 45, hjust = 1, vjust = 1)
      } else {
        element_blank()
      },
      axis.ticks.x = if (show_x_label) element_line(linewidth = 0.8) else element_blank(),
      axis.text.y  = element_text(size = 20, color = "black"),
      panel.grid = element_blank(),
      panel.border = element_rect(color = "black", linewidth = 1),
      plot.margin = if (show_x_label) {
        margin(t = 6, b = 62, l = 2, r = 2)
      } else {
        margin(t = 6, b = 6, l = 2, r = 2)
      }
    )

  if (!is.null(tag_letter)) {
    p <- p + annotate("text", x = -Inf, y = Inf, label = paste0("(", tag_letter, ")"),
                      hjust = -0.2, vjust = 1.5, size = 8, fontface = "bold")
  }
  p
}

# Optional (a)(b)(c)... panel tags in the top-left corner of each panel
panel_tags <- FALSE

# 7. One region = one column of three stacked panels -----------------------------
generate_region_plots <- function(region_key, show_y_labels = FALSE, letters = NULL) {
  d <- region_data[[region_key]]
  tg <- if (panel_tags) letters else NULL

  p_freq <- plot_cdhw_feature(d$city$frequency, d$weighted$frequency, "frequency",
                              show_title = TRUE, region_title = region_key,
                              show_y_label = show_y_labels,
                              tag_letter = if (is.null(tg)) NULL else tg[1])
  p_dur <- plot_cdhw_feature(d$city$duration, d$weighted$duration, "duration",
                             show_title = FALSE, show_y_label = show_y_labels,
                             tag_letter = if (is.null(tg)) NULL else tg[2])
  p_sev <- plot_cdhw_feature(d$city$severity, d$weighted$severity, "severity",
                             show_title = FALSE, show_y_label = show_y_labels,
                             tag_letter = if (is.null(tg)) NULL else tg[3],
                             show_x_label = TRUE)

  patchwork::wrap_plots(p_freq, p_dur, p_sev, ncol = 1, heights = c(1, 1, 1))
}

n_reg <- length(regions)
letters_list <- if (panel_tags) {
  split(seq_len(3 * n_reg), rep(seq_len(n_reg), each = 3))
} else {
  rep(list(NULL), n_reg)
}

p_list <- lapply(seq_len(n_reg), function(i) {
  generate_region_plots(regions[i],
                        show_y_labels = (i == 1),
                        letters = letters_list[[i]])
})

# 8. Assemble the final figure (single shared legend at the bottom) ---------------
final_plot <- patchwork::wrap_plots(p_list, ncol = n_reg) +
  plot_layout(guides = "collect") &
  theme(
    legend.position = "bottom",
    legend.direction = "horizontal",
    legend.text = element_text(size = 26),
    legend.key.width  = unit(1.35, "cm"),
    legend.key.height = unit(0.85, "cm"),
    legend.spacing.x  = unit(0.22, "cm"),
    legend.spacing.y  = unit(0.22, "cm"),
    legend.box.margin = margin(t = 8, b = 6)
  ) &
  guides(fill = guide_legend(
    nrow = 3, byrow = TRUE, title = NULL,
    override.aes = list(color = "black", linewidth = 0.8)
  ))

if (interactive()) print(final_plot)  # batch (Rscript) skips this so no default Rplots.pdf device is opened; ggsave below is the real output

fig_path <- file.path(out_dir, "fig_2.png")
ggsave(filename = fig_path, plot = final_plot,
       width = 16, height = 17.66, dpi = 600, device = "png")
message("Figure written to: ", fig_path)
