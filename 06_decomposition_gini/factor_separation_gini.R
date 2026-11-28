# ============================================================================
# factor_separation_gini.R - Factor separation of exposure change and
# inter-city Gini coefficients.
#
# Three future windows (20 years each, consecutive) plus a baseline:
#   BASE 1995-2014 (baseline for factor separation, see manuscript Methods)
#   Baseline metrics are read from the shipped 10-model-mean historical
#   tables (1980-2014), as in the manuscript.
#   P1   2041-2060 | P2 2061-2080 | P3 2081-2100
# 2023-2040 is excluded because the early projection segment contains spin-up
# and version-join artefacts.
#
# Factor separation (Stein & Alpert 1993):
#   two-factor   E = P x h      : climate c, population p, interaction cp
#   three-factor E = P x U x h  : climate c, population p, urbanisation u,
#                                 pairwise interactions cp/cu/pu, third-order cpu
#   where U is the urbanisation rate. The residual |sum(components) - dE|
#   is checked automatically and should be zero up to numerical noise.
#
# Gini coefficient (between cities): Etot = total population exposure (P x h),
#   i.e. G_abs in Figure 7, computed nationally and for six regions for the
#   baseline and each window.
#
# Outputs (output/decomposition_gini/):
#   w3_nat2.csv      national two-factor decomposition
#   w3_nat3.csv      national three-factor decomposition
#   w3_reg3.csv      regional three-factor decomposition
#   w3_gnat.csv      national Gini of total exposure
#   w3_grad.csv      regional Gini of total exposure
#   w3_reg_etot.csv  regional change in total exposure P x h
#
# Region labels in every output file are English and the region column is
# named `region` in all six tables; the keys below are the literal labels
# used in the source tables. City names are verbatim join keys.
#
# Usage (from the repository root):
#   Rscript 06_decomposition_gini/factor_separation_gini.R
# ============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readxl)
})

## ---------- Locate the repository without machine-specific paths ----------
args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", args[grepl("^--file=", args)])
if (length(file_arg) && nzchar(file_arg[1])) {
  HERE <- dirname(normalizePath(file_arg[1], winslash = "/", mustWork = FALSE))
  REPO <- dirname(HERE)
} else {
  REPO <- getwd()
}
PROC <- file.path(REPO, "data", "processed")
OUT  <- file.path(REPO, "output", "decomposition_gini")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

HIS         <- file.path(PROC, "historical")     # shipped MME historical metrics
REGION_FILE <- file.path(PROC, "ERA5", "ERA5_frequency_1980_2022.csv")
POP_HIST    <- file.path(PROC, "GlobPOP_China_city_366_1990_2022.csv")
UR_HIST     <- file.path(PROC, "urban_rate", "historical_rate_1990_2022.csv")
UR_SSP      <- function(s) file.path(PROC, "urban_rate", paste0(s, "_rate_2023_2100.csv"))
POP_SSP     <- function(s) file.path(PROC, paste0(toupper(s), "_city_366_pop_2023_2100.csv"))
MME         <- function(m, s) file.path(PROC, "10MME",
                                 sprintf("10MME_%s_average_2023_2100_%s.csv", m, s))

MET  <- c("frequency", "duration", "severity")
SC   <- c("ssp126", "ssp245", "ssp585")
BASE <- c(1995, 2014)
WINS <- list(c("P1", "2041", "2060"), c("P2", "2061", "2080"),
             c("P3", "2081", "2100"))
REG  <- c("Northeast", "North", "East", "Central-South", "Southwest", "Northwest")
REGION_EN <- c(
  "\u4e1c\u5317" = "Northeast", "\u534e\u5317" = "North",
  "\u534e\u4e1c" = "East",      "\u4e2d\u5357" = "Central-South",
  "\u897f\u5357" = "Southwest", "\u897f\u5317" = "Northwest",
  "\u5168\u56fd" = "China"
)
MT <- c(frequency = "Freq", duration = "Days", severity = "Sev")
SN <- c(ssp126 = "SSP1-2.6", ssp245 = "SSP2-4.5", ssp585 = "SSP5-8.5")

LOG <- character()
P <- function(...) {
  s <- paste0(..., collapse = "")
  cat(s, "\n", sep = "")
  LOG <<- c(LOG, s)
}

## ---------- Helpers ---------------------------------------------------------
read_wide <- function(path) {
  ## UTF-8 read; strip a possible BOM from the first column name.
  d <- read.csv(path, check.names = FALSE, fileEncoding = "UTF-8",
                stringsAsFactors = FALSE)
  names(d) <- sub("^\ufeff", "", names(d))
  d
}

year_cols <- function(nms) grep("^X?[0-9]+$", nms, value = TRUE)

to_long <- function(d, value_name) {
  yc <- year_cols(names(d))
  out <- d %>%
    select(all_of(c("city", yc))) %>%
    pivot_longer(cols = all_of(yc), names_to = "year", values_to = value_name)
  out$year <- as.integer(sub("^X+", "", out$year))
  out[[value_name]] <- as.numeric(out[[value_name]])
  out
}

wide <- function(path, years = NULL) {
  m <- to_long(read_wide(path), "v")
  if (!is.null(years)) m <- m %>% filter(year >= years[1], year <= years[2])
  m %>% select(city, year, v)
}

gini <- function(x) {
  ## Ranked formula: G = 2*sum(i*x)/(n*sum(x)) - (n+1)/n.
  x <- sort(as.numeric(x))
  x <- x[is.finite(x)]
  n <- length(x)
  if (n < 2 || sum(x) <= 0) return(NA_real_)
  i <- seq_len(n)
  2 * sum(i * x) / (n * sum(x)) - (n + 1) / n
}

PH <- wide(POP_HIST, c(1990, 2014)) %>% rename(pop = v)
UH <- wide(UR_HIST,  c(1990, 2022)) %>% rename(ur = v)
reg <- read_wide(REGION_FILE) %>%
  select(prov, city, region = group) %>%
  mutate(region = {
    y <- unname(REGION_EN[as.character(region)])
    ifelse(is.na(y), as.character(region), y)
  })

load_hist <- function(m) {
  ## Historical CDHW metrics (1990-2014) from the shipped 10-model-mean
  ## historical tables used for the manuscript baseline.
  fs <- sort(list.files(file.path(HIS, m), pattern = "\\.xlsx$", full.names = TRUE))
  acc <- lapply(fs, function(f) {
    d <- as.data.frame(read_excel(f, .name_repair = "minimal"))
    to_long(d, "h") %>% filter(year >= 1990, year <= 2014) %>% select(city, year, h)
  })
  bind_rows(acc) %>%
    group_by(city, year) %>%
    summarise(h = mean(h, na.rm = TRUE), .groups = "drop")
}

load_fut <- function(m, s) {
  to_long(read_wide(MME(m, s)), "h") %>% select(city, year, h)
}

agg <- function(df, y0, y1) {
  ## Window means per city for P (population), H (metric), U (urbanisation).
  df %>%
    filter(year >= y0, year <= y1) %>%
    group_by(city) %>%
    summarise(P = mean(pop, na.rm = TRUE),
              H = mean(h,   na.rm = TRUE),
              U = mean(ur,  na.rm = TRUE), .groups = "drop") %>%
    drop_na()
}

region_agg <- function(g) {
  ## Aggregate cities to six regions (population-weighted U and H).
  o <- g %>%
    left_join(reg %>% select(city, region), by = "city") %>%
    filter(!is.na(region)) %>%
    mutate(PU = P * U, HP = P * H) %>%
    group_by(region) %>%
    summarise(P = sum(P), PU = sum(PU), HP = sum(HP), n = n(), .groups = "drop") %>%
    mutate(U = PU / P, H = HP / P) %>%
    as.data.frame()
  rownames(o) <- o$region
  o
}

d2 <- function(H0, P0, H1, P1) {
  ## Two-factor separation: E = P x h, dE = c + p + cp.
  E0 <- H0 * P0; E1 <- H1 * P1
  Ec <- H1 * P0; Ep <- H0 * P1
  r <- list(c  = sum(Ec - E0), p = sum(Ep - E0),
            cp = sum(E1 - Ec - Ep + E0),
            E0 = sum(E0), E1 = sum(E1))
  r$dE <- r$E1 - r$E0
  r
}

d3 <- function(H0, P0, U0, H1, P1, U1) {
  ## Three-factor separation: E = P x U x h,
  ## dE = c + p + u + cp + cu + pu + cpu.
  E0 <- H0 * P0 * U0; E1 <- H1 * P1 * U1
  Ec <- H1 * P0 * U0; Ep <- H0 * P1 * U0; Eu <- H0 * P0 * U1
  Ecp <- H1 * P1 * U0; Ecu <- H1 * P0 * U1; Epu <- H0 * P1 * U1
  r <- list(c   = sum(Ec - E0), p = sum(Ep - E0), u = sum(Eu - E0),
            cp  = sum(Ecp - Ec - Ep + E0),
            cu  = sum(Ecu - Ec - Eu + E0),
            pu  = sum(Epu - Ep - Eu + E0),
            cpu = sum(E1 - Ecp - Ecu - Epu + Ec + Ep + Eu - E0),
            E0  = sum(E0), E1 = sum(E1))
  r$inter <- r$cp + r$cu + r$pu + r$cpu
  r$dE <- r$E1 - r$E0
  r
}

shares <- function(r, keys) {
  t <- r$dE
  v <- vapply(keys, function(k)
    if (is.na(t) || t == 0) NA_real_ else 100 * r[[k]] / t, numeric(1))
  as.list(stats::setNames(v, paste0(keys, "_sh")))
}

## Flatten scalar fields and named result lists into one one-row data frame,
## preserving the column order of the original tabulation. Iterating over
## list(...) directly would drop the argument names, so index explicitly.
row <- function(...) {
  dots <- list(...)
  nms <- names(dots)
  if (is.null(nms)) nms <- rep("", length(dots))
  flat <- list()
  for (i in seq_along(dots)) {
    part <- dots[[i]]
    if (is.data.frame(part)) part <- as.list(part)
    if (is.list(part)) {
      flat <- c(flat, part)             # result / share list: keep inner names
    } else {
      e <- list(part); names(e) <- nms[i]
      flat <- c(flat, e)
    }
  }
  as.data.frame(flat, check.names = FALSE, stringsAsFactors = FALSE)
}

## ---------- Main ------------------------------------------------------------
P("Three-window recalculation: BASE 1995 2014, P1 2041 2060, ",
  "P2 2061 2080, P3 2081 2100")
P(strrep("=", 110))

rowsN2 <- list(); rowsN3 <- list(); rowsR <- list()
rowsGN <- list(); rowsGR <- list(); rowsET <- list()

for (m in MET) {
  h <- load_hist(m)
  ph <- h %>% inner_join(PH, by = c("city", "year")) %>%
             inner_join(UH, by = c("city", "year"))
  b_city <- agg(ph, BASE[1], BASE[2])
  b_reg  <- region_agg(b_city)
  P(sprintf("\n[%s] baseline cities %d", MT[[m]], nrow(b_city)))

  for (s in SC) {
    hf <- load_fut(m, s)
    pf <- hf %>%
      left_join(wide(POP_SSP(s)) %>% rename(pop = v), by = c("city", "year")) %>%
      left_join(wide(UR_SSP(s))  %>% rename(ur  = v), by = c("city", "year"))

    for (w in WINS) {
      wn <- w[1]; y0 <- as.integer(w[2]); y1 <- as.integer(w[3])
      f_city <- agg(pf, y0, y1)
      j <- b_city %>% inner_join(f_city, by = "city", suffix = c("0", "1")) %>%
           drop_na()

      r2 <- d2(j$H0, j$P0, j$H1, j$P1)
      s2 <- shares(r2, c("c", "p", "cp"))
      rowsN2[[length(rowsN2) + 1L]] <-
        row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
            n = nrow(j), r2,
            resid = r2$c + r2$p + r2$cp - r2$dE, s2)

      r3 <- d3(j$H0, j$P0, j$U0, j$H1, j$P1, j$U1)
      s3 <- shares(r3, c("c", "p", "u", "inter", "cp", "cu", "pu", "cpu"))
      rowsN3[[length(rowsN3) + 1L]] <-
        row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
            n = nrow(j), r3,
            resid = r3$c + r3$p + r3$u + r3$inter - r3$dE, s3)

      f_reg <- region_agg(f_city)
      for (rg in intersect(rownames(b_reg), rownames(f_reg))) {
        b2 <- b_reg[rg, , drop = FALSE]; f2 <- f_reg[rg, , drop = FALSE]
        rr <- d3(b2$H, b2$P, b2$U, f2$H, f2$P, f2$U)
        sr <- shares(rr, c("c", "p", "u", "inter", "cp", "cu", "pu", "cpu"))
        rowsR[[length(rowsR) + 1L]] <-
          row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
              region = rg, n = as.integer(f2$n), rr,
              resid = rr$c + rr$p + rr$u + rr$inter - rr$dE, sr)
      }

      ## Regional change in total exposure P x h
      jr <- b_city %>% inner_join(f_city, by = "city", suffix = c("0", "1")) %>%
            drop_na() %>%
            inner_join(reg %>% select(city, region), by = "city") %>%
            mutate(E0 = P0 * H0, E1 = P1 * H1)
      gge <- jr %>% group_by(region) %>%
             summarise(E0 = sum(E0), E1 = sum(E1), .groups = "drop")
      for (k in seq_len(nrow(gge)))
        rowsET[[length(rowsET) + 1L]] <-
          row(metric = m, scen = s, window = wn,
              region = gge$region[k], E0 = gge$E0[k], E1 = gge$E1[k],
              dR = 100 * (gge$E1[k] / gge$E0[k] - 1))

      ## Gini of total exposure (P x h): national + six regions
      jj <- jr
      for (rg in c("China", REG)) {
        q <- if (rg == "China") jj else jj %>% filter(region == rg)
        g0 <- gini(q$P0 * q$H0); g1 <- gini(q$P1 * q$H1)
        e <- data.frame(metric = m, scen = s, window = wn, region = rg,
                        n = nrow(q), G0_Etot = g0, G1_Etot = g1,
                        dG_Etot = g1 - g0,
                        check.names = FALSE, stringsAsFactors = FALSE)
        if (rg == "China") rowsGN[[length(rowsGN) + 1L]] <- e
        else               rowsGR[[length(rowsGR) + 1L]] <- e
      }
    }
  }
}

N2 <- bind_rows(rowsN2); N3 <- bind_rows(rowsN3); R3 <- bind_rows(rowsR)
GN <- bind_rows(rowsGN); GR <- bind_rows(rowsGR); ET <- bind_rows(rowsET)

write_out <- function(d, nm) {
  ## UTF-8 with BOM, NA as empty field, no row names (portable table format).
  tmp <- tempfile(fileext = ".csv")
  write.csv(d, tmp, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  b <- readBin(tmp, "raw", n = file.size(tmp))
  con <- file(file.path(OUT, nm), "wb")
  writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), con)
  writeBin(b, con)
  close(con)
  unlink(tmp)
}
outs <- list("w3_nat2.csv" = N2, "w3_nat3.csv" = N3, "w3_reg3.csv" = R3,
             "w3_gnat.csv" = GN, "w3_grad.csv" = GR,
             "w3_reg_etot.csv" = ET)
for (nm in names(outs)) write_out(outs[[nm]], nm)

P(sprintf("\nMax residuals: %0.2e / %0.2e / %0.2e",
          max(abs(N2$resid)), max(abs(N3$resid)), max(abs(R3$resid))))

## --------------------------------------------------------------- Summary
P("\n[NATIONAL, 2-FACTOR] metric  scenario  window       dE      climate%   pop%   inter%")
for (i in seq_len(nrow(N2))) {
  r <- N2[i, ]
  P(sprintf("  %-4s %-8s %-2s %11.3e %7.1f %7.1f %7.1f",
            MT[[r$metric]], SN[[r$scen]], r$window, r$dE, r$c_sh, r$p_sh, r$cp_sh))
}
P("\n[NATIONAL, 3-FACTOR] metric  scenario  window       dE      climate%  pop%  urban%    H*P    H*U    P*U   third   inter%")
for (i in seq_len(nrow(N3))) {
  r <- N3[i, ]
  P(sprintf("  %-4s %-8s %-2s %11.3e %6.1f %6.1f %6.1f %6.1f %6.1f %6.1f %6.1f %6.1f",
            MT[[r$metric]], SN[[r$scen]], r$window, r$dE, r$c_sh, r$p_sh, r$u_sh,
            r$cp_sh, r$cu_sh, r$pu_sh, r$cpu_sh, r$inter_sh))
}
P("\n[NATIONAL GINI]")
for (i in seq_len(nrow(GN))) {
  r <- GN[i, ]
  P(sprintf("  %-4s %-8s %-2s  G0 %.3f  G1 %.3f  dG %+.3f",
            MT[[r$metric]], SN[[r$scen]], r$window,
            r$G0_Etot, r$G1_Etot, r$dG_Etot))
}

writeLines(LOG, file.path(OUT, "run_log.txt"), useBytes = TRUE)
cat("\ndone -> output/decomposition_gini/w3_*.csv\n")
