# Download instructions for public raw inputs

Raw inputs are **not** redistributed in this repository. Set the environment
variable `CDHW_RAW_ROOT` to the directory that holds them; if it is unset, the
scripts default to `<repository-root>/raw_downloads/`. The expected directory
layout is described below. All paths in the scripts are relative to that root.

## 1. NEX-GDDP-CMIP6 (pr / tasmax)

- Download: https://data.nas.nasa.gov/nex-gddp/ (public AWS S3 bucket `nex-gddp-cmip6`)
- Variables: `pr` (kg m-2 s-1) and `tasmax` (K), daily
- Experiments: historical (1980-2014) and ssp126 / ssp245 / ssp585 (2023-2100)
- Expected layout:
  ```
  $CDHW_RAW_ROOT/data_CMIP6/<GCM>/<GCM>_historical_pr/*.nc
  $CDHW_RAW_ROOT/data_CMIP6/<GCM>/<GCM>_historical_tasmax/*.nc
  ```
- File names encode `variant(r*i*p*)`, `grid(gn)` and the year; exclude revised
  versions such as `_v1.1` when assembling the file list.

## 2. ERA5-Land

- Download: https://cds.climate.copernicus.eu (Copernicus Climate Data Store)
- Variables: 2 m temperature (daily maximum) and total precipitation, 1980-2022
- The ERA5-derived fixed thresholds and the three ERA5 metric tables are
  already shipped in `data/processed/`. No additional ERA5 file is required to
  run any script in this repository.

## 3. GlobPOP gridded population

- Product: GlobPOP Count 30 arc-second annual grids
  (e.g. `GlobPOP_Count_30arc_2010_I32.tiff`)
- Coverage: 1990-2022, 33 annual layers (version 3.0)
- Dataset: https://doi.org/10.5281/zenodo.7813301
- Code: https://github.com/lulingliu/GlobPOP
- Citation: Liu, L., Cao, X., Li, S., Jie, N. (2024). GlobPOP: A 33-year
  (1990-2022) global gridded population dataset (3.0) [Data set]. Zenodo.
  https://doi.org/10.5281/zenodo.11179644 ; method paper Liu et al. (2024),
  *Scientific Data* 11:124, https://doi.org/10.1038/s41597-024-02913-0
- Expected layout: `$CDHW_RAW_ROOT/data_GlobPOP/`

## 4. GUB (GAIA) global urban boundaries

- Product: `GUB_Global_<year>.shp` (1990/1995/2000/2005/2010/2015/2018),
  delineated automatically from 30 m GAIA impervious-surface data
- Download: http://data.ess.tsinghua.edu.cn/gub.html (Tsinghua University,
  Earth System Science data service)
- Upstream GAIA data: http://data.ess.tsinghua.edu.cn/gaia.html
- Citation: follow the citation instructions on the official pages above
- Expected layout:
  `$CDHW_RAW_ROOT/data_GUB/GUB_Global_<year>/GUB_Global_<year>.shp`
- Used to mask population within built-up areas for the urban-population and
  urbanisation-rate calculations.

## 5. Administrative boundaries (shipped with this repository)

- Source: National Platform for Common Geospatial Information Services
  ("Tianditu") administrative-division download service,
  https://cloudcenter.tianditu.gov.cn/administrativeDivision,
  map approval number GS(2024)0650
- `data/shapefile/city_merge1.*` is the prefecture-level merge built from that
  source; boundary geometry was not modified. Its `name` field truncates long
  names to six characters; the repair dictionary is `config/city_name_fix.R`.

## 6. Future population and urbanisation rates (shipped)

- `data/processed/SSP126/245/585_city_366_pop_2023_2100.csv`
  (province-constrained downscaling to cities)
- `data/processed/urban_rate/historical_rate_1990_2022.csv` and
  `data/processed/urban_rate/ssp{126,245,585}_rate_2023_2100.csv`
  (observed rates 1990-2022 and SSP projections 2023-2100)
- City-to-region labels are taken from the `prov` / `city` / `group` columns
  of `data/processed/ERA5/ERA5_frequency_1980_2022.csv`.
- The methods are described in the manuscript Methods and Supplementary
  Information; no download is required.
