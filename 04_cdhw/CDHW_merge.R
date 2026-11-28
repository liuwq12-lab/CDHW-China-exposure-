# ============================================================================
# CDHW_merge.R - Merge weekly sc-PDSI with heatwave flags into a CDHW
# day table, one GCM at a time.
#
# Usage (one GCM per run; default = first directory under output/scpdsi):
#   Rscript 04_cdhw/CDHW_merge.R
#   Rscript 04_cdhw/CDHW_merge.R CanESM5
#   Rscript 04_cdhw/CDHW_merge.R CanESM5 TRUE   # force recompute even if output exists
#
# Implementation notes (methodologically relevant, kept deliberately):
#   * In the HW table mcity is numeric, while sc-PDSI city directories were
#     named with as.character(mcity). R renders 500000 in scientific notation
#     ("5e+05"), so this script does NOT join on strings: both sides are cast
#     to numeric keys. A normalised 6-digit code (city_code6) is added.
#   * -99.00 is the missing-value sentinel in sc-PDSI output. It is counted but
#     not replaced by default (set REPLACE_SENTINEL to TRUE to replace with NA).
#   * sc-pdsi.exe writes weekly/1/PDSI.tbl in each city directory:
#     whitespace separated, no header, first column = year followed by the
#     weekly values. It is read directly here; no intermediate spreadsheet
#     is produced.
# ============================================================================
suppressWarnings(suppressMessages({
  library(dplyr); library(tidyr)
}))

source("config/config_global.R")

PDSI_DIR <- DIR_OUT_SCPDSI
HW_DIR   <- DIR_OUT_HW
OUT_DIR  <- DIR_OUT_CDHW

SUBDIR        <- "weekly/1"
IN_NAME       <- "PDSI.tbl"
REPLACE_SENTINEL <- FALSE
SKIP_DONE     <- TRUE

if (!dir.exists(OUT_DIR)) dir.create(OUT_DIR, recursive = TRUE)

args <- commandArgs(trailingOnly = TRUE)
ONLY_GCM <- if (length(args) >= 1 && nzchar(args[1])) args[1] else NULL
FORCE    <- if (length(args) >= 2) isTRUE(as.logical(args[2])) else FALSE
SKIP_DONE <- SKIP_DONE && !FORCE

LOG <- file.path(OUT_DIR, sprintf("CDHW_run_log_%s.txt", format(Sys.time(), "%Y%m%d_%H%M")))
say <- function(...) {
  s <- sprintf(...); cat(s, "\n", sep = ""); cat(s, "\n", sep = "", file = LOG, append = TRUE)
}

gcms_available <- list.dirs(PDSI_DIR, full.names = FALSE, recursive = FALSE)
gcms_available <- sort(gcms_available[gcms_available != ""])
if (length(gcms_available) == 0)
  stop("No GCM directories found under ", PDSI_DIR)
gcm <- if (!is.null(ONLY_GCM)) ONLY_GCM else gcms_available[1]
if (!gcm %in% gcms_available) stop("Unknown GCM: ", gcm)
say("GCM to process: %s", gcm)

process_gcm <- function(gcm) {
  t0 <- Sys.time()
  out_rds <- file.path(OUT_DIR, sprintf("%s_CDHW_1980_2014.rds", gcm))
  if (SKIP_DONE && file.exists(out_rds)) { say("[SKIP] %s output already exists", gcm); return("skipped") }

  hw_rds <- file.path(HW_DIR, sprintf("%s_HW_historical_1980_2014.rds", gcm))
  if (!file.exists(hw_rds)) { say("[MISSING] HW rds: %s", basename(hw_rds)); return("missing_hw") }

  ## --- 1. Read all city PDSI.tbl files, wide to long ---
  gdir   <- file.path(PDSI_DIR, gcm)
  cities <- sort(list.dirs(gdir, full.names = FALSE, recursive = FALSE)[!list.dirs(gdir, full.names = FALSE, recursive = FALSE) == ""])
  if (length(cities) == 0) stop("GCM ", gcm, ": no city directories found")

  all_pdsi <- vector("list", length(cities)); n_read <- 0L; missing_tbl <- character(0)
  for (i in seq_along(cities)) {
    city <- cities[i]
    tbl_path <- file.path(gdir, city, SUBDIR, IN_NAME)
    if (!file.exists(tbl_path)) { missing_tbl <- c(missing_tbl, city); next }
    d <- tryCatch(read.table(tbl_path, header = FALSE, sep = "",
                             stringsAsFactors = FALSE),
                  error = function(e) NULL)
    if (is.null(d) || nrow(d) == 0 || ncol(d) < 2) {
      missing_tbl <- c(missing_tbl, paste0(city, "(empty or unreadable)")); next
    }
    names(d) <- c("year", paste0("week_", seq_len(ncol(d) - 1)))
    code_num <- suppressWarnings(as.numeric(city))     # "110000" or "5e+05"
    if (is.na(code_num)) { missing_tbl <- c(missing_tbl, paste0(city, "(invalid code)")); next }
    dl <- d %>%
      pivot_longer(cols = starts_with("week_"), names_to = "week", names_prefix = "week_",
                   values_to = "scPDSI", values_drop_na = TRUE) %>%
      mutate(week = as.integer(week), year = as.integer(year), code_num = code_num)
    all_pdsi[[i]] <- dl; n_read <- n_read + 1L
  }
  merged_pdsi <- bind_rows(all_pdsi)
  if (nrow(merged_pdsi) == 0) stop("GCM ", gcm, ": no PDSI data read")

  ## Safety check: join keys must be unique, otherwise left_join duplicates rows
  n_key <- nrow(merged_pdsi %>% distinct(year, week, code_num))
  if (n_key != nrow(merged_pdsi))
    stop(sprintf("GCM %s: PDSI join keys not unique %d vs %d", gcm, n_key, nrow(merged_pdsi)))

  ## --- 2. Read HW table and attach numeric city codes ---
  df_hw <- readRDS(hw_rds)
  if (!"mcity" %in% names(df_hw)) stop("HW rds has no mcity column: ", gcm)
  df_hw$code_num <- suppressWarnings(as.numeric(df_hw$mcity))
  df_hw <- df_hw %>% mutate(year = as.integer(year), week = as.integer(format(date, "%W")))

  ## --- 3. Merge ---
  n_hw <- nrow(df_hw)
  df_hw <- df_hw %>%
    left_join(merged_pdsi %>% select(year, week, code_num, scPDSI),
              by = c("year", "week", "code_num"))
  if (nrow(df_hw) != n_hw)
    stop(sprintf("GCM %s: row count changed after join %d -> %d", gcm, n_hw, nrow(df_hw)))

  df_hw$city_code6 <- ifelse(is.na(df_hw$code_num), NA_character_,
                             sprintf("%06d", as.integer(df_hw$code_num)))

  ## --- 4. Sentinel handling (unchanged by default) ---
  n_sentinel <- sum(!is.na(df_hw$scPDSI) & abs(df_hw$scPDSI - (-99)) < 1e-6)
  if (REPLACE_SENTINEL && n_sentinel > 0)
    df_hw$scPDSI[abs(df_hw$scPDSI - (-99)) < 1e-6] <- NA

  saveRDS(df_hw, out_rds)
  n_na <- sum(is.na(df_hw$scPDSI))
  say("[DONE] %-16s cities %d/%d | rows with PDSI %.2f%% | NA rows %d | -99 cells %d | %.0fs",
      gcm, n_read, length(cities), 100 * (1 - n_na / nrow(df_hw)), n_na, n_sentinel,
      as.numeric(difftime(Sys.time(), t0, units = "secs")))
  if (length(missing_tbl) > 0)
    say("        Cities without PDSI.tbl (%d): %s", length(missing_tbl), paste(missing_tbl, collapse = ", "))
  return("done")
}

result <- tryCatch(process_gcm(gcm),
                   error = function(e) { say("[ERROR] %s %s", gcm, conditionMessage(e)); "error" })
say("Result: %s", result)
