# Figure 5 - Reproducible plotting package

Figure 5 of the manuscript: spatial maps of population-exposure change
(OLS slope) for compound drought-heatwave (CDHW) frequency, duration and
severity. This package reproduces the **2-column subset** of the original
12-panel figure: column 1 (Historical) and column 2 (SSP1-2.6), across
3 rows (Frequency / Duration / Severity) = 6 map panels. One input set ->
one output: `R/plot_fig5.R` reads the workbooks and the example
geometries in `data/` and writes `output/fig5_ABC.png`.

## Directory structure

```
.
├── .here                                  # project-root sentinel for here::here()
├── R/
│   └── plot_fig5.R                        # plotting code  ->  output/fig5_ABC.png
├── data/
│   ├── simulated_data_frequency.xlsx      # plotting input data
│   ├── simulated_data_duration.xlsx       # plotting input data
│   ├── simulated_data_severity.xlsx       # plotting input data
│   └── simulated_base_map.geojson         # synthetic example geometries
├── output/
│   └── fig5_ABC.png                       # Figure 5, 600 dpi
├── renv.lock                              # package versions (R 4.6.0 + 57 packages)
├── sessionInfo.txt                        # full session info of the reference run
└── README.md                              # this file
```

## How to run

```r
# 1. Start R in this folder (or setwd() here); here::here() resolves all paths.
# 2. Produce the figure
source(here::here("R", "plot_fig5.R"))
```

Run order: a single script, no preprocessing step and no analysis step.
`set.seed(20260501)` is set at the very top of the script before any
work that could involve random number generation; plotting itself is
deterministic. No absolute paths are used anywhere - all paths are
relative via `here::here()` (root = the folder containing `.here`).

## Input data layout

Each workbook (`simulated_data_<metric>.xlsx`) has one sheet named
`slope`:

| Column | Content |
|---|---|
| `city` | synthetic unit code (C001 ... C079) |
| `slope_historical` | slope value drawn in the Historical column |
| `slope_ssp126` | slope value drawn in the SSP1-2.6 column |

`simulated_base_map.geojson` is a GeoJSON FeatureCollection whose
features carry a `layer` attribute:

| Layer | Content |
|---|---|
| `city` | polygons of the coded units (main map and inset map) |
| `main_boundary` | outline line drawn on the main map and the inset |
| `region_border` | thick internal lines on the main map |
| `inset_line` | short line segments shown in the inset map |

Geometries are stored in WGS84 and transformed by the script to the
Albers equal-area CRS used by `coord_sf()`.

## Simulated-data statement (important)

All values in `data/` are randomly simulated placeholders with
**no scientific meaning**, and the geometries are synthetic shapes with
coded unit names. They do **not** represent real administrative
boundaries, coastlines or any real geographic area, and they must not be
interpreted as such. The files only demonstrate that the code runs
end-to-end. Replace the values with the real data while keeping the file
names, sheet name, column names and layer names unchanged, and
`R/plot_fig5.R` reproduces the published figure without modification.
The data-generation script is intentionally not included in this package.

## Dependencies & versions

`renv.lock` records R 4.6.0 and the exact package versions of the
reference run (57 packages, including all recursive dependencies). To
reproduce the environment:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")
```

The lockfile was assembled from the version-pinned reference environment
and the DESCRIPTION metadata of the packages installed on the reference
machine; every version string is taken verbatim from an installed package.

`sessionInfo.txt` holds the full session details (R version, platform,
locale, attached packages and loaded namespaces). Key packages:
ggplot2 4.0.3, sf 1.1.3, ggspatial 1.1.11, cowplot 1.2.0,
patchwork 1.3.2, dplyr 1.2.1, openxlsx 4.2.8.1, here 1.0.2,
scales 1.4.0, rlang 1.2.0.

## Code -> figure mapping

| Code section | Produces |
|---|---|
| Section 1 | reads the three workbooks and the example geometries |
| Section 2 | per-metric stepped fill scales and the diverging blue/pink palette |
| Section 3 | the 6 map panels: main map + inset map, scale bar, north arrow |
| Section 4 | one dedicated legend per row (Frequency / Duration / Severity) |
| Section 5 | assembles the 3 x 2 layout with row labels and column titles |
| Section 6 | writes `output/fig5_ABC.png` (22 x 33 in, 600 dpi) |

The 6 panels produced by the Section 3 loop (in plotting order) are:
Frequency / Historical, Frequency / SSP1-2.6, Duration / Historical,
Duration / SSP1-2.6, Severity / Historical, Severity / SSP1-2.6.
`output/fig5_ABC.png` is the only figure file; its name follows the
naming convention used by the other figure packages.
