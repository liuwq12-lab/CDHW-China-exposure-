# ============================================================================
# config_global.R - Single source of paths and method parameters for all scripts
# Every script sources this file from the repository root:
#     source("config/config_global.R")
# No machine-specific absolute paths are stored here. Public raw inputs are
# located through the CDHW_RAW_ROOT environment variable (see data/raw/README.md).
# ============================================================================

REPO_ROOT <- getwd()

## ---------- Files shipped with this repository ----------
DIR_DATA       <- file.path(REPO_ROOT, "data")
DIR_SHP        <- file.path(DIR_DATA, "shapefile", "city_merge1.shp")
CSV_LONLAT     <- file.path(REPO_ROOT, "config", "city_lon_lat.csv")
CSV_CITY_CODE  <- file.path(REPO_ROOT, "config", "city_code_lookup.csv")
CSV_AWC        <- file.path(REPO_ROOT, "config", "awc_china_city.csv")
CSV_REF366     <- file.path(REPO_ROOT, "config", "era5_reference_366_cities.csv")
DIR_PROC       <- file.path(DIR_DATA, "processed")

## ---------- Analysis-ready derived tables shipped with this repository ----------
CSV_ERA5_THR   <- file.path(DIR_PROC, "ERA5_fixed_thresholds_1980_2022.csv")
DIR_ERA5_MET   <- file.path(DIR_PROC, "ERA5")
era5_metric_path <- function(metric) {                 # frequency|duration|severity
  file.path(DIR_ERA5_MET, sprintf("ERA5_%s_1980_2022.csv", metric))
}
DIR_10MME      <- file.path(DIR_PROC, "10MME")         # future 10-model mean, csv
DIR_HIST_MET   <- file.path(DIR_PROC, "historical")    # 10-model-mean historical, xlsx
## The 1990 column in this table was derived separately in the source
## workflow; the single-year extraction example does not rebuild it.
CSV_POP_HIST   <- file.path(DIR_PROC, "GlobPOP_China_city_366_1990_2022.csv")
DIR_UR_RATE    <- file.path(DIR_PROC, "urban_rate")
## City-to-region labels (prov / city / group) come from the ERA5 metric
## tables; the separate historical urban-population table is not shipped.

pop_ssp_path   <- function(scen) {                     # ssp126|ssp245|ssp585
  file.path(DIR_PROC, paste0(toupper(scen), "_city_366_pop_2023_2100.csv"))
}
ur_ssp_path    <- function(scen) {
  file.path(DIR_UR_RATE, paste0(scen, "_rate_2023_2100.csv"))
}
mme_path       <- function(metric, scen) {
  file.path(DIR_10MME, sprintf("10MME_%s_average_2023_2100_%s.csv", metric, scen))
}

## ---------- Region labels ----------
# Keys below are the literal labels used in the source tables. Values are the
# English labels written to every generated output file. City names themselves
# are kept verbatim because they are the join keys against the supplied
# shapefile and all population tables.
REGION_EN <- c(
  "\u4e1c\u5317" = "Northeast", "\u534e\u5317" = "North",
  "\u534e\u4e1c" = "East",      "\u4e2d\u5357" = "Central-South",
  "\u897f\u5357" = "Southwest", "\u897f\u5317" = "Northwest",
  "\u5168\u56fd" = "China"
)
region_label <- function(x) {
  y <- unname(REGION_EN[as.character(x)])
  ifelse(is.na(y), as.character(x), y)
}

## ---------- GCM lists ----------
read_gcm_list <- function(f) {
  x <- readLines(f, warn = FALSE, encoding = "UTF-8")
  x <- gsub("\ufeff", "", x, fixed = TRUE)            # strip a possible UTF-8 BOM
  x <- trimws(x)
  x[nzchar(x)]
}
GCM_MAIN <- read_gcm_list(file.path(REPO_ROOT, "config", "gcm_list_main.csv"))

## ---------- Root directory for public raw inputs (not shipped) ----------
RAW_ROOT   <- Sys.getenv("CDHW_RAW_ROOT")
if (!nzchar(RAW_ROOT)) RAW_ROOT <- file.path(REPO_ROOT, "raw_downloads")
DIR_CMIP6  <- file.path(RAW_ROOT, "data_CMIP6")
DIR_GLOBPOP<- file.path(RAW_ROOT, "data_GlobPOP")
DIR_GUB    <- file.path(RAW_ROOT, "data_GUB")

## ---------- Output directories (created on first source) ----------
DIR_OUT        <- file.path(REPO_ROOT, "output")
DIR_OUT_HW     <- file.path(DIR_OUT, "HW")
DIR_OUT_SCPDSI <- file.path(DIR_OUT, "scpdsi")
DIR_OUT_CDHW   <- file.path(DIR_OUT, "CDHW")
DIR_OUT_MET    <- file.path(DIR_OUT, "metrics")
DIR_OUT_EXP    <- file.path(DIR_OUT, "exposure")
DIR_OUT_DECOMP <- file.path(DIR_OUT, "decomposition_gini")
for (d in c(DIR_OUT, DIR_OUT_HW, DIR_OUT_SCPDSI, DIR_OUT_CDHW,
            DIR_OUT_MET, DIR_OUT_EXP, DIR_OUT_DECOMP))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

## ---------- Method parameters (keep aligned with the manuscript Methods) ----------
YEAR_HIST   <- c(1980, 2014)      # GCM historical window
YEAR_POP    <- c(1990, 2022)      # historical population / exposure window
MONTHS_WARM <- 5:10               # warm season
Q_HW        <- 0.95               # heatwave threshold: warm-season tasmax 95th pct
Q_DROUGHT   <- 0.10               # drought threshold: sc-PDSI 10th pct
HW_MIN_DAYS <- 3L                 # minimum heatwave duration (days)
HW_MAX_GAP  <- 4L                 # maximum gap bridged between heatwave spells
MIN_CD_DAYS <- 3L                 # minimum compound drought-heat days per event
BASE_WIN    <- c(1995, 2014)      # baseline window for factor separation
FUT_WINS    <- list(P1 = c(2041, 2060), P2 = c(2061, 2080), P3 = c(2081, 2100))
