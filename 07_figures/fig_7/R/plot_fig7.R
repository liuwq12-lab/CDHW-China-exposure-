# =====================================================================
# R/plot_fig7.R
# ---------------------------------------------------------------------
# Figure 7: bubble chart of the relative change in the G_abs Gini
# coefficient (city-equal-weighted Gini of absolute population
# exposure) of compound drought-heatwave (CDHW) events versus the
# relative change in total population exposure, under SSP1-2.6.
#
# The figure is a single row of three square panels
# (columns = future windows):
#   P1 = 2041-2060, P2 = 2061-2080, P3 = 2081-2100
# The row label (SSP1-2.6) appears on the right of the row, rotated
# 90 degrees clockwise. Each bubble is one region (coded R1-R6);
# bubble colour = region code, bubble size = exposure metric
# (frequency / duration / severity).
#
#   output/fig7_a.png : y = relative change in G_abs (%)
#
# x-axis (shared): relative change in total population exposure,
#                  dR (%); the x-range and x-breaks are shared across
#                  the three panels.
#
# Data layout (per region x metric x window):
#   dG_x / G0_x * 100 = relative change of Gini coefficient x (%)
#   where x = Etot (G_abs), H (G_city), Hw (G_pop).
#
# INPUT   data/fig7_input_data.xlsx
#           sheet "gini_change":     region, metric, scen, window,
#                                    dG_Etot, G0_Etot, dG_H, G0_H,
#                                    dG_Hw, G0_Hw
#           sheet "exposure_change": region, metric, scen, window, dR
#         Replace the simulated values with the real data (same sheet
#         names and column layout) to reproduce the published figure
#         without any modification.
# OUTPUT  output/fig7_a.png (300 dpi, white background)
#
# NOTE: this script involves no random sampling, so no set.seed() is
#       needed. All paths are relative via here::here() (project root
#       = the folder containing the ".here" sentinel file).
#
# Run:  source(here::here("R", "plot_fig7.R"))
# =====================================================================

suppressPackageStartupMessages({
  library(here)
  library(dplyr)
  library(openxlsx)
  library(ggplot2)
  library(scales)
})

# ---------------------------------------------------------------------
# 0. Global configuration
# ---------------------------------------------------------------------
SCN_EN <- c(ssp126 = "SSP1-2.6", ssp245 = "SSP2-4.5", ssp585 = "SSP5-8.5")
MET_EN <- c(frequency = "Frequency", duration = "Duration", severity = "Severity")
WIN_EN <- c(P1 = "2041-2060", P2 = "2061-2080", P3 = "2081-2100")

REG_LEV <- c("R1", "R2", "R3", "R4", "R5", "R6")
REG_COL <- c("R1" = "#699ECA", "R2" = "#EDD283", "R3" = "#F898CB",
             "R4" = "#4DAF4A", "R5" = "#E53E3E", "R6" = "#731A73")
MET_SIZE <- c(Frequency = 4, Duration = 6.5, Severity = 9)

PAN_GAP <- 1.15   # panel spacing (shared by rows and columns)

# ---- canvas / font-size tuning knobs --------------------------------
# Scaling rule: if CANVAS_W/H are changed, PANEL_IN (side length of one
# square panel, inches) must be updated accordingly, otherwise the
# supplementary tick marks drawn inside the layout get the wrong length.
BASE      <- 12     # theme base font size
AX_TEXT   <- 11.5   # axis tick labels
AX_TITLE  <- 17     # x / y axis titles
STRIP     <- 15     # column titles (top) and row label (right)
LEG_TITLE <- 13     # legend titles
LEG_TEXT  <- 11.5   # legend text
CANVAS_W  <- 9.50   # canvas width  (in)
CANVAS_H  <- 5.15   # canvas height (in)
PANEL_IN  <- 2.45   # side length of one square panel (in)

# ---------------------------------------------------------------------
# 1. Read input data
# ---------------------------------------------------------------------
wb_path <- here("data", "fig7_input_data.xlsx")
if (!file.exists(wb_path)) stop("Workbook not found: ", wb_path)

GR <- read.xlsx(wb_path, sheet = "gini_change")
ET <- read.xlsx(wb_path, sheet = "exposure_change")

d <- GR %>%
  left_join(ET %>% select(region, metric, scen, window, dR),
            by = c("region", "metric", "scen", "window")) %>%
  mutate(
    Region = factor(region, levels = REG_LEV),
    Metric = factor(unname(MET_EN[metric]),
                    levels = c("Frequency", "Duration", "Severity")),
    SSP    = factor(unname(SCN_EN[scen]),
                    levels = unname(SCN_EN[intersect(names(SCN_EN),
                                                     unique(scen))])),
    Window = factor(unname(WIN_EN[window]), levels = unname(WIN_EN)),
    relG_Etot = dG_Etot / G0_Etot * 100    # G_abs (plotted here);
                                           # dG_H / dG_Hw columns exist in
                                           # the workbook but are not used
  ) %>%
  arrange(desc(Metric))                    # large bubbles first, so they
                                           # are not hidden by small ones

xlim <- c(floor(min(d$dR, na.rm = TRUE) * 1.10),
          ceiling(max(d$dR, na.rm = TRUE) * 1.05))
## With a wide x-range, 4 default breaks would overlap inside the square
## panels; fall back to three fixed breaks instead.
xbrk <- if (diff(xlim) > 1200) c(0, 1000, 2000) else scales::breaks_pretty(4)
cat("shared x-limit (dR %):", xlim, "| x breaks:", xbrk, "\n")

# ---------------------------------------------------------------------
# 2. Plotting function (one figure per Gini coefficient)
# ---------------------------------------------------------------------
make_fig <- function(yvar, ylab, fname, width = CANVAS_W, height = CANVAS_H) {
  yd   <- d[[yvar]]
  ylim <- c(floor(min(yd, na.rm = TRUE) * 1.15),
            ceiling(max(yd, na.rm = TRUE) * 1.15))
  cat(sprintf("  [%s] y-limit: %.1f .. %.1f\n", yvar, ylim[1], ylim[2]))

  ## keep only breaks inside the range (pretty() may return values
  ## outside; the supplementary ticks would then be drawn outside the box)
  ybrk <- scales::breaks_pretty(4)(ylim)
  ybrk <- ybrk[ybrk >= ylim[1] & ybrk <= ylim[2]]

  p <- ggplot(d, aes(x = dR, y = .data[[yvar]], colour = Region, size = Metric)) +
    geom_hline(yintercept = 0, linetype = "dashed", colour = "grey50", linewidth = 0.35) +
    geom_vline(xintercept = 0, linetype = "dashed", colour = "grey50", linewidth = 0.35) +
    geom_point(alpha = 0.55, stroke = 0) +
    facet_grid(SSP ~ Window)   # row = scenario (right-hand strip label),
                               # columns = windows (top strip labels)

  ## ---- supplementary tick marks on inner panels ----------------------
  ## ggplot2 draws y ticks only on the leftmost column and x ticks only
  ## on the bottom row; the inner panels get identical short ticks added
  ## as geom_segment segments (pointing outwards).
  XEXP <- c(0.16, 0.08); YEXP <- c(0.13, 0.12)
  xlef <- xlim[1] - XEXP[1] * diff(xlim); xrig <- xlim[2] + XEXP[2] * diff(xlim)
  ybot <- ylim[1] - YEXP[1] * diff(ylim); ytop <- ylim[2] + YEXP[2] * diff(ylim)
  tickFrac <- (2.8 / 72) / PANEL_IN     # 2.8 pt tick length as a fraction
                                        # of the panel side
  xtk <- tickFrac * (xrig - xlef)       # converted to x data units
  ytk <- tickFrac * (ytop - ybot)       # converted to y data units

  rlev <- levels(d$SSP)                 # facet rows
  clev <- levels(d$Window)              # facet columns

  ## x ticks: bottom edge of every panel above the bottom row
  ## (none when the layout has a single facet row)
  tbx <- if (length(rlev) > 1)
    expand.grid(dR = xbrk, .r = rlev[-length(rlev)], .c = clev,
                stringsAsFactors = FALSE) else NULL

  ## y ticks: left edge of every panel right of the leftmost column
  ## (none when the layout has a single facet column)
  tby <- if (length(clev) > 1)
    expand.grid(.y = ybrk, .r = rlev, .c = clev[-1],
                stringsAsFactors = FALSE) else NULL

  if (!is.null(tbx)) {
    tbx$y0 <- ybot; tbx$y1 <- ybot - ytk
    tbx$SSP <- tbx$.r; tbx$Window <- tbx$.c
    p <- p + geom_segment(data = tbx, aes(x = dR, xend = dR, y = y0, yend = y1),
                          inherit.aes = FALSE, colour = "black", linewidth = 0.5)
  }
  if (!is.null(tby)) {
    tby$yv <- tby$.y; tby$x0 <- xlef; tby$x1 <- xlef - xtk
    tby$SSP <- tby$.r; tby$Window <- tby$.c
    p <- p + geom_segment(data = tby, aes(x = x0, xend = x1, y = yv, yend = yv),
                          inherit.aes = FALSE, colour = "black", linewidth = 0.5)
  }

  ## ---- scales, guides, theme -----------------------------------------
  p <- p +
    scale_colour_manual(values = REG_COL, name = "Region") +
    scale_size_manual(values = MET_SIZE, name = "Exposure metric") +
    scale_x_continuous(limits = xlim, breaks = xbrk,
                       labels = function(v) paste0(v, "%"),
                       expand = expansion(mult = XEXP),
                       oob = scales::oob_keep) +   # keep supplementary ticks
    scale_y_continuous(limits = ylim, breaks = ybrk,
                       labels = function(v) paste0(v, "%"),
                       expand = expansion(mult = YEXP),
                       oob = scales::oob_keep) +   # that fall outside the box
    coord_cartesian(clip = "off") +                # bubbles may overflow the
                                                   # panel border, keep them
    labs(x = "Relative change in population exposure (%)", y = ylab) +
    ## legend split into two rows, one line each
    guides(colour = guide_legend(order = 1, nrow = 1, byrow = TRUE,
                                 override.aes = list(alpha = 1, size = 4)),
           size   = guide_legend(order = 2, nrow = 1, byrow = TRUE,
                                 override.aes = list(colour = "grey40", alpha = 0.7))) +
    theme_bw(base_size = BASE) +
    theme(
      aspect.ratio       = 1,                    # square panels
      panel.grid         = element_blank(),
      panel.border       = element_rect(colour = "grey20", linewidth = 0.5),
      panel.spacing      = unit(PAN_GAP, "lines"),   # equal row/column gap
      panel.spacing.x    = unit(PAN_GAP, "lines"),
      panel.spacing.y    = unit(PAN_GAP, "lines"),
      strip.background   = element_blank(),
      strip.text         = element_text(face = "bold", size = STRIP),
      strip.text.x       = element_text(face = "bold", size = STRIP,
                                        margin = margin(b = 6)),
      strip.text.y       = element_text(face = "bold", size = STRIP,
                                        angle = 270,          # rotated 90 deg clockwise
                                        margin = margin(l = 7)),
      axis.text          = element_text(colour = "black", size = AX_TEXT),
      axis.ticks         = element_line(colour = "black", linewidth = 0.5),
      axis.ticks.length  = unit(2.8, "pt"),
      axis.title         = element_text(face = "bold", size = AX_TITLE),
      axis.title.x       = element_text(face = "bold", size = AX_TITLE,
                                        margin = margin(t = 8)),
      axis.title.y       = element_text(face = "bold", size = AX_TITLE,
                                        margin = margin(r = 8)),
      legend.position    = "bottom",
      legend.box         = "vertical",           # the two legends stack
      legend.box.just    = "left",               # left-aligned as a block
      legend.box.spacing = unit(0.42, "cm"),
      legend.spacing.y   = unit(-0.22, "cm"),    # pull the two rows together
      legend.title       = element_text(face = "bold", size = LEG_TITLE,
                                        margin = margin(b = 1)),
      legend.text        = element_text(size = LEG_TEXT, margin = margin(t = 1)),
      plot.margin        = unit(c(0.3, 0.45, 0.2, 0.25), "cm")
    )

  dir.create(here("output"), recursive = TRUE, showWarnings = FALSE)
  fn <- here("output", paste0(fname, ".png"))
  ggsave(fn, p, width = width, height = height, dpi = 300, bg = "white")
  cat("  ->", fn, "\n")
  invisible(p)
}

# ---------------------------------------------------------------------
# 3. Produce the figure
# ---------------------------------------------------------------------
## The y-axis title uses plotmath; element_text(face) has no effect on
## plotmath expressions, so bold() wraps the whole expression here.
YLAB_A <- expression(bold("Relative change in " * bolditalic(G)[abs] * " (%)"))

make_fig(yvar = "relG_Etot", ylab = YLAB_A, fname = "fig7_a")

cat("done ->", here("output"), "\n")
