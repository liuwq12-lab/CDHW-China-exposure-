# =====================================================================
# plot_fig3.R
# Figure 3 (schematic example): spatial distribution of onset-timing
# trends, SSP126 panel only.
#
# This script is a self-contained, reproducible demo version of the
# manuscript figure. All input data are SIMULATED:
#   - "cities" are code-named grid cells (C001-C100), not real places;
#   - region codes R1-R6 stand for the six analysis regions.
# The script performs PLOTTING ONLY. Trend estimation (OLS regression,
# multi-model ensemble aggregation, direction-agreement statistics)
# is done in a separate upstream analysis script and is intentionally
# NOT included here; the script consumes the final ensemble table.
#
# Inputs (relative to the project root, resolved with here::here()):
#   data/data_city_trend.xlsx   (sheet: city_trend)
#   data/data_map_geometry.xlsx (sheets: city_polygons, region_borders)
# Output:
#   output/fig_3.png
#
# Coordinate reference system: all geometries are provided in a
# Lambert Azimuthal Equal-Area metric projection
#   +proj=laea +lat_0=40 +lon_0=104
# so that hatch spacing is expressed in metres.
#
# Reproducibility: this script contains no stochastic steps; set.seed()
# is retained at the top per reproducibility policy in case any
# downstream sampling is added.
# =====================================================================

# Ensure a UTF-8-capable locale so that non-ASCII project paths (e.g.
# Chinese directory names) are resolved correctly on Windows. Harmless
# on other platforms (wrapped in try()).
try(Sys.setlocale("LC_ALL", ".UTF-8"), silent = TRUE)

set.seed(42)

library(here)
library(readxl)
library(dplyr)
library(sf)
library(ggplot2)
library(scales)
library(colorspace)
library(ggspatial)

# ---------------------------------------------------------------------
# 0. Paths (relative, resolved from the project root via here::here())
# ---------------------------------------------------------------------
data_dir <- here::here("data")
out_dir  <- here::here("output")
dir.create(out_dir, showWarnings = FALSE)

file_trend <- file.path(data_dir, "data_city_trend.xlsx")
file_geo   <- file.path(data_dir, "data_map_geometry.xlsx")

# Guard: here() resolves paths from the CURRENT working directory. If
# this script is run from inside another package folder (e.g. fig_1 or
# fig_2), the data files will not be found. Stop early with a clear
# message instead of a confusing "path does not exist" error.
if (!file.exists(file_trend) || !file.exists(file_geo)) {
  stop(
    "Input data not found at: ", file_trend, "\n",
    "here() resolved the project root to: ", here::here(), "\n",
    "Set the R working directory to the fig_3 package root (the folder ",
    "containing plot_fig3.R and data/), e.g. in RStudio:\n",
    "  Session > Set Working Directory > To Source File Location,\n",
    "then re-run the script."
  )
}

# ---------------------------------------------------------------------
# 1. Read input data
# ---------------------------------------------------------------------
# 1.1 Ensemble trend table (one row per city x scenario).
#     Columns: city, group, scenario, decadal_slope (days/decade,
#     ensemble median), n_valid (number of GCMs with valid trends),
#     n_pos / n_neg (models with positive / negative slope),
#     hatch_flag (direction-agreement criterion, TRUE/FALSE).
trend_all <- readxl::read_excel(file_trend, sheet = "city_trend")

# This demo draws the SSP126 panel only; the full figure repeats the
# block below for SSP245 and SSP585 with an identical colour scale.
PANEL_SCENARIO <- "SSP126"
plot_data <- trend_all %>% filter(scenario == PANEL_SCENARIO)

# 1.2 City polygons built from a vertex table (WKT-free reconstruction)
verts <- readxl::read_excel(file_geo, sheet = "city_polygons") %>%
  arrange(city, vertex_id)

CRS_PLOT <- "+proj=laea +lat_0=40 +lon_0=104"

city_ids <- unique(verts$city)
poly_list <- lapply(city_ids, function(id) {
  d <- verts[verts$city == id, ]
  m <- cbind(d$x, d$y)
  # ensure the ring is explicitly closed
  if (!identical(unname(m[1, ]), unname(m[nrow(m), ]))) m <- rbind(m, m[1, ])
  sf::st_polygon(list(m))
})
city_sf <- sf::st_sf(
  city = city_ids,
  geometry = sf::st_sfc(poly_list, crs = CRS_PLOT)
)

# 1.3 Region boundary lines
bverts <- readxl::read_excel(file_geo, sheet = "region_borders") %>%
  arrange(line_id, vertex_id)
line_ids <- unique(bverts$line_id)
line_list <- lapply(line_ids, function(id) {
  d <- bverts[bverts$line_id == id, ]
  sf::st_linestring(cbind(d$x, d$y))
})
region_borders <- sf::st_sf(
  line_id = line_ids,
  geometry = sf::st_sfc(line_list, crs = CRS_PLOT)
)

# 1.4 Join trend values to polygons (no matching city = NA -> grey)
plot_sf <- city_sf %>%
  left_join(plot_data, by = "city")

# ---------------------------------------------------------------------
# 2. Colour scale: symmetric, non-equidistant diverging bins centred
#    on 0. Negative = earlier onset (purple), positive = later onset
#    (green). Open intervals at both ends (<= -12 / >= 12 days/decade).
# ---------------------------------------------------------------------
brks <- c(-12, -8, -4, -2, -1, 0, 1, 2, 4, 8, 12)
labs <- c("<= -12", "-8", "-4", "-2", "-1", "0", "1", "2", "4", "8", ">= 12")
custom_colors <- colorspace::diverging_hcl(length(brks) - 1,
                                            palette = "Purple-Green",
                                            rev = FALSE)

# Piecewise-linear transform mapping the unequal breaks to [0, 1] so
# that every bin occupies the same visual width in the colour bar
t_vals <- seq(0, 1, length.out = length(brks))
pw_trans <- scales::trans_new(
  name     = "pw_symmetric",
  transform = function(x) approx(x = brks, y = t_vals, xout = x, rule = 2)$y,
  inverse   = function(y) approx(x = t_vals, y = brks, xout = y, rule = 2)$y,
  domain    = range(brks)
)

# ---------------------------------------------------------------------
# 3. Direction-agreement hatching
#    A single family of parallel 45-degree lines with a uniform spacing
#    is generated first and then clipped to the union of the cities
#    that satisfy the agreement criterion (hatch_flag == TRUE). This
#    keeps the line spacing identical everywhere, unlike per-polygon
#    pattern fills.
# ---------------------------------------------------------------------
HATCH_SPACING_M <- 22000   # metres, in the laea projection (tune to taste)
HATCH_ANGLE     <- 45
HATCH_COLOR     <- "grey10"
HATCH_LWD       <- 0.25

make_hatch_lines <- function(hatch_data, spacing = HATCH_SPACING_M) {
  u <- sf::st_union(sf::st_make_valid(hatch_data))
  if (sf::st_is_empty(u)) return(NULL)
  bb <- sf::st_bbox(u)
  # Lines y = x + c0 (45 deg); sampling step of c0 = spacing * sqrt(2)
  c0_seq <- seq(bb$ymin - bb$xmax, bb$ymax - bb$xmin, by = spacing * sqrt(2))
  if (length(c0_seq) == 0) return(NULL)
  mk_line <- function(c0) {
    sf::st_linestring(matrix(c(bb$xmin, bb$xmin + c0,
                               bb$xmax, bb$xmax + c0),
                             ncol = 2, byrow = TRUE))
  }
  lines <- sf::st_sfc(lapply(c0_seq, mk_line), crs = sf::st_crs(u))
  rect  <- sf::st_as_sfc(bb)
  lines <- sf::st_intersection(lines, rect)  # clip to bounding box first
  lines <- sf::st_intersection(lines, u)     # then to the union of cities
  lines
}

hatch_data <- plot_sf %>% filter(!is.na(hatch_flag), hatch_flag == TRUE)
hatch_ln   <- if (nrow(hatch_data) > 0) make_hatch_lines(hatch_data) else NULL

# ---------------------------------------------------------------------
# 4. Main map (single panel: SSP126)
#    coord_sf must come after all geom_sf layers, otherwise adding
#    layers in a different CRS resets the display window.
# ---------------------------------------------------------------------
bb_all <- sf::st_bbox(city_sf)

p <- ggplot() +
  # 4.1 City fill layer (ensemble-median trend)
  geom_sf(data = plot_sf, aes(fill = decadal_slope),
          color = "black", linewidth = 0.2) +
  scale_fill_stepsn(
    colors   = custom_colors,
    trans    = pw_trans,
    limits   = range(brks),
    breaks   = brks,
    labels   = labs,
    oob      = scales::squish,
    na.value = "grey85",   # cities without a valid estimate -> grey
    name     = "Onset Timing Trend (days/decade)",
    guide = guide_colorsteps(
      title.position = "top",
      title.hjust    = 0.5,
      barwidth  = unit(16, "cm"),
      barheight = unit(0.8, "cm")
    )
  )

# 4.2 Direction-agreement hatch layer (uniform spacing, pre-clipped)
if (!is.null(hatch_ln)) {
  p <- p + geom_sf(data = hatch_ln, color = HATCH_COLOR,
                   linewidth = HATCH_LWD, alpha = 0.85)
}

p <- p +
  # 4.3 Region boundary lines
  geom_sf(data = region_borders, color = "black",
          linewidth = 0.6, fill = NA) +
  coord_sf(
    xlim = c(bb_all["xmin"] - 50000, bb_all["xmax"] + 50000),
    ylim = c(bb_all["ymin"] - 50000, bb_all["ymax"] + 50000),
    crs  = CRS_PLOT,
    expand = FALSE
  ) +
  annotation_scale(location = "bl", width_hint = 0.3, text_cex = 0.8) +
  annotation_north_arrow(
    location = "tl", which_north = "F",
    style = north_arrow_fancy_orienteering(text_size = 9),
    height = unit(1.1, "cm"), width = unit(1.1, "cm"),
    pad_x = unit(0.2, "cm"), pad_y = unit(0.2, "cm")
  ) +
  labs(title = PANEL_SCENARIO) +
  theme_minimal() +
  theme(
    legend.position  = "bottom",
    plot.title       = element_text(face = "bold", hjust = 0.5, size = 16),
    panel.border     = element_rect(color = "black", fill = NA, linewidth = 0.8),
    axis.text        = element_text(size = 9, color = "black"),
    panel.grid.major = element_line(color = "grey80", linewidth = 0.3),
    legend.title     = element_text(size = 11, face = "bold"),
    legend.text      = element_text(size = 10)
  )

# ---------------------------------------------------------------------
# 5. Save
# ---------------------------------------------------------------------
out_file <- file.path(out_dir, "fig_3.png")
ggsave(out_file, plot = p, width = 12, height = 11, dpi = 600, bg = "white")
cat("Saved:", out_file, "\n")
