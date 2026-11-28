# =====================================================================
# R/plot_fig4.R
# ---------------------------------------------------------------------
# Figure 4 (a-c): Historical-future time series of national population
# exposure to compound drought-heatwave (CDHW), Total population caliber.
#
#   (a) Frequency exposure — million person-events per year
#   (b) Duration exposure  — million person-days per year
#   (c) Severity exposure  — million person-severity units per year
#
# Black line : historical estimates, 1990-2022
# Colour lines: SSP1-2.6 / SSP2-4.5 / SSP5-8.5, 2023-2100
# Dashed vertical line: observed/scenario boundary (2022.5)
# Rotated label "Total": row caliber, drawn outside the right edge of
#   the last panel
#
# PLOTTING ONLY — no statistical analysis, no trend fitting, and no
# output files other than the figure.
#
# INPUT   data/fig4_input_exposure.xlsx (sheets: frequency, duration,
#         severity; columns: period, year, exp_mln); replace the values
#         with the real data (same layout) to reproduce the figure.
# OUTPUT  output/fig_4.png  (single combined a-c figure, 600 dpi)
#
# Run:  source(here::here("R", "plot_fig4.R"))
#
# NOTE: no random number generation is used; set.seed() below is kept
#       only as a reproducibility convention.
# =====================================================================

suppressPackageStartupMessages({
  library(here)
  library(readxl)
  library(ggplot2); library(patchwork)
  library(grid)
})

set.seed(42)  # not used by the plotting code; reproducibility convention

# ---------------------------------------------------------------------
# 0. Global configuration (all paths relative to the project root)
# ---------------------------------------------------------------------
metrics   <- c("frequency", "duration", "severity")
scenarios <- c("historical", "ssp126", "ssp245", "ssp585")
scenario_labels <- c(historical = "Historical",
                     ssp126 = "SSP1-2.6", ssp245 = "SSP2-4.5", ssp585 = "SSP5-8.5")

dir.create(here("output"), recursive = TRUE, showWarnings = FALSE)

# ---------------------------------------------------------------------
# 1. Load plotting input data (national totals, long format)
# ---------------------------------------------------------------------
load_metric <- function(metric) {
  wb_path <- here("data", "fig4_input_exposure.xlsx")
  if (!file.exists(wb_path)) stop("Workbook not found: ", wb_path)

  d <- readxl::read_excel(wb_path, sheet = metric,
                          col_types = c("text", "numeric", "numeric"))
  if (!all(c("period", "year", "exp_mln") %in% colnames(d)))
    stop("[", metric, "] missing required columns: period / year / exp_mln")
  if (any(is.na(d$year)) || any(is.na(d$exp_mln)))
    stop("[", metric, "] NA values found in year or exp_mln")

  d$period    <- factor(d$period, levels = scenarios)
  d$indicator <- metric
  d
}
nat <- do.call(rbind, lapply(metrics, load_metric))

# ---------------------------------------------------------------------
# 2. Layout parameters
# ---------------------------------------------------------------------
panel_name <- c(frequency = "Frequency exposure",
                duration  = "Duration exposure",
                severity  = "Severity exposure")
panel_unit <- c(frequency = "(million person-events)",
                duration  = "(million person-days)",
                severity  = "(million person-severity units)")

# Line/scatter colors: dark line + point per period; legend keys are solid lines
cols_dark <- c(historical = "#000000", ssp126 = "#72B285",
               ssp245 = "#65A2D2", ssp585 = "#DB6968")

line_w  <- 0.45        # line width (thin line)
line_a  <- 0.55        # line alpha
pt_a    <- 0.85        # point alpha
pt_size <- 1.0         # point size
#   Period labels sit just inside the top edge of each panel (y = Inf +
#   vjust > 1), horizontally centered over each period. ggplot2
#   geom_text(size=) is in millimetres, not points: 3.5 mm ~ 10 pt.
seg_x   <- c(Historical = 2006, Projected = 2061.5)  # period midpoints
seg_vj  <- 1.8
seg_sz  <- 3.5
top_m   <- 0.12        # top margin of the y range (headroom for labels)
#   Row label: rotated clockwise 90 degrees (reads top-to-bottom). grid
#   rotates counter-clockwise for positive angles, hence the negative value.
label_rot   <- -90
label_sz    <- 14      # row-label font size (pt)
label_col_w <- 0.085   # width of the blank column holding the row label
x_lim <- c(1984, 2106) # explicit x limits (right edge leaves room for the label)

seg <- data.frame(lab = names(seg_x), x = unname(seg_x))

# Fixed y-axis breaks per indicator
ybreaks <- list(
  frequency = c(0, 400, 800, 1200, 1600),
  duration  = c(0, 10000, 20000, 30000, 40000),
  severity  = c(0, 50000, 100000, 150000, 200000)
)

# Shared y range per indicator: 0 at the bottom; top = data max + 12% headroom
ylim <- lapply(metrics, function(m) {
  r <- range(nat$exp_mln[nat$indicator == m])
  c(0, r[2] + top_m * (r[2] - r[1]))
})
names(ylim) <- metrics

# Cross-panel alignment: pad each panel's left margin so that the width of
# the y tick-label block is equalized (digit 4.7 pt + comma 2.3 pt at 8.5 pt
# font), keeping the left edges of all three panels strictly aligned.
lab_w_pt <- function(labs) {
  w <- function(s) {
    nd <- nchar(gsub("[^0-9]", "", s)); nc <- nchar(gsub("[^,]", "", s))
    nd * 4.7 + nc * 2.3
  }
  max(vapply(labs, w, numeric(1)))
}
fmt_comma <- function(z) format(z, big.mark = ",", scientific = FALSE, trim = TRUE)
lcol_w <- vapply(metrics, function(m) lab_w_pt(fmt_comma(ybreaks[[m]])), numeric(1))
pad    <- (max(lcol_w) - lcol_w) + 2        # pt: pad to the widest column + 2 pt
names(pad) <- metrics

# ---------------------------------------------------------------------
# 3. Panel factory and figure assembly
# ---------------------------------------------------------------------
mk_title <- function(metric) {
  parse(text = sprintf('atop(bold("%s"), italic("%s"))',
                       panel_name[metric], panel_unit[metric]))
}

# Row label: annotation_custom draws it outside the right edge of the panel
# in data coordinates (y span = full ylim, so the label is vertically
# centered on the panel); coord_cartesian(clip = "off") lets it render
# outside the panel.
mk_rowlab <- function(metric, lab) {
  annotation_custom(
    grob = textGrob(lab, rot = label_rot,
                    gp = gpar(fontsize = label_sz, fontface = "bold")),
    xmin = x_lim[2], xmax = x_lim[2] + 10,
    ymin = ylim[[metric]][1], ymax = ylim[[metric]][2])
}

mk_panel <- function(metric, row_lab = NULL) {
  d <- nat[nat$indicator == metric, ]
  p <- ggplot(d, aes(x = year, y = exp_mln)) +
    # dashed separator between the observed and scenario periods (2022.5)
    geom_vline(xintercept = 2022.5, linetype = "dashed",
               color = "grey40", linewidth = 0.6) +
    # annual series: dark thin line + points; color = period drives the legend
    geom_line(aes(color = period), linewidth = line_w, alpha = line_a) +
    geom_point(aes(color = period), alpha = pt_a, size = pt_size,
               show.legend = FALSE) +
    scale_x_continuous(limits = x_lim, expand = c(0, 0),
                       breaks = seq(1990, 2100, 20)) +
    scale_y_continuous(limits = ylim[[metric]], expand = c(0, 0),
                       breaks = ybreaks[[metric]], labels = fmt_comma) +
    scale_color_manual(values = cols_dark, labels = scenario_labels) +
    guides(color = guide_legend(override.aes = list(alpha = 1, linetype = 1))) +
    # period labels just inside the top edge of each panel
    geom_text(data = seg, aes(x = x, y = Inf, label = lab),
              size = seg_sz, fontface = "bold", color = "grey25",
              vjust = seg_vj, hjust = 0.5, inherit.aes = FALSE) +
    labs(x = NULL, y = NULL, color = NULL) +
    theme_bw() +
    theme(panel.grid = element_blank(),
          axis.text.x  = element_text(size = 9, color = "black"),
          axis.ticks.x = element_line(color = "black", linewidth = 0.5),
          axis.text.y  = element_text(size = 8.5, color = "black"),
          axis.ticks.y = element_line(color = "black", linewidth = 0.5),
          plot.title   = element_text(size = 12, face = "bold", hjust = 0.5,
                                      lineheight = 1.1, margin = margin(b = 4)),
          legend.position = "bottom",
          legend.text = element_text(size = 10),
          legend.key.width = unit(1.2, "cm"),
          plot.margin = margin(t = 26, r = 2, b = 8, l = 8 + pad[[metric]]))
  if (!is.null(row_lab)) p <- p + row_lab + coord_cartesian(clip = "off")
  p
}

# The row label is attached to the rightmost (severity) panel; the fourth
# layout column is a blank spacer that receives the overflowing label.
# NOTE: use wrap_plots(ncol = 4) directly; a nested (a+b+c+d) expression
# with a top-level plot_layout(widths) gets re-arranged by patchwork.
p_f <- mk_panel("frequency")
p_d <- mk_panel("duration")
p_s <- mk_panel("severity", row_lab = mk_rowlab("severity", "Total"))

fig <- wrap_plots(p_f, p_d, p_s, plot_spacer(),
                  ncol = 4, byrow = TRUE,
                  widths = c(1, 1, 1, label_col_w))
fig <- fig + plot_layout(guides = "collect")
fig <- fig & theme(legend.position = "bottom")

# ---------------------------------------------------------------------
# 4. Save (PNG only)
# ---------------------------------------------------------------------
ggsave(here("output", "fig_4.png"), fig,
       width = 13, height = 4.6, units = "in", dpi = 600)

cat("Figure written: output/fig_4.png\n")
