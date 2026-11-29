# data/example/ - Example subset

This subset lets a reader run steps 02-06 without downloading any raw input
and with minimal computation.

## Contents

A real (not simulated) subset of the city-by-day series from **BCC-CSM2-MR**,
one of the 10 main GCMs, historical period 1980-2014, for **three cities**:

- Beijing (municipality), Guangzhou, Chengdu (inland city).
  All three have regular, non-truncated names.
- `pr_BCC-CSM2-MR_sample.csv` - columns: `name`, `date`, `precipitation_mm_day`
- `tasmax_BCC-CSM2-MR_sample.csv` - columns: `name`, `date`, `tasmax_celsius`
- Each file has 38,325 rows (35 years x 3 cities); UTF-8 encoded.

City names are stored verbatim in Chinese because they are the join keys
against `data/shapefile/city_merge1.shp` and all population tables; all
other labels, comments and console output are in English.

The subset is for demonstrating that the code runs; it is not intended to
reproduce the numerical results reported in the manuscript.

## How to run

### Build the step-02 inputs

The two example CSVs already hold the full 1980-2014 daily series for three
cities. Step 01 writes one RDS per year; joining them into the two series
consumed by step 02 is a basic concatenation, shown here inline:

```r
for (v in c("pr", "tasmax")) {
  f <- sprintf("data/example/%s_BCC-CSM2-MR_sample.csv", v)
  d <- read.csv(f, fileEncoding = "UTF-8")
  d$date <- as.character(as.Date(d$date))
  col <- if (v == "pr") "precipitation_mm_day" else "tasmax_celsius"
  out <- file.path("output", "extracted_rds", "BCC-CSM2-MR")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  saveRDS(d[, c("name", "date", col)],
          file.path(out, sprintf("historical_%s_1980_2014.rds", v)))
}
```

Step 02 also reads `$CDHW_RAW_ROOT/extracted_rds/<GCM>/` when these local
files are absent (the layout of the full production run).

```bash
Rscript 02_heatwave/HW_historical.R BCC-CSM2-MR
#   sc-PDSI: prepare the input files per city following the official manual,
#   run sc-pdsi.exe from the command line in each city directory
#   (download link in 03_scpdsi/README_scpdsi.md)
Rscript 04_cdhw/CDHW_merge.R BCC-CSM2-MR
Rscript 04_cdhw/CDHW_metrics.R BCC-CSM2-MR
Rscript 05_population_urbanization/pop_exposure.R
Rscript 06_decomposition_gini/factor_separation_gini.R
```

Steps 05 and 06 use the analysis-ready tables shipped in `data/processed/`
(366 cities), not the three-city example subset. Step 5c reads
`GlobPOP_China_city_366_1990_2022.csv` directly. The single-year
`globpop_city_extract.R` example is not needed to reproduce step 5 results.

## Verification record

Executed with R 4.6.0 (Windows), November 2026. All six step-06 output
tables were verified to close to numerical precision. Its 1995-2014
baseline is read from the shipped 10-model-mean historical tables, as in
the manuscript; see the baseline note in `README.md`.
The 01-02 chain was exercised with the inline concatenation above, with the
external `$CDHW_RAW_ROOT` copies disabled so that step 02 had to consume the
locally built series.

- Step 01 (synthetic netCDF files, not study data): a 366-day standard
  calendar and a 365-day noleap file both extracted successfully (375 city
  polygons); a two-year file correctly stops with the single-year guard.
  A synthetic 0-360 longitude file triggered the defensive rotate branch
  and extracted correctly (137,250 rows, 0 NA); the guard is kept because
  the longitude convention of an input file is not known in advance.
- Step 01/02: the two example CSVs (38,325 rows, 3 cities, 1980-2014) were
  joined inline into the two series and read successfully by step 02.
- Step 02: 3 cities, 494 flagged heatwave days.
- Step 03: input files for city codes 110000, 440100, 510100 were written
  during verification (their generator script is not part of this core-code
  release; readers prepare them per `03_scpdsi/README_scpdsi.md`);
  the external program (`-m`) ran successfully in all three.
- Step 04: merge completed (99.08% of rows with PDSI); the three metric
  tables contain 3 cities x 35 year columns, with total frequency 26 events,
  total duration 204 days and total severity 720.84. These values are
  unchanged from the earlier verification run, confirming that removing
  non-analysis rows from the threshold table did not affect results.
- Step 05: 15 exposure tables written (ERA5 historical, 10-model-mean
  historical and three SSPs), all with exactly 366 cities, zero NA cells,
  non-negative exposure values and English region labels.
- Step 06: 366 cities, maximum decomposition residuals 7.63e-06 / 7.63e-06 /
  7.63e-06 for the two-factor national, three-factor national and regional
  decompositions (numerical noise; the decomposition closes; <= 1e-12 of the
  corresponding dE). Regional decomposition sums the city-level terms; the
  absolute-exposure Gini uses the period mean of annual exposure products.
