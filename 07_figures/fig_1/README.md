# Figure 1 (A–F) — Reproducible plotting package

Figure 1 of the manuscript: historical–future time series of
compound drought–heatwave (CDHW) frequency, duration and severity
averaged over Chinese cities. One input → one output:
`R/plot_fig1.R` reads the three Excel workbooks in `data/` and
writes a single 6-panel figure to `output/fig1_ABCDEF.png`.

- **A / B / C** (left column): national area-weighted ensemble time
  series — frequency / duration / severity. Black line: ERA5-Land
  (1980–2022); coloured lines: 10-GCM ensemble means under SSP1-2.6 /
  SSP2-4.5 / SSP5-8.5 (2023–2100); shading: inter-model IQR.
- **D / E / F** (right column): areal-threshold exceedance series —
  the value exceeded over 20% / 40% / 60% / 80% of the total
  (area-weighted) territory, future part from the SSP5-8.5 10-GCM
  ensemble mean; 7-year centered moving average computed separately
  within each data-source segment (no window crosses 2022/2023).

## Directory structure

```
.
├── .here                                  # project-root sentinel for here::here()
├── R/
│   └── plot_fig1.R                        # plotting code  ->  output/fig1_ABCDEF.png
├── data/
│   ├── simulated_data_frequency.xlsx      # plotting input data
│   ├── simulated_data_duration.xlsx       # plotting input data
│   └── simulated_data_severity.xlsx       # plotting input data
├── output/
│   └── fig1_ABCDEF.png                    # Figure 1 (A-F), 600 dpi
├── renv.lock                              # package versions (R 4.6.0)
├── sessionInfo.txt                        # full session info of the reference run
├── figure_caption.txt                     # English caption for Figure 1
└── README.md                              # this file
```

## How to run

```r
# 1. Start R in this folder (or setwd() here); here::here() resolves all paths.
# 2. Produce the figure
source(here::here("R", "plot_fig1.R"))
```

No absolute paths are used anywhere; all paths are relative via
`here::here()` (root = the folder containing `.here`).

## Input data layout

Each workbook (`simulated_data_<metric>.xlsx`) has three sheets:

| Sheet | Content |
|---|---|
| `city_areas` | `city`, `area_km2` (Albers equal-area areas) |
| `ERA5_1980_2022` | one row per city, one column per year 1980–2022 |
| `GCM_2023_2100` | `city`, `model`, `scenario` + one column per year 2023–2100 (10 GCMs × 3 scenarios) |

- `model`: ACCESS-CM2, ACCESS-ESM1-5, BCC-CSM2-MR, CanESM5, EC-Earth3,
  EC-Earth3-Veg-LR, MIROC6, MPI-ESM1-2-HR, MPI-ESM1-2-LR, MRI-ESM2-0
- `scenario`: ssp126 / ssp245 / ssp585

Both the A–C and the D–F panels are computed from these three sheets:
A–C aggregate per GCM first, then across models; D–F average the 10
GCMs per city first (equivalent to the 10MME ensemble-average files of
the original analysis) and then compute the areal thresholds.

## Simulated-data statement (important)

All values in `data/` are randomly simulated placeholders with
**no scientific meaning**; they only demonstrate that the code runs
end-to-end. Replace the values with the real data (keep sheet names
and column layout unchanged) and `R/plot_fig1.R` reproduces the
published figure without any modification.

## Dependencies & versions

`renv.lock` records R 4.6.0 and the exact package versions used for
the reference run. To reproduce the environment:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")   # installs the pinned versions
```

Alternatively, see `sessionInfo.txt` for the full session details
(R version, platform, locale, attached packages). Key packages:
ggplot2 4.0.3, dplyr 1.2.1, tidyr 1.3.2, patchwork 1.3.2,
openxlsx 4.2.8.1, zoo 1.9-1, here 1.0.2.

## Code → figure mapping

| Code | Produces |
|---|---|
| `R/plot_fig1.R` | `output/fig1_ABCDEF.png` — the whole of Figure 1: panels A/B/C (frequency / duration / severity ensemble time series) and D/E/F (20/40/60/80% areal-threshold exceedance series) |
