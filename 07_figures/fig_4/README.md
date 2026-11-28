# Figure 4 — Code Package

National population exposure to compound dry-hot weather (CDHW), **Total
population caliber**, 1 x 3 panel time series (Frequency / Duration /
Severity), 1990-2100.

All file contents (code, comments, README, figure text) are in English.
Package layout follows the same convention as the fig_1 package.

## 1. Directory structure

```
fig_4/
├── .here                        # empty marker file; makes here::here() resolve to this root
├── README.md                    # this file
├── renv.lock                    # dependency lockfile (R 4.6.0, 32 CRAN packages)
├── sessionInfo.txt              # full session information of the validation run
├── data/
│   └── fig4_input_exposure.xlsx # plotting input data (simulated example data)
├── R/
│   └── plot_fig4.R              # plotting script (produces the figure)
└── output/                      # created by the script; holds the output
    └── fig_4.png                # combined a-c figure, 600 dpi
```

## 2. Run order

Only one script is required:

1. Open the `fig_4/` folder in RStudio (the `.here` marker makes
   `here::here()` resolve to this root), or set the R working directory to
   `fig_4/`.
2. Run `source(here::here("R", "plot_fig4.R"))`.

Run time is under one minute. The output is written to `output/`.

## 3. Code-to-figure mapping

`R/plot_fig4.R` produces **one figure** — the 1 x 3 panel series plot
(`output/fig_4.png`):

| Panel | Indicator         | y-axis unit                  |
|-------|-------------------|------------------------------|
| (a)   | Frequency exposure| million person-events        |
| (b)   | Duration exposure | million person-days          |
| (c)   | Severity exposure | million person-severity units|

Each panel shows annual national totals for the Historical period (1990-2022)
and three SSP scenarios (2023-2100), with a dashed separator at 2022.5,
"Historical" / "Projected" labels inside the top edge, a shared legend at the
bottom, and the row label "Total" rotated 90 degrees outside the right edge of
the last panel.

The script performs **plotting only** — no statistical analysis, no trend
estimation, and no additional output files. PNG is the only output format.

## 4. Input data

`data/fig4_input_exposure.xlsx` contains three sheets (`frequency`,
`duration`, `severity`), each with the same three columns:

| Column   | Type    | Description                                              |
|----------|---------|----------------------------------------------------------|
| `period` | text    | `historical`, `ssp126`, `ssp245`, or `ssp585`             |
| `year`   | integer | calendar year (1990-2022 historical; 2023-2100 scenarios)|
| `exp_mln`| numeric | national total exposure, million units per year           |

**These are simulated example values** (smooth growth curves with seeded
interannual variability) provided so that the code runs out of the box; they
are not observational or model data. Replace the workbook with the real data
(same sheet names and columns) to reproduce the published figure.

## 5. Random seed

The plotting script uses **no random number generation**. `set.seed(42)` is
nonetheless placed at the top of the script as a reproducibility convention.
The example data in the workbook were generated with random seed 42 (the
generation code is not part of this package).

## 6. Dependencies and versions

- R 4.6.0 (2026-04-24 ucrt), Windows x64.
- CRAN packages: `here` 1.0.2, `readxl` 1.5.0, `ggplot2` 4.0.3,
  `patchwork` 1.3.2 (`grid` ships with base R). Full recursive dependency
  list (32 packages) is pinned in `renv.lock`.
- To restore the exact dependency versions:

```r
install.packages("renv")   # skip if already installed
renv::restore(lockfile = "renv.lock")
```

- `sessionInfo.txt` records the complete session of the validation run that
  produced `output/fig_4.png`. Minor version differences in ggplot2 can
  subtly change spacing/fonts; restoring from `renv.lock` is recommended.

## 7. Notes

- All paths inside the R script are relative (`here::here()`); no absolute
  paths are hardcoded.
- The figure has no embedded caption; the caption belongs to the manuscript.
