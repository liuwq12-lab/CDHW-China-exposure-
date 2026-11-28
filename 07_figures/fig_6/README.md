# Figure 6 — Reproducible plotting package

Figure 6 of the manuscript: waterfall decomposition of the change in
population exposure to compound drought-heatwave (CDHW) events under
SSP1-2.6, relative to the 1995-2014 baseline. One input -> one output:
`R/plot_fig6.R` reads the three Excel workbooks in `data/` and writes
a single one-row figure (Frequency / Duration / Severity) to
`output/fig6_SSP126.png`.

## Directory structure

```
.
├── .here                                  # project-root sentinel for here::here()
├── R/
│   └── plot_fig6.R                        # plotting code  ->  output/fig6_SSP126.png
├── data/
│   ├── simulated_data_frequency.xlsx      # plotting input data (sheet "ssp126")
│   ├── simulated_data_duration.xlsx       # plotting input data (sheet "ssp126")
│   └── simulated_data_severity.xlsx       # plotting input data (sheet "ssp126")
├── output/
│   └── fig6_SSP126.png                    # Figure 6 (SSP1-2.6 row), 600 dpi
├── renv.lock                              # package versions (R 4.6.0 + 35 packages)
├── sessionInfo.txt                        # full session info of the reference run
└── README.md                              # this file
```

## How to run

```r
# 1. Start R in this folder (or setwd() here); here::here() resolves all paths.
# 2. Produce the figure
source(here::here("R", "plot_fig6.R"))
```

No absolute paths are used anywhere; all paths are relative via
`here::here()` (root = the folder containing `.here`).

## Input data layout

Each workbook (`simulated_data_<metric>.xlsx`) has one sheet, `ssp126`,
with one row per future period and the following columns:

| Column | Content |
|---|---|
| `scenario` | `ssp126` |
| `window` | future period: `P1` (2041-2060), `P2` (2061-2080), `P3` (2081-2100) |
| `E0` | baseline (1995-2014) population exposure, raw person units |
| `E1` | end-of-period total exposure, raw person units |
| `pop`, `clim`, `urb` | additive contributions of population, climate, urbanization |
| `clim_pop`, `pop_urb`, `clim_urb`, `clim_pop_urb` | additive interaction contributions |

Additivity holds by construction: `E1 = E0 + pop + clim + urb +
clim_pop + pop_urb + clim_urb + clim_pop_urb` within each period.
Values are rescaled to millions by the script.

## Simulated-data statement (important)

All values in `data/` are randomly simulated placeholders with
**no scientific meaning**; they only demonstrate that the code runs
end-to-end. Replace the values with the real data (keep the sheet
name and column layout unchanged) and `R/plot_fig6.R` reproduces the
published figure without any modification.

## Random seed

The plotting script involves no random sampling, so no `set.seed()`
is required. The input data files are fixed.

## Dependencies & versions

`renv.lock` records R 4.6.0 and the exact package versions used for
the reference run. To reproduce the environment:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")   # installs the pinned versions
```

Alternatively, see `sessionInfo.txt` for the full session details
(R version, platform, locale, attached packages). Key packages:
ggplot2 4.0.3, dplyr 1.2.1, patchwork 1.3.2, openxlsx 4.2.8.1,
here 1.0.2.

## Code -> figure mapping

| Code | Produces |
|---|---|
| `R/plot_fig6.R` | `output/fig6_SSP126.png` — the whole of Figure 6: Frequency / Duration / Severity panels under SSP1-2.6 |
