# Figure 7 — Reproducible plotting package

Figure 7 of the manuscript: bubble chart of the relative change in
`G_abs` (population-weighted Gini of absolute population exposure to
compound drought-heatwave, CDHW, events) versus the relative change in
total population exposure, under **SSP1-2.6** (the first row of the
full 3 x 3 scenario-by-window layout). One input -> one output:
`R/plot_fig7.R` reads the Excel workbook in `data/` and writes a
single figure to `output/fig7_a.png`.

The figure is a single row of three square panels
(columns = future windows: 2041-2060, 2061-2080, 2081-2100; row label
"SSP1-2.6" on the right, rotated 90 degrees clockwise). Each bubble is
one region (coded R1-R6); bubble colour = region code, bubble size =
exposure metric (frequency / duration / severity). The x-axis
(relative change in total population exposure, %) is shared across
panels.

## Directory structure

```
.
├── .here                                  # project-root sentinel for here::here()
├── R/
│   └── plot_fig7.R                        # plotting code -> output/fig7_a.png
├── data/
│   └── fig7_input_data.xlsx               # plotting input data (2 sheets)
├── output/
│   └── fig7_a.png                         # Figure 7 (SSP1-2.6 row, G_abs), 300 dpi
├── renv.lock                              # package versions (R 4.6.0 + 33 packages)
├── sessionInfo.txt                        # full session info of the reference run
└── README.md                              # this file
```

## How to run

```r
# 1. Start R in this folder (or setwd() here); here::here() resolves all paths.
# 2. Produce the figure
source(here::here("R", "plot_fig7.R"))
```

No absolute paths are used anywhere; all paths are relative via
`here::here()` (root = the folder containing `.here`).

## Input data layout

One workbook, `data/fig7_input_data.xlsx`, with two sheets
(one row per region x metric x scenario x window):

| Sheet | Columns |
|---|---|
| `gini_change` | `region`, `metric`, `scen`, `window`, `dG_Etot`, `G0_Etot`, `dG_H`, `G0_H`, `dG_Hw`, `G0_Hw` |
| `exposure_change` | `region`, `metric`, `scen`, `window`, `dR` |

- `region`: R1-R6 (region codes)
- `metric`: frequency / duration / severity
- `scen`: ssp126 (this package reproduces the SSP1-2.6 row only)
- `window`: P1 = 2041-2060, P2 = 2061-2080, P3 = 2081-2100
- `dR`: relative change in total population exposure (%)
- `dG_x`, `G0_x`: absolute and baseline Gini coefficient, where
  `x = Etot` (G_abs; plotted here), `H` (G_city), `Hw` (G_pop); the
  y-axis value is computed inside the script as
  `dG_Etot / G0_Etot * 100` (%). The `dG_H / G0_H` and `dG_Hw / G0_Hw`
  columns are kept in the workbook for completeness but are not used
  by this script.

## Simulated-data statement (important)

All values in `data/` are randomly simulated placeholders with
**no scientific meaning**; they only demonstrate that the code runs
end-to-end. Replace the values with the real data (keep sheet names
and column layout unchanged) and `R/plot_fig7.R` reproduces the
published figure without any modification.

## Randomness statement

The plotting script itself involves no random sampling, so no
`set.seed()` call is needed. The simulated input values were generated
once and are fixed in the workbook.

## Dependencies & versions

`renv.lock` records R 4.6.0 and the exact package versions used for
the reference run. To reproduce the environment:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")   # installs the pinned versions
```

Alternatively, see `sessionInfo.txt` for the full session details
(R version, platform, locale, attached packages). Key packages:
ggplot2 4.0.3, dplyr 1.2.1, scales 1.4.0, openxlsx 4.2.8.1, here 1.0.2.

## Code -> figure mapping

| Code | Produces |
|---|---|
| `R/plot_fig7.R`, function `make_fig("relG_Etot", ...)` | `output/fig7_a.png` — the whole of Figure 7 (SSP1-2.6 row, G_abs) |
