# Code and processed data for "Climate change reshapes inequality in exposure to compound drought-heatwave events across Chinese cities"

> This repository contains the **analysis and figure-generation scripts** of
> the study and the **analysis-ready derived tables** needed to reproduce the
> reported exposure, decomposition and inequality results. Scope and boundaries
> of the shipped code are stated explicitly in "Scope of the shipped code" below.

## Overview

The study identifies compound drought-heatwave (CDHW) events for 366
Chinese cities over 1980-2100, quantifies three event metrics
(frequency, duration, severity), estimates population exposure and its
inter-city Gini inequality, and decomposes the climate, population and
urbanisation drivers with factor separation (Stein & Alpert 1993).

Analysis chain (script directories in brackets):

```
NEX-GDDP-CMIP6 netCDF (pr / tasmax), one file per year
  -> area-weighted extraction to cities            [01_data_extraction/extract_nc_to_city.R]
  -> heatwave detection (warm-season 95th pct,
     >= 3 days, gaps <= 4 days bridged)           [02_heatwave]
  -> sc-PDSI from the external program (inputs prepared by the
     reader per the official manual)               [03_scpdsi]
  -> weekly sc-PDSI x HW merged into CDHW         [04_cdhw/CDHW_merge.R]
  -> three metrics (ERA5 fixed thresholds)        [04_cdhw/CDHW_metrics.R]
  -> city population (single-year example)        [05_population_urbanization/globpop_city_extract.R]
  -> exposure E = P x metric                      [05_population_urbanization/pop_exposure.R]
  -> factor separation + Gini coefficients        [06_decomposition_gini]
  -> all seven manuscript figures                 [07_figures/fig_1 .. fig_7]
```

## Scope of the shipped code

The repository is a **core-code release**, not a one-command rebuild of every
intermediate product. The boundaries are:

| Stage | What is shipped |
|---|---|
| Historical GCM chain (1980-2014) | Executable scripts 01-04. Step 01 extracts one netCDF file at a time (NEX-GDDP-CMIP6 stores one year per file); readers join the yearly files into the two series consumed by step 02 (a basic concatenation, shown inline in `data/example/README.md`). Step 03 documents the external sc-PDSI program; the program's input files are prepared by the reader per the official manual. |
| Future projections (2023-2100) | The **10-model-mean metric tables** are shipped in `data/processed/10MME/`. Per-GCM future extraction and metric calculation are **not** scripted here: they require the complete SSP downloads (10 GCMs x 3 scenarios) and use the same 02-04 logic with a different input window. `04_cdhw/CDHW_metrics.R` is parameterised for the 1980-2014 historical window and is not a future-run script. |
| Historical results | The fixed thresholds, the three ERA5 metric tables (1980-2022) and the three 10-model-mean historical tables (1980-2014) are shipped as derived tables. ERA5-Land raw fields are not redistributed. |
| Population / urbanisation | Historical and SSP population and urbanisation-rate tables are shipped as derived CSVs. `globpop_city_extract.R` illustrates the area-weighted extraction from public grids for a single year; the 1990 column of the historical table was derived separately (see step 5 below). |
| Steps 05-06 | Fully reproducible from the shipped derived tables without any raw download. |
| Figure generation | All seven figure scripts are in `07_figures/`. They are plotting-only and ship with **simulated example inputs** so each runs out of the box. These simulated workbooks demonstrate the plotting layout only; they are kept separate from the analysis-ready tables in `data/processed/`. |

Analyses not included in this release (performed in the source workflow but
outside the scope of this code package): the IPF reconstruction of
group-specific populations, the per-GCM spread comparison behind the
three-Gini robustness figures, the onset-date trend analysis, the warm-season
sensitivity runs, and the full Table S5 diagnostic battery. The core chain
(extraction -> CDHW metrics -> exposure -> decomposition -> Gini -> figures)
is covered as described above.

Steps 05-06 therefore reproduce the exposure, driver-decomposition and Gini
results **directly from the shipped derived inputs**. Step 02-04 can be
exercised end-to-end on the small three-city example in `data/example/`.

## Repository structure

```
config/              All paths and method parameters (config_global.R), GCM lists,
                     truncated city-name dictionary, 366-city reference list,
                     R package version table
data/
  shapefile/         City boundaries (source below)
  processed/         Analysis-ready data shipped with the repository:
                     ERA5 fixed thresholds, ERA5 three metrics 1980-2022,
                     10-model-mean historical metrics 1980-2014, future
                     10-model-mean metrics, city population, SSP
                     population and urbanisation rates.
                     Region labels come from the ERA5 metric tables.
                     Every result table covers 366 cities.
  raw/               Download instructions for public raw inputs (raw data not shipped)
  example/           Small example data (one GCM x 3 cities) for steps 02-06
01_data_extraction/  Single-netCDF -> city-by-day area-weighted means (calendar
                     correction)
02_heatwave/         Heatwave detection (heatwaveR::exceedance logic)
03_scpdsi/           Program provenance and download links
04_cdhw/             CDHW merge + three metrics (with an open implementation of
                     the heatwaveR event-numbering rules)
05_population_urbanization/  Single-year GlobPOP extraction example and exposure
                     calculation (ERA5 historical and SSP streams)
06_decomposition_gini/       Two/three-factor separation + Gini coefficient (R)
07_figures/          Plotting scripts for all 7 manuscript figures, one
                     self-contained R package per figure (plotting script,
                     example inputs, README, renv.lock, sessionInfo.txt)
output/              Generated when scripts run (excluded by .gitignore)
LICENSE / .gitignore
```

## City universe

**366 cities** define the analysis universe. The authoritative
list is `config/era5_reference_366_cities.csv` (one city per line, no header;
step 04 reads it with `readLines`). Every result table shipped in
`data/processed/` has exactly 366 rows and uses those city names as join keys.

Supporting files are supersets and are not result tables: the boundary
shapefile contains 375 features (including non-city features),
`config/awc_china_city.csv` has 375 rows, and `config/city_lon_lat.csv` has
370 rows. They are used for area weighting / lookups only; rows outside the
366-city list never enter a reported result. `config/city_lon_lat.csv` is the
source of city coordinates; `config/city_code_lookup.csv` (367 rows) is a
compact identity lookup holding only `city / prov / mprov / mcity`, used by
steps 02-04 to attach province and station codes. The city-name repair
dictionary (`config/city_name_fix.R`) restores long names of autonomous areas
truncated to six characters by the shapefile.

## Data sources

All original inputs are public and are **not** redistributed here; see
`data/raw/README.md` for download addresses and directory layout.

- **NEX-GDDP-CMIP6** (pr, tasmax; historical + SSP1-2.6 / 2-4.5 / 5-8.5):
  https://data.nas.nasa.gov/nex-gddp/
- **ERA5-Land**: Copernicus Climate Data Store, https://cds.climate.copernicus.eu
- **GlobPOP** gridded population and **GUB (GAIA)** built-up areas:
  see `data/raw/README.md`.
- **Administrative boundaries**: National Platform for Common Geospatial
  Information Services ("Tianditu") administrative-division download service,
  https://cloudcenter.tianditu.gov.cn/administrativeDivision,
  map approval number **GS(2024)0650**. `data/shapefile/city_merge1.*` is the
  city merge derived from it; boundary geometry is unmodified.
- **sc-PDSI program**: Wells, Goddard & Hayes (2004), *J. Climate* 17,
  2335-2351 (methodological citation). The standalone program and its manual
  are distributed by the UNL GreenLeaf Project and are not redistributed
  here; see `03_scpdsi/README_scpdsi.md` for the download links.

The 10 GCMs used in the main text are listed in `config/gcm_list_main.csv` and
were checked against the manuscript's model table.

## Running the pipeline

```bash
# 0. Point CDHW_RAW_ROOT at the directory holding public raw inputs
#    (see data/raw/README.md), then work from the repository root.
cd <repository-root>

# 1. Extract variables from one netCDF file (loop over all yearly files),
#    then join them into the two 1980-2014 series read by step 02
#    (basic concatenation; see data/example/README.md for an inline example)
Rscript 01_data_extraction/extract_nc_to_city.R <nc-file> pr
Rscript 01_data_extraction/extract_nc_to_city.R <nc-file> tasmax

# 2. Heatwave detection, one GCM at a time
Rscript 02_heatwave/HW_historical.R BCC-CSM2-MR

# 3. sc-PDSI: prepare the input files per city following the official
#    manual and run sc-pdsi.exe from the command line
#    (download links in 03_scpdsi/README_scpdsi.md)

# 4. CDHW merge and three metrics (1980-2014 historical window)
Rscript 04_cdhw/CDHW_merge.R BCC-CSM2-MR
Rscript 04_cdhw/CDHW_metrics.R BCC-CSM2-MR   # one GCM per run

# 5. Population and exposure (5c reads the shipped 1990-2022 table)
Rscript 05_population_urbanization/pop_exposure.R             # 5c

#    Optional: single-year GlobPOP extraction example (raw grids required).
#    It writes one annual pair of city/urban tables and is not read by 5c;
#    the shipped population table already covers 1990-2022.
# Rscript 05_population_urbanization/globpop_city_extract.R 2010        # 5a

# 6. Factor separation and Gini coefficients
Rscript 06_decomposition_gini/factor_separation_gini.R

# 7. Manuscript figures (run from inside each fig_N/ directory)
#    See 07_figures/README.md and the per-figure READMEs.
#   for n in 1 2 3 4 5 6 7; do
#     (cd 07_figures/fig_$n && Rscript R/plot_fig$n.R)
#   done
```

`data/example/` contains a small subset that demonstrates steps 02-06 without
downloading any raw input; see `data/example/README.md`. Step 02 also accepts
pre-built series placed at `$CDHW_RAW_ROOT/extracted_rds/<GCM>/`, which is the
layout used in the full production run.

## Methodological notes for readers of the code

- **Event definition**: a CDHW event requires at least 3 compound
  drought-heatwave days within one heatwave event; heatwave events follow
  `heatwaveR::exceedance` (95th percentile, >= 3 days, gaps <= 4 days bridged).
  Step 04 re-implements the event numbering transparently in `detect_events()`.
- **Duration vs severity day sets**: duration counts all days carrying an
  `exceedance_no` (which includes days bridged across short gaps), whereas
  severity is summed over days where `threshCriterion` and
  `durationCriterion` are both TRUE (strict exceedance days only). The two
  metrics therefore use slightly different day sets. This follows the original
  analysis code and is retained so that the released code reproduces the
  reported numbers; the distinction is stated here for transparency.
- **Exposure**: E = population x metric. The urbanisation rate is not multiplied
  into E; it enters as the third factor in the decomposition (step 06).
- **1990 population**: the shipped historical table starts in 1990. The 1990
  column was derived separately in the source workflow and is not regenerated
  by the single-year extraction example. All 366 of its values differ from the
  corresponding 1991 values.
- **Historical metrics shipped**: the three ERA5 metric tables (1980-2022),
  the three 10-model-mean historical tables (1980-2014) and the future
  10-model-mean tables are shipped. `CDHW_metrics.R` can regenerate
  per-GCM metrics from the step 04 merge outputs.
- **Baseline in step 06**: the 1995-2014 baseline is read from the shipped
  10-model-mean historical tables, as in the manuscript. The ERA5 tables
  (a reanalysis) are provided for comparison only.
- **Factor separation (step 06)**: each input is averaged over the 20-year
  window first, and the period-mean factors are then multiplied; the chained
  Laspeyres decomposition is applied to each city separately and the city
  terms are summed. Regional decompositions likewise sum the city terms
  within each region, rather than first collapsing cities into regional
  population-weighted means. The six output tables are `w3_nat2.csv`,
  `w3_nat3.csv`, `w3_reg3.csv`, `w3_gnat.csv`, `w3_grad.csv` and
  `w3_reg_etot.csv`.
- **Gini definitions (step 06)**: annual city exposure is
  `E_i,t = P_i,t x CDHW_i,t`. The absolute-exposure Gini (`Etot`, Figure 7)
  uses the period mean of these annual exposures, `mean_t(E_i,t)`, as the
  variable with equal city weights; it is not the product of period-mean
  factors used in the decomposition. The city-weighted per-capita Gini (`H`)
  uses the temporal mean of the CDHW characteristic with equal city weights.
  The population-weighted per-capita Gini (`Hw`) uses the population-normalised
  exposure `(sum_t E_i,t) / (sum_t P_i,t)` with window population sums as
  weights. All three are computed nationally and for the six regions.

## Software

- R (>= 4.2; verified with R 4.6.0 / Windows): terra, sf, exactextractr,
  ncdf4, heatwaveR, dplyr, tidyr, stringr, lubridate, openxlsx, writexl,
  readr, readxl, stringdist, raster. Exact package versions are in
  `config/R_package_versions.csv`.
- The full chain (steps 02-06) is implemented in R and was executed with
  the shipped example and derived data; the verification record is in
  `data/example/README.md`. All six step-06 output tables were checked for
  internal closure (decomposition residuals <= 1e-12 of dE).
- All seven figure scripts were executed in an isolated copy with R 4.6.0;
  each completed and wrote its PNG output. Plotting package versions are in
  `07_figures/fig_N/renv.lock` and `sessionInfo.txt`.

## Language of labels and identifiers

All comments, documentation, console messages, column names and region /
metric labels written by the scripts are in English. City names are kept
verbatim in their original Chinese form because they are the join keys against
the supplied shapefile, the population tables and the derived metric tables;
translating them would break every spatial join. Region labels in generated
output files are English (see `config/config_global.R`).

## Data and code availability

All original inputs are public (sources above and in `data/raw/README.md`).
`data/processed/` contains the analysis-ready datasets generated in this study
(thresholds, ERA5, historical and future multi-model-mean metrics, city
population, urbanisation rates and city-to-region labels); they allow steps
05-06 to be reproduced directly.
The plotting code for all seven figures is in `07_figures/`; its example input
workbooks are simulated placeholders, documented in each figure's README.
Third-party software used in the analysis (the sc-PDSI program and its user
manual) is not deposited here; readers obtain it from the official download
links in `03_scpdsi/README_scpdsi.md`. Any additional information is
available from the lead contact upon request. A Zenodo DOI will be added here
on publication.

## License

- Code: MIT; processed data: CC-BY 4.0. See `LICENSE`.
- The sc-PDSI program and its user manual are third-party materials from the
  UNL GreenLeaf Project. They are referenced by link only and are not
  redistributed in this repository; see `03_scpdsi/README_scpdsi.md`.
