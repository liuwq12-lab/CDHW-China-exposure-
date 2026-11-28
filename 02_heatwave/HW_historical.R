# ============================================================================
# HW_historical.R - Heatwave identification for one GCM from area-weighted
# city-by-day maximum temperature.
#
# Method (as in the manuscript Methods):
#   - Threshold: the 95th percentile of warm-season (May-Oct) tasmax for each
#     city, computed from that GCM itself (no ERA5 thresholds used here).
#   - Events: heatwaveR::exceedance(threshold, minDuration=3, maxGap=4).
#
# Input : output/extracted_rds/<GCM>/historical_pr_1980_2014.rds
#         output/extracted_rds/<GCM>/historical_tasmax_1980_2014.rds
#         (a basic concatenation of the yearly files written by step 01;
#          if absent, $CDHW_RAW_ROOT/extracted_rds/<GCM>/ is used instead)
# Output: output/HW/<GCM>_HW_historical_1980_2014.rds
#         output/HW/<GCM>_city_HW_thresholds_95_historical.csv
# Usage : Rscript 02_heatwave/HW_historical.R <GCM>
# ============================================================================
suppressWarnings(suppressMessages({
  library(heatwaveR); library(dplyr); library(lubridate); library(readr); library(tidyr)
}))

source("config/config_global.R")

## ---------- 0. GCM argument ----------
args <- commandArgs(trailingOnly = TRUE)
gcm <- if (length(args) >= 1 && nzchar(args[1])) args[1] else
  stop("Usage: Rscript HW_historical.R <GCM>")

year_min <- YEAR_HIST[1]; year_max <- YEAR_HIST[2]
out_rds <- file.path(DIR_OUT_HW, paste0(gcm, "_HW_historical_1980_2014.rds"))
thr_csv <- file.path(DIR_OUT_HW, paste0(gcm, "_city_HW_thresholds_95_historical.csv"))

## Prefer the files produced inside this repository by the stitching script;
## fall back to the external raw-data root used by the full production run.
pr_name <- sprintf("historical_pr_%d_%d.rds", year_min, year_max)
tm_name <- sprintf("historical_tasmax_%d_%d.rds", year_min, year_max)
local_in <- file.path(DIR_OUT, "extracted_rds", gcm)
raw_in   <- file.path(RAW_ROOT, "extracted_rds", gcm)
pr_rds <- if (file.exists(file.path(local_in, pr_name))) file.path(local_in, pr_name) else
            file.path(raw_in, pr_name)
tm_rds <- if (file.exists(file.path(local_in, tm_name))) file.path(local_in, tm_name) else
            file.path(raw_in, tm_name)

## ---------- 1. Read and merge pr / tasmax ----------
check_input <- function(p, label) {
  if (!file.exists(p)) stop(label, " not found: ", p, call. = FALSE)
}
check_input(pr_rds, "pr RDS"); check_input(tm_rds, "tasmax RDS")

df_pr <- readRDS(pr_rds)   # columns: name, date, precipitation_mm_day
df_tm <- readRDS(tm_rds)   # columns: name, date, tasmax_celsius

df_tm_pr <- df_pr %>%
  full_join(df_tm, by = c("name", "date")) %>%
  rename(precip = precipitation_mm_day, maxtmp = tasmax_celsius) %>%
  mutate(date = as.Date(date), year = year(date), month = month(date)) %>%
  filter(year >= year_min & year <= year_max)

## ---------- 2. Restore city names truncated by the shapefile ----------
source(file.path(REPO_ROOT, "config", "city_name_fix.R"))
df_tm_pr$name <- fix_city_name(df_tm_pr$name)

## ---------- 3. Per city: own threshold + event detection ----------
city_list <- unique(df_tm_pr$name)
city_thresholds <- data.frame(name = character(), threshold_95 = numeric(),
                              stringsAsFactors = FALSE)
df2 <- NULL
for (i in seq_along(city_list)) {
  city_id_i <- city_list[i]
  city_i    <- df_tm_pr %>% filter(name == city_id_i)
  city_i_summer <- city_i %>% filter(month %in% MONTHS_WARM)

  cutoff <- quantile(city_i_summer$maxtmp, probs = Q_HW, na.rm = TRUE)
  if (length(cutoff) == 0 || is.na(cutoff)) {
    warning("City ", city_id_i, ": warm-season tasmax is all NA; skipped"); next
  }
  city_thresholds <- rbind(city_thresholds,
                           data.frame(name = city_id_i, threshold_95 = cutoff))

  city_i_heat <- heatwaveR::exceedance(
    city_i_summer %>% select(date, maxtmp) %>% rename(t = date, temp = maxtmp),
    threshold = cutoff, minDuration = HW_MIN_DAYS, maxGap = HW_MAX_GAP
  )$threshold
  city_i_heat$t <- as.Date(city_i_heat$t, "%Y/%m/%d")
  city_i_heat <- city_i_heat %>% select(-temp) %>% rename(date = t)

  city_i <- city_i %>% left_join(city_i_heat, by = "date")
  df2 <- if (is.null(df2)) city_i else rbind(df2, city_i)
}

## ---------- 4. Rename, attach province codes, save ----------
df2 <- df2 %>% rename(city = name)
city_code <- read.csv(CSV_CITY_CODE, encoding = "utf-8-sig", check.names = FALSE)
df2 <- df2 %>%
  left_join(city_code %>% select(city, prov, mprov, mcity), by = "city")

if (any(df2$precip < 0, na.rm = TRUE))
  warning("Negative values in 'precip'; check the pr unit conversion.")

write.csv(city_thresholds, thr_csv, row.names = FALSE)
saveRDS(df2, out_rds)
cat("HW done:", gcm, "| cities:", length(city_list),
    "| flagged heatwave days:", sum(!is.na(df2$exceedance_no)), "\n")
