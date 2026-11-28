# ============================================================================
# CDHW_metrics.R - Compute the three CDHW event metrics
# (frequency / duration / severity) for one GCM.
#
# Definition (identical to the ERA5-based results in the manuscript):
#   - HW threshold        = ERA5 city-level 95th percentile of warm-season maxtmp
#                           (fixed reference thresholds, GCM-independent)
#   - sc-PDSI threshold   = ERA5 city-level 10th percentile of warm-season sc-PDSI
#   - severity T25/T75    = ERA5 city-level 25th/75th percentiles of maxtmp
#   - HW events are re-detected with detect_events(), an open implementation
#     that reproduces heatwaveR::exceedance event numbering step by step.
#
# The ERA5 fixed thresholds are shipped in data/processed/ as a CSV and are
# read directly; no additional ERA5 files are required.
# Usage (one GCM per run; default = first entry in config/gcm_list_main.csv):
#   Rscript 04_cdhw/CDHW_metrics.R
#   Rscript 04_cdhw/CDHW_metrics.R CanESM5
# ============================================================================
suppressWarnings(suppressMessages({ library(dplyr); library(tidyr) }))
options(encoding = "UTF-8")

source("config/config_global.R")

IN_DIR <- DIR_OUT_CDHW
OUT_BASE <- DIR_OUT_MET
DIR_FREQ <- file.path(OUT_BASE, "frequency")
DIR_DUR  <- file.path(OUT_BASE, "duration")
DIR_SEV  <- file.path(OUT_BASE, "severity")
for (d in c(DIR_FREQ, DIR_DUR, DIR_SEV))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

YRS      <- seq(YEAR_HIST[1], YEAR_HIST[2])   # full 1980:2014 sequence, not endpoints
MONTHS   <- MONTHS_WARM                       # May-October
MIN_DAYS <- MIN_CD_DAYS

REF_CITIES <- if (file.exists(CSV_REF366)) {
  con <- file(CSV_REF366, "rb"); x <- readLines(con, encoding = "UTF-8", warn = FALSE); close(con)
  unique(x[nzchar(x)])
} else NULL

args <- commandArgs(trailingOnly = TRUE)
gcm <- if (length(args) >= 1 && nzchar(args[1])) args[1] else GCM_MAIN[1]
if (!gcm %in% GCM_MAIN) stop("not in main GCM list: ", gcm)

## ---------- Log ----------
TS <- format(Sys.time(), "%Y%m%d_%H%M%S")
LOG <- file.path(OUT_BASE, paste0("_metrics_log_", TS, ".txt"))
LINES <- character(0)
w <- function(...) { s <- paste0(...); LINES <<- c(LINES, s); cat(s, "\n") }
flush_log <- function() { f <- file(LOG, "wb"); writeLines(LINES, con = f, useBytes = TRUE); close(f) }

## ---------- Region grouping (English labels in all generated files) ----------
assign_group <- function(mprov_code) {
  case_when(
    mprov_code %in% c(11,12,13,14,15)           ~ "North",
    mprov_code %in% c(21,22,23)                 ~ "Northeast",
    mprov_code %in% c(31,32,33,34,35,36,37,71)  ~ "East",
    mprov_code %in% c(41,42,43,44,45,46,81,82)  ~ "Central-South",
    mprov_code %in% c(50,51,52,53,54)           ~ "Southwest",
    mprov_code %in% c(61,62,63,64,65)           ~ "Northwest",
    TRUE ~ NA_character_)
}

write_xlsx_safe <- function(df, path) {
  if (requireNamespace("writexl", quietly = TRUE)) { writexl::write_xlsx(df, path); return("writexl") }
  if (requireNamespace("openxlsx", quietly = TRUE)) { openxlsx::write.xlsx(df, path); return("openxlsx") }
  stop("neither writexl nor openxlsx available")
}

finalize <- function(long, value_col, all_cities, city_prov) {
  grid <- expand.grid(city = all_cities, year = YRS, stringsAsFactors = FALSE)
  grid[[value_col]] <- 0
  v <- long %>% select(city, year, !!sym(value_col))
  grid <- grid %>% select(-all_of(value_col)) %>%
    left_join(v, by = c("city", "year")) %>%
    mutate(!!sym(value_col) := ifelse(is.na(!!sym(value_col)), 0, !!sym(value_col)))
  wide <- grid %>% pivot_wider(names_from = year, values_from = all_of(value_col))
  wide %>%
    left_join(city_prov, by = "city") %>%
    relocate(prov, .after = city) %>%
    mutate(group = assign_group(mprov %/% 10000)) %>%
    filter(!is.na(group)) %>%
    relocate(group, mcity, mprov, .after = prov)
}

## ---------- Heatwave event detection ----------
## Reproduces heatwaveR 0.5.5 ::: proto_event:
##   1) threshCriterion = maxtmp > threshold
##   2) drop TRUE runs shorter than minDuration -> durationCriterion
##   3) bridge FALSE gaps of length 1..maxGap -> event
##   4) number consecutive TRUE runs -> exceedance_no
detect_events <- function(temp, threshold, minDuration = 3, maxGap = 4, joinAcrossGaps = TRUE) {
  n <- length(temp)
  tc <- !is.na(temp) & (temp > threshold)
  durationCriterion <- rep(FALSE, n); event_no <- rep(NA_integer_, n)
  empty <- function() data.frame(threshCriterion = tc, durationCriterion = durationCriterion,
                                 exceedance_no = event_no)
  if (n == 0L || !any(tc)) return(empty())
  ex1  <- rle(tc); ind1 <- rep(seq_along(ex1$lengths), ex1$lengths)
  s1   <- split(seq_len(n), ind1)
  pe   <- do.call(rbind, lapply(s1[ex1$values], function(x)
          data.frame(index_start = min(x), index_end = max(x))))
  if (is.null(pe) || nrow(pe) == 0) return(empty())
  pe$duration <- pe$index_end - pe$index_start + 1L
  if (max(pe$duration) < minDuration) return(empty())
  pe <- pe[pe$duration >= minDuration, , drop = FALSE]
  for (i in seq_len(nrow(pe))) durationCriterion[pe$index_start[i]:pe$index_end[i]] <- TRUE
  event <- durationCriterion
  if (joinAcrossGaps) {
    ex2  <- rle(durationCriterion); ind2 <- rep(seq_along(ex2$lengths), ex2$lengths)
    s2   <- split(seq_len(n), ind2)
    idxF <- which(!ex2$values)
    if (length(idxF) > 0L) {
      pg <- do.call(rbind, lapply(s2[idxF], function(x)
              data.frame(index_start = min(x), index_end = max(x))))
      pg$duration <- pg$index_end - pg$index_start + 1L
      pg <- pg[pg$index_end > pe$index_start[1], , drop = FALSE]
      pg <- pg[pg$duration >= 1L & pg$duration <= maxGap, , drop = FALSE]
      if (nrow(pg) > 0)
        for (i in seq_len(nrow(pg))) event[pg$index_start[i]:pg$index_end[i]] <- TRUE
    }
  }
  ex3  <- rle(event); ind3 <- rep(seq_along(ex3$lengths), ex3$lengths)
  s3   <- split(seq_len(n), ind3)
  pf   <- do.call(rbind, lapply(s3[ex3$values], function(x)
          data.frame(index_start = min(x), index_end = max(x))))
  if (!is.null(pf) && nrow(pf) > 0)
    for (i in seq_len(nrow(pf))) event_no[pf$index_start[i]:pf$index_end[i]] <- i
  data.frame(threshCriterion = tc, durationCriterion = durationCriterion, exceedance_no = event_no)
}

## ============================================================
## 1) ERA5 fixed thresholds (1980-2022, May-October), shipped as CSV
## ============================================================
w("=== CDHW metrics (GCM, ERA5 fixed thresholds) ===")
w("start: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
w("GCM: ", gcm)

if (!file.exists(CSV_ERA5_THR))
  stop("ERA5 threshold table not found: ", CSV_ERA5_THR,
       ". It is shipped in data/processed/ (see data/raw/README.md).")
era5_thr <- read.csv(CSV_ERA5_THR, fileEncoding = "UTF-8")
w("ERA5 thresholds from shipped CSV: ", basename(CSV_ERA5_THR), " (", nrow(era5_thr), " cities)")

## ============================================================
## 2) Per GCM: re-detect HW with ERA5 thresholds, then compute metrics
## ============================================================
process <- function(gcm) {
  t0 <- Sys.time()
  fp <- file.path(IN_DIR, paste0(gcm, "_CDHW_1980_2014.rds"))
  if (!file.exists(fp)) { w("  !! missing rds: ", gcm); return(NULL) }

  df <- readRDS(fp) %>% select(city, prov, mprov, mcity, date, year, month,
                               maxtmp, scPDSI, city_code6)
  df <- df %>% mutate(date = as.Date(date), year = as.integer(year), month = as.integer(month))
  if (!is.null(REF_CITIES)) df <- df %>% filter(city %in% REF_CITIES)

  dft <- df %>% left_join(era5_thr, by = "city")

  ## ---- Re-detect heatwave events with the ERA5 HW95 threshold (May-Oct) ----
  cities <- sort(unique(dft$city))
  hw_flag_list <- vector("list", length(cities)); names(hw_flag_list) <- cities
  for (ci in cities) {
    sub <- dft %>% filter(city == ci, month %in% MONTHS) %>%
      arrange(date) %>% select(t = date, temp = maxtmp)
    cut <- era5_thr$HW95[era5_thr$city == ci]
    if (length(cut) == 0 || is.na(cut) || nrow(sub) == 0) {
      tc <- rep(FALSE, nrow(sub)); en <- rep(NA_integer_, nrow(sub))
      hw_flag_list[[ci]] <- data.frame(city = ci, date = sub$t, threshCriterion = tc,
                                       durationCriterion = tc, exceedance_no = en)
    } else {
      fl <- detect_events(sub$temp, threshold = cut, minDuration = HW_MIN_DAYS, maxGap = HW_MAX_GAP)
      stopifnot(nrow(fl) == nrow(sub))
      hw_flag_list[[ci]] <- data.frame(city = ci, date = sub$t,
                                       threshCriterion = fl$threshCriterion,
                                       durationCriterion = fl$durationCriterion,
                                       exceedance_no = fl$exceedance_no)
    }
  }
  hw <- bind_rows(hw_flag_list)
  df2 <- dft %>% left_join(hw, by = c("city", "date"))

  ## Drought flag: sc-PDSI below the ERA5 10th percentile
  df2 <- df2 %>% mutate(
    is_drought = scPDSI < scPDSI_threshold,
    is_cd_day  = is_drought & (!is.na(exceedance_no))) %>%
    filter(month %in% MONTHS)

  city_prov  <- df2 %>% select(city, prov, mcity, mprov) %>% distinct(city, .keep_all = TRUE)
  all_cities <- sort(unique(df2$city))

  ## ---- 1. frequency ----
  event_level <- df2 %>% filter(!is.na(exceedance_no)) %>%
    group_by(city, year, exceedance_no) %>%
    summarise(drought_heat_days = sum(is_cd_day), .groups = "drop")
  strict <- event_level %>% filter(drought_heat_days >= MIN_DAYS)
  freq <- strict %>% group_by(city, year) %>% summarise(CDHW_freq = n(), .groups = "drop")
  write_xlsx_safe(finalize(freq, "CDHW_freq", all_cities, city_prov),
                  file.path(DIR_FREQ, paste0(gcm, "_historical_frequency_1980_2014.xlsx")))

  ## ---- 2. duration ----
  event_cd <- df2 %>% filter(is_cd_day) %>%
    group_by(city, prov, year, exceedance_no) %>% summarise(cd_days = n(), .groups = "drop")
  ev <- event_cd %>% filter(cd_days >= MIN_DAYS)
  days <- df2 %>% filter(is_cd_day) %>%
    inner_join(ev %>% select(city, year, exceedance_no),
               by = c("city", "year", "exceedance_no")) %>%
    group_by(city, prov, year) %>% summarise(CDHW_days = n(), .groups = "drop") %>% select(-prov)
  write_xlsx_safe(finalize(days, "CDHW_days", all_cities, city_prov),
                  file.path(DIR_DUR, paste0(gcm, "_historical_duration_1980_2014.xlsx")))

  ## ---- 3. severity ----
  ## severity = sum over event days of (-scPDSI) x standardised temperature
  ## (maxtmp - T25) / (T75 - T25), then averaged over events within each year
  base <- df2 %>% filter(threshCriterion == TRUE, durationCriterion == TRUE) %>%
    mutate(is_drought = scPDSI < scPDSI_threshold, is_cd_day = is_drought)
  daily <- base %>% filter(is_cd_day) %>%
    mutate(tmax_std = (maxtmp - T25) / (T75 - T25),
           daily_severity = (-1 * scPDSI) * tmax_std)
  ev_sev <- daily %>% group_by(city, prov, year, exceedance_no) %>%
    summarise(cd_days = n(), CDHW_severity = sum(daily_severity, na.rm = TRUE), .groups = "drop") %>%
    filter(cd_days >= MIN_DAYS)
  sev_year <- ev_sev %>% group_by(city, prov, year) %>%
    summarise(CDHW_severity = mean(CDHW_severity, na.rm = TRUE), .groups = "drop") %>% select(-prov)
  write_xlsx_safe(finalize(sev_year, "CDHW_severity", all_cities, city_prov),
                  file.path(DIR_SEV, paste0(gcm, "_historical_severity_1980_2014.xlsx")))

  w(sprintf("  %-16s cities %d | %.0fs", gcm, length(all_cities),
            as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  flush_log()
  invisible(NULL)
}

tryCatch(process(gcm), error = function(e) {
  w("  !! ERROR ", gcm, " : ", conditionMessage(e)); flush_log()
})
w("end: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
flush_log()
