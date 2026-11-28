# Figure 3 - Onset Trend Map (Schematic Example, SSP126 Panel)

Reproducible plotting package for Figure 3: spatial distribution of
ensemble-median trends in the onset timing of compound drought-heatwave
(CDHW) events. This is a **schematic demo** that reproduces the plotting
workflow with **simulated, code-named data** (cities C001-C100; regions
R1-R6). No real source data files are required.

The full manuscript figure contains three panels (SSP126 / SSP245 /
SSP585). This package draws the **SSP126 panel only**, as a working
example; the same code block can be repeated for the other two scenarios
with an identical colour scale.

## 1. Directory structure

```
fig_3/
|-- plot_fig3.R              # main plotting script (the only code to run)
|-- README.md                # this file
|-- renv.lock                # locked package versions (direct dependencies)
|-- sessionInfo.txt          # full sessionInfo() of the verified run
|-- data/
|   |-- data_city_trend.xlsx # sheet "city_trend": ensemble trend table
|   `-- data_map_geometry.xlsx
|       |-- sheet "city_polygons":   city polygon vertices
|       `-- sheet "region_borders":  region boundary line vertices
`-- output/
    `-- fig_3.png            # generated figure (created by the script)
```

## 2. How to run

```r
# open an R session in the "fig_3" folder (project root), then:
source("plot_fig3.R")
```

The script resolves all paths with `here::here()`, so it can also be
run via `Rscript plot_fig3.R` from the project root. Output is written
to `output/fig_3.png` (12 x 11 inches, 600 dpi, white background).

Optionally restore the locked environment first:

```r
install.packages("renv")
renv::restore(lockfile = "renv.lock")
```

`renv.lock` lists the eight packages directly loaded by the script; the
complete dependency set of the verified run (including transitive
dependencies and their versions) is documented in `sessionInfo.txt`.

## 3. Input data files

### data_city_trend.xlsx (sheet: city_trend)

One row per city x scenario. This is the *final ensemble output* of the
upstream trend analysis; trend estimation is intentionally NOT repeated
in the plotting script.

| column        | meaning                                                          |
|---------------|------------------------------------------------------------------|
| city          | city code (C001-C100, simulated; polygon join key)               |
| group         | analysis-region code (R1-R6)                                     |
| scenario      | SSP126 / SSP245 / SSP585                                         |
| decadal_slope | ensemble-median trend, days per decade (NA = no valid estimate)  |
| n_valid       | number of GCMs contributing a valid trend                        |
| n_pos         | number of GCMs with a positive slope (later onset)               |
| n_neg         | number of GCMs with a negative slope (earlier onset)             |
| hatch_flag    | TRUE if the direction-agreement criterion is met                  |

### data_map_geometry.xlsx

- sheet `city_polygons`: columns `city`, `vertex_id` (1 = first vertex;
  rings are re-closed by the script), `x`, `y`. Coordinates are metric,
  in a Lambert Azimuthal Equal-Area projection
  (`+proj=laea +lat_0=40 +lon_0=104`), so hatch spacing is in metres.
- sheet `region_borders`: columns `line_id`, `vertex_id`, `x`, `y`
  (polyline vertices for the region boundary layer).

## 4. Which code draws what

`plot_fig3.R` is organised in numbered blocks:

| block | content                                                                   |
|-------|---------------------------------------------------------------------------|
| 0     | relative paths via `here::here()`                                          |
| 1     | read Excel inputs; rebuild `sf` polygons/lines from vertex tables          |
| 2     | symmetric non-equidistant diverging colour scale (breaks -12/-8/-4/-2/-1/0/1/2/4/8/12; purple = earlier onset, green = later onset; open ends) |
| 3     | direction-agreement hatching: one family of parallel 45-degree lines with uniform spacing, clipped to the union of `hatch_flag == TRUE` cities |
| 4     | SSP126 map: city fill layer + hatch layer + region borders + scale bar + north arrow; NA cities shown in grey (grey85) |
| 5     | `ggsave()` -> `output/fig_3.png`                                           |

## 5. Reproducibility notes

- Random seed: the script itself has no stochastic steps; `set.seed(42)`
  is set at the top as a safeguard.
- Locale: the script calls `Sys.setlocale("LC_ALL", ".UTF-8")` (wrapped
  in `try()`) so that non-ASCII project paths work on Windows.
- Versions: see `renv.lock` (direct dependencies) and `sessionInfo.txt`
  (verified run, R 4.6.0, Windows 11 x64).
- To extend to the full three-panel figure: loop block 4 over the three
  scenarios, combine the panels with patchwork/cowplot, extract the
  shared legend once, and use one identical colour scale for all panels.
