# ============================================================================
# pop_exposure.R - Population exposure: E = CDHW metric x population.
#
# Exposure definition (manuscript Eq. 1): E_i,t = P_i,t x CDHW_i,t.
# The urbanisation rate enters as a separate factor U in the three-factor
# decomposition (step 06) and is NOT multiplied here.
#
# Input : data/processed/GlobPOP_China_city_366_1990_2022.csv  (historical pop.)
#         data/processed/SSP*_city_366_pop_2023_2100.csv       (future pop.)
#         data/processed/ERA5/ERA5_{metric}_1980_2022.csv      (ERA5 metrics)
#         data/processed/historical/{metric}/MME_historical_*_1980_2014.xlsx
#         data/processed/10MME/10MME_{metric}_...csv           (future metrics)
# Output: output/exposure/pop_{metric}_historical_1990_2022.csv           (ERA5)
#         output/exposure/pop_{metric}_MME_historical_1990_2014.csv       (MME)
#         output/exposure/pop_{metric}_{ssp}_2023_2100.csv                (SSPs)
#
# City names are verbatim join keys from the supplied shapefile and population
# tables. Region labels are written in English (see config_global.R).
# ============================================================================
suppressWarnings(suppressMessages({
  library(dplyr); library(tidyr); library(stringr); library(stringdist)
  library(readxl)
}))

source("config/config_global.R")
source(file.path(REPO_ROOT, "config", "city_name_fix.R"))

## ---------- Function 1: reconcile city names ----------
## The shapefile truncates long autonomous-prefecture names to six characters.
## Candidates are matched by Levenshtein distance (<= 3); unresolved cases are
## handled by the dictionary in config/city_name_fix.R, and non-city features
## are removed.
match_city_names <- function(df, ref_vec, name_col = "name") {
  names_df1 <- unique(df[[name_col]])
  only_df1 <- setdiff(names_df1, ref_vec)
  if (length(only_df1) > 0) {
    match_table <- sapply(only_df1, function(x) {
      distances <- stringdist::stringdist(x, ref_vec, method = "lv")  # Levenshtein
      c(best_match = ref_vec[which.min(distances)], distance = min(distances))
    })
    match_df <- as.data.frame(t(match_table))
    match_df$original <- rownames(match_df)
    rownames(match_df) <- NULL
    match_df <- match_df %>%
      select(original, best_match, distance) %>%
      mutate(distance = as.numeric(distance)) %>%
      filter(distance <= 3)
    replace_dict <- match_df %>% select(original, best_match) %>% deframe()
    if (length(replace_dict) > 0) {                     # skip an empty dictionary (0-row assignment)
      df[[name_col]] <- ifelse(df[[name_col]] %in% names(replace_dict),
                               replace_dict[df[[name_col]]], df[[name_col]])
    }
  }
  df[[name_col]] <- fix_city_name(df[[name_col]])
  df <- df %>% filter(!.data[[name_col]] %in% exclude_names)
  df %>% rename(city = !!sym(name_col)) %>% relocate(city, .before = everything())
}

## ---------- Function 2: multiply metric by population, year by year ----------
## metric_df: metadata columns (prov/mcity/group...) + X<year> metric columns
## pop_df   : city + <year> population columns (bare 4-digit year strings)
exposure_calc <- function(metric_df, pop_df, years,
                          meta_cols = c("prov", "mprov", "city", "mcity", "group")) {
  meta_cols <- intersect(meta_cols, colnames(metric_df))
  years_c <- as.character(years)

  m1 <- metric_df %>%
    select(all_of(meta_cols), num_range("X", years)) %>%
    rename_with(~ str_remove(.x, "^X"), -all_of(meta_cols)) %>%
    mutate(across(all_of(years_c), as.numeric))
  m2 <- pop_df %>% select(city, all_of(years_c))

  merged <- left_join(m1, m2, by = "city")
  out <- merged %>% select(all_of(meta_cols))
  if ("group" %in% names(out)) out$group <- region_label(out$group)
  for (y in years_c) {
    ## left_join appends .x / .y to identically named metric and population columns
    out[[y]] <- as.numeric(merged[[paste0(y, ".x")]]) * as.numeric(merged[[paste0(y, ".y")]])
  }
  out
}

## ==========================================================================
## 1. Historical exposure (ERA5 1990-2022 and MME 1990-2014)
## ==========================================================================
years_h <- as.character(seq(YEAR_POP[1], YEAR_POP[2]))
city_lat <- read.csv(CSV_LONLAT)

df_GlobPOP <- read.csv(CSV_POP_HIST, encoding = "utf-8-sig", check.names = FALSE)
df_GlobPOP <- match_city_names(df_GlobPOP, unique(city_lat$city), name_col = "city")
colnames(df_GlobPOP) <- c("city", gsub("^population_", "", colnames(df_GlobPOP)[-1]))
df_GlobPOP[, -1] <- lapply(df_GlobPOP[, -1], function(x) as.integer(round(x)))
missing_years <- setdiff(years_h, colnames(df_GlobPOP))
if (length(missing_years) > 0)
  stop("Historical population table is missing year column(s): ",
       paste(missing_years, collapse = ", "), ". Step 5c needs ",
       YEAR_POP[1], "-", YEAR_POP[2], ". The 1990 column was derived ",
       "separately; use the shipped table (the single-year extraction example ",
       "does not rebuild the full series; see README step 5).")
df_GlobPOP <- df_GlobPOP %>% select(city, all_of(years_h))

## Year columns may be "1990" or "X1990" depending on the source file
year_cols <- function(cn) cn[grepl("^(X)?\\d{4}$", cn)]

## ---- (a) ERA5 (1990-2022): prov/city/group are inside the metric CSV ----
for (metric in c("frequency", "duration", "severity")) {
  d5 <- read.csv(era5_metric_path(metric), encoding = "utf-8-sig", check.names = FALSE)
  yc <- year_cols(colnames(d5))
  h_wide <- d5 %>%
    select(city, prov, group, all_of(yc)) %>%
    pivot_longer(cols = all_of(yc), names_to = "year", values_to = "h") %>%
    mutate(year = as.integer(str_remove(year, "^X")),
           year = paste0("X", year)) %>%
    filter(as.integer(str_remove(year, "^X")) %in% as.integer(years_h)) %>%
    pivot_wider(names_from = year, values_from = h)

  res <- exposure_calc(h_wide, df_GlobPOP, as.integer(years_h),
                       meta_cols = c("prov", "city", "group"))
  write.csv(res, file.path(DIR_OUT_EXP, paste0("pop_", metric, "_historical_1990_2022.csv")),
            row.names = FALSE)
  cat("[OK] historical (ERA5) ", metric, "\n")
}

## ---- (b) 10-model-mean historical (1990-2014): one xlsx per metric ----
years_g <- as.character(1990:2014)
for (metric in c("frequency", "duration", "severity")) {
  files <- list.files(file.path(DIR_HIST_MET, metric), "\\.xlsx$", full.names = TRUE)
  for (f in files) {
    tag <- sub("_historical_.*\\.xlsx$", "", basename(f))   # "MME"
    d <- as.data.frame(read_excel(f))
    yc <- year_cols(colnames(d))
    h_wide <- d %>%
      select(city, prov, group, mcity, mprov, all_of(yc)) %>%
      pivot_longer(cols = all_of(yc), names_to = "year", values_to = "h") %>%
      mutate(year = as.integer(str_remove(year, "^X"))) %>%
      filter(year %in% as.integer(years_g)) %>%
      mutate(year = paste0("X", year)) %>%
      pivot_wider(names_from = year, values_from = h) %>%
      select(any_of(c("city", "prov", "group", "mcity", "mprov")),
             num_range("X", as.integer(years_g)))

    res <- exposure_calc(h_wide, df_GlobPOP, as.integer(years_g),
                         meta_cols = c("prov", "mprov", "city", "mcity", "group"))
    write.csv(res, file.path(DIR_OUT_EXP,
              paste0("pop_", metric, "_", tag, "_historical_1990_2014.csv")),
              row.names = FALSE)
    cat("[OK] historical ", tag, " ", metric, "\n")
  }
}

## ==========================================================================
## 2. Future 2023-2100 (10-model mean metrics x SSP population)
## ==========================================================================
years_f <- 2023:2100
for (metric in c("frequency", "duration", "severity")) {
  for (s in c("ssp126", "ssp245", "ssp585")) {
    df_metric <- read.csv(mme_path(metric, s), encoding = "utf-8-sig", check.names = FALSE)
    df_pop <- read.csv(pop_ssp_path(s), encoding = "utf-8-sig", check.names = FALSE)
    df_pop <- match_city_names(df_pop, unique(city_lat$city), name_col = "city")
    colnames(df_pop) <- str_remove(colnames(df_pop), "^population_")   # population_2023 -> 2023
    df_pop[, -1] <- lapply(df_pop[, -1], function(x) as.integer(round(x)))

    res <- exposure_calc(df_metric, df_pop, years_f)
    write.csv(res, file.path(DIR_OUT_EXP, paste0("pop_", metric, "_", s, "_2023_2100.csv")),
              row.names = FALSE)
    cat("[OK] ", s, " ", metric, "\n")
  }
}
