# Figure 2 — Reproducible plotting package

Figure 2 of the manuscript: boxplots of the changes (Delta) in compound
drought–heatwave (CDHW) frequency, duration and severity relative to the
1980–2014 historical baseline, by region, under three SSP scenarios
(SSP1-2.6 / SSP2-4.5 / SSP5-8.5) and three future periods
(2041–2060 / 2061–2080 / 2081–2100).

Each panel shows 9 boxes (3 scenarios × 3 periods); the black diamond is the
region-level area-weighted mean change. In each scenario the three shades run
light → dark with increasing distance in time.

**Scope note.** The full figure contains 18 regional panels. For this
provided code package the input data cover only **3 illustrative regions**
(placeholder codes "Region A/B/C"), so the figure shows 9 panels (3 × 3).
The script is fully data-driven: adding more regions to the input workbooks
automatically extends the figure, with no code changes.

One input → one output: `R/plot_fig2.R` reads the two Excel workbooks in
`data/` and writes the combined figure to `output/`.

## Directory structure

```
.
├── .here                                  # project-root sentinel for here::here()
├── R/
│   └── plot_fig2.R                        # plotting code -> output/fig_2.png
├── data/
│   ├── simulated_historical.xlsx          # plotting input data (see below)
│   └── simulated_future.xlsx              # plotting input data (see below)
├── output/
│   └── fig_2.png                          # Figure 2, 600 dpi
├── renv.lock                              # package versions (R 4.6.0 + 45 packages)
├── sessionInfo.txt                        # full session info of the reference run
├── figure_caption.txt                     # English caption for Figure 2
└── README.md                              # this file
```

## How to run

```r
# Option 1 (recommended): run the script file from any working directory
source("<package-root>/R/plot_fig2.R")     # or: Rscript R/plot_fig2.R

# Option 2: paste the code line-by-line into the console
#   - either set the working directory to the package root first
#     (the folder containing .here), or
#   - set the `package_root` variable at the top of the script to the
#     package root path, e.g. package_root <- "C:/path/to/fig_2"
```

The package root is located automatically: from the `--file` argument when
run with `Rscript`, or from the `source()` call when sourced, in both cases
regardless of the current working directory. If the code is pasted into a
console, the script location cannot be recovered, so the working directory
must be the package root (or `package_root` must be set); otherwise the
script stops with an explicit error.

All paths are relative via `here::here()`; no absolute paths are used
anywhere.

## Input data layout

All inputs are post-MME city-level annual series (already averaged over the
10-GCM multi-model ensemble), consolidated into two Excel workbooks:

**`simulated_historical.xlsx`** (4 sheets)

| Sheet | Content |
|---|---|
| `city_areas` | `city`, `group` (region code), `area_km2` (Albers equal-area areas) |
| `frequency` | one row per city, one column per year 1980–2014 (MME annual series) |
| `duration` | same layout |
| `severity` | same layout |

**`simulated_future.xlsx`** (9 sheets = 3 scenarios × 3 features)

| Sheet | Content |
|---|---|
| `ssp126_frequency`, `ssp126_duration`, `ssp126_severity` | one row per city, one column per year 2023–2100 (`X2023`…`X2100`), 10-GCM MME average under SSP1-2.6 |
| `ssp245_frequency`, `ssp245_duration`, `ssp245_severity` | same layout under SSP2-4.5 |
| `ssp585_frequency`, `ssp585_duration`, `ssp585_severity` | same layout under SSP5-8.5 |

Every city/year cell is filled (2023–2040 values are read but excluded from
the statistics, which use 2041–2100 only, matching the figure).

## Simulated-data statement (important)

All values in `data/` are randomly simulated placeholders with **no
scientific meaning**; they only demonstrate that the code runs end-to-end.
Replace the values with the real data (keep sheet names and column layout
unchanged) and `R/plot_fig2.R` reproduces the published figure without any
modification. The simulated data were generated once with random seed 2026
and are shipped as fixed files; the generation code is not part of this
package.

## Random seed

The plotting script contains no stochastic step (no sampling, no bootstrap).
A `set.seed(2026)` is kept at the top of `R/plot_fig2.R` as a
reproducibility convention; reruns of the script are deterministic.

## Dependencies & versions

`renv.lock` records R 4.6.0 and the exact package versions used for the
reference run. To reproduce the environment:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")   # installs the pinned versions
```

Alternatively, see `sessionInfo.txt` for the full session details (R version,
platform, locale, attached packages). Key packages: ggplot2 4.0.3, dplyr
1.2.1, tidyr 1.3.2, readxl 1.5.0, patchwork 1.3.2, scales 1.4.0, here 1.0.2.

Note: the original analysis derived city areas from a GeoJSON file via the
`sf` package; in this package the areas are provided directly in the
`city_areas` sheet, so `sf` and the spatial data file are not required.

## Code → figure mapping

| Code section in `R/plot_fig2.R` | Produces |
|---|---|
| §2 Read input data | loads both workbooks into long format |
| §3 Period means and area weights | period means per city; within-region area weights |
| §4 Area-weighted changes | city-level Delta vs. 1980–2014 baseline; 3-sigma outlier removal; region-weighted mean (diamonds) |
| §5–6 Plot parameters / one-feature panel | one boxplot panel: 9 boxes, median lines, weighted diamond, zero line |
| §7 One region = one column | 3 stacked panels (frequency / duration / severity) per region |
| §8 Assemble the final figure | `output/fig_2.png` — 3 region columns × 3 feature rows, shared legend at the bottom |
