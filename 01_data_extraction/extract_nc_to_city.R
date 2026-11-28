# ============================================================================
# extract_nc_to_city.R - Area-weighted extraction of ONE netCDF file to
# city-by-day values (minimal, didactic version of the extraction step).
#
# Steps:
#   1) Read the time axis and calendar attribute (standard / noleap(365_day) / 360_day)
#   2) Project to EPSG:3410 (equal-area, so cell areas are valid weights)
#   3) Compute grid-cell areas with cellSize()
#   4) Area-weighted mean over city polygons via exact_extract()
#   5) Unit conversion + calendar correction (noleap -> 365 natural days; 360_day -> 360)
#
# Usage (run from the repository root):
#   Rscript 01_data_extraction/extract_nc_to_city.R <path-to-one-nc-file> <pr|tasmax>
#
# Requires: terra, sf, exactextractr, ncdf4, dplyr, tidyr, stringr, lubridate
# ============================================================================
suppressWarnings(suppressMessages({
  library(terra); library(sf); library(exactextractr)
  library(ncdf4); library(dplyr); library(tidyr); library(stringr); library(lubridate)
}))

source("config/config_global.R")

## ---------- 0. Command-line arguments ----------
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2)
  stop("Usage: Rscript extract_nc_to_city.R <nc-file> <pr|tasmax>")
nc_fpath <- args[1]
variable <- args[2]
if (!variable %in% c("pr", "tasmax")) stop("variable must be 'pr' or 'tasmax'")

target_crs <- "EPSG:3410"
out_dir <- file.path(DIR_OUT, "extracted", variable)
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

## Unit conversion to the units used throughout the analysis.
## pr     : CMIP6 kg m-2 s-1 -> mm/day (x86400)
## tasmax : K -> degrees Celsius (-273.15)
convert <- function(x) {
  if (variable == "pr") x * 86400 else x - 273.15
}
out_col <- if (variable == "pr") "precipitation_mm_day" else "tasmax_celsius"

## ---------- 1. City polygons ----------
cities_raw  <- st_read(DIR_SHP, quiet = TRUE)
cities_proj <- st_transform(cities_raw, target_crs) |> st_make_valid()
message("City polygons: ", nrow(cities_proj), " features")

## ---------- 2. Time axis and calendar ----------
nc  <- nc_open(nc_fpath)
t   <- ncvar_get(nc, "time")
tu  <- ncatt_get(nc, "time", "units")$value
cal <- tryCatch(ncatt_get(nc, "time", "calendar")$value, error = function(e) NA_character_)
nc_close(nc)
dates <- as.Date(sub(" .*", "", sub(".*since ", "", tu))) + t
yr    <- unique(year(dates))
if (length(yr) != 1L)
  stop("This minimal extractor handles ONE netCDF file covering ONE calendar ",
       "year. Found: ", paste(yr, collapse = ", "),
       ". The calendar correction and the output name below are year-specific; ",
       "split multi-year files before extracting.")
message("netCDF: ", basename(nc_fpath), " | ", length(dates), " days | calendar: ",
        ifelse(is.na(cal), "unspecified (treated as standard)", cal))
needs_corr <- !is.na(cal) && cal %in% c("365_day", "noleap")
is_360     <- !is.na(cal) && cal == "360_day"

## ---------- 3. Extraction (projection -> area weights -> weighted mean) ----------
tas <- rast(nc_fpath, subds = variable)
## Longitude convention: input files may declare a 0..360 axis. A synthetic
## 0..360 netCDF triggered this guard in testing, so keep it unconditional;
## whether terra normalises the axis on read depends on the file's metadata.
if (!is.na(as.numeric(ext(tas)$xmax)) && as.numeric(ext(tas)$xmax) > 180) {
  tas <- rotate(tas)
  message("Longitude axis converted from 0..360 to -180..180")
}
names(tas) <- as.character(dates)
tas_p <- project(tas, target_crs)
ca    <- cellSize(tas_p, unit = "m")
vals  <- convert(tas_p)

res <- exact_extract(vals, cities_proj, fun = "weighted_mean",
                     weights = ca, append_cols = "name") |>
  pivot_longer(cols = -all_of("name"),
               names_to = "date", values_to = out_col) |>
  mutate(date = str_remove(date, "weighted_mean\\."))

## ---------- 4. Calendar correction (noleap / 360_day) ----------
if (needs_corr || is_360) {
  nd <- n_distinct(res$date)
  nat <- NULL
  if (needs_corr && nd == 365) {
    nat <- seq.Date(as.Date(paste0(yr[1], "-01-01")), as.Date(paste0(yr[1], "-12-31")), by = "day")
    nat <- nat[!(month(nat) == 2 & day(nat) == 29)]       # noleap: drop 29 Feb
  } else if (is_360 && nd == 360) {
    nat <- seq.Date(as.Date(paste0(yr[1], "-01-01")), by = "day", length.out = 360)
  } else {
    warning("Number of days (", nd, ") does not match the declared calendar; correction skipped")
  }
  if (!is.null(nat)) {
    res <- res %>% group_by(name) %>% arrange(date) %>%
      mutate(date = nat) %>% ungroup()
  }
}

## ---------- 5. Save ----------
out_file <- file.path(out_dir, paste0(variable, "_", yr[1], ".rds"))
saveRDS(res, out_file)
message("Saved: ", out_file, "  (", nrow(res), " rows, cities: ", n_distinct(res$name), ")")
