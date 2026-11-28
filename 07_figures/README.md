# Figure generation scripts (07_figures/)

This directory contains the plotting code for all seven figures of the
manuscript. Each `fig_N/` is a self-contained R package:

```
fig_N/
  .here                 project-root sentinel for here::here()
  R/plot_figN.R         plotting script
  data/                 input workbooks (see "Example inputs" below)
  README.md             figure description, input schema, how to run
  renv.lock             locked R package versions
  sessionInfo.txt       R session information for the reference run
  figure_caption.txt    figure caption (fig_1 only)
```

## Example inputs are simulated

The workbooks in each `data/` folder are **randomly simulated placeholders**.
They are shipped so that every script runs end-to-end out of the box and so
that the expected sheet / column layout is unambiguous. They are **not** the
values used to draw the published figures. Each figure's `README.md` documents
the exact sheet names, columns and units; replacing the example values with
the real data in the same layout reproduces the published figure without any
change to the script. The analysis-ready derived tables of this study are in
`data/processed/` at the repository root.

Two figures are reduced in scope in this example package (both are disclosed
in their own READMEs): fig_2 covers 3 illustrative regions out of the 18 in
the full figure, and fig_3 is a schematic SSP1-2.6-only panel. Both scripts
are data-driven and extend automatically when the full input tables are
supplied.

## Running

From each `fig_N/` directory (R 4.6.0; see `sessionInfo.txt` / `renv.lock`):

```bash
Rscript R/plot_figN.R
```

All paths are resolved relative to the `.here` sentinel, so no absolute path
needs to be edited. Output PNGs are written to `fig_N/output/`; that directory
is created by the scripts and is excluded from the repository by
`.gitignore`, so the example PNGs are not shipped.

| Directory | Figure |
|---|---|
| `fig_1/` | Historical-future CDHW time series, 6 panels (A-F) |
| `fig_2/` | Regional boxplots of changes in CDHW characteristics |
| `fig_3/` | Spatial distribution of onset-timing trends |
| `fig_4/` | Historical-future national population-exposure time series |
| `fig_5/` | Spatial maps of population-exposure change (OLS slope) |
| `fig_6/` | Waterfall decomposition of exposure change |
| `fig_7/` | Bubble chart of Gini change versus exposure change |

The figure scripts are plotting-only: upstream analysis (trend estimation,
ensemble aggregation, decomposition, Gini) is implemented in steps 01-06 of
this repository. Package version information for the plotting environment is
in each `renv.lock` / `sessionInfo.txt` and in `config/R_package_versions.csv`.
