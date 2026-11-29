# ============================================================================
# factor_separation_gini.R - Factor separation of exposure change and
# inter-city Gini coefficients.
#
# This script implements the calculation logic described in the manuscript
# (Methods 2.6-2.7 and Supplementary Texts S6-S7) and used to produce
# Figures 6-7 and Figures S10-S19.
#
# WINDOWS (20 years each, consecutive, as in the manuscript):
#   BASE 1995-2014 | P1 2041-2060 | P2 2061-2080 | P3 2081-2100
#
# FACTOR SEPARATION (Methods 2.6, Text S6; Stein & Alpert 1993):
#   Each input is averaged over the window FIRST, then the period-mean
#   factors are multiplied:
#     two-factor   E = P x h      : climate c, population p, interaction cp
#     three-factor E = P x U x h  : climate c, population p, urbanisation u,
#                                   pairwise cp/cu/pu and third-order cpu
#   A chained Laspeyres decomposition is applied to each city separately and
#   the city-level terms are then summed. Regional decompositions likewise
#   sum the city terms within each region; cities are NOT first collapsed
#   into regional population-weighted means (Figures S10-S15 captions).
#   The residual |sum(components) - dE| is checked and should be ~0.
#
# GINI (Methods 2.7, Text S7). Three weighting/variable schemes, all computed
# on annual city-level exposure E_i,t = P_i,t x h_i,t built from ensemble-mean
# CDHW characteristics:
#   Etot (absolute-exposure Gini) : city-equal weights; variable is the
#       period-mean ANNUAL EXPOSURE, i.e. mean_t(P_t x h_t). This is the mean
#       of annual products and is deliberately NOT the product of period-mean
#       factors used in the decomposition (the two quantities differ; see
#       Discussion). G_abs in Figure 7.
#   Eurb                          : city-equal weights; variable is
#       mean_t(P_t x U_t x h_t), the period-mean annual urban exposure.
#   H (city-weighted per-capita)  : city-equal weights; variable is H_bar,
#       the temporal mean of the annual CDHW characteristic h (a per-capita
#       exposure because E_t/P_t = h_t for a given city and year).
#   Hw (population-weighted per-capita) : weights = window population sums;
#       variable = (sum_t E_t) / (sum_t P_t) = period-mean annual exposure /
#       period-mean population (the population-normalised exposure of S7.1).
#   P and PU are auxiliary Ginis of period-mean population and urban
#   population, retained for the published table schema.
#   Ginis are computed nationally and for the six regions.
#
# OUTPUTS (output/decomposition_gini/), UTF-8 with BOM, English region labels:
#   w3_nat2.csv      national two-factor decomposition        (16 columns)
#   w3_nat3.csv      national three-factor decomposition      (26 columns)
#   w3_reg3.csv      regional three-factor decomposition      (27 columns)
#   w3_gnat.csv      national Ginis (six definitions)         (23 columns)
#   w3_grad.csv      regional Ginis (six definitions)         (23 columns)
#   w3_reg_etot.csv  regional change in total exposure P x h  ( 7 columns)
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

HIS         <- file.path(PROC, "historical")     # shipped 10-model-mean historical metrics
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
  d <- read.csv(path, check.names = FALSE, fileEncoding = "UTF-8",
                stringsAsFactors = FALSE)
  names(d) <- sub("^\ufeff", "", names(d))
  d
}

year_cols <- function(nms) grep("^X?[0-9]+$", nms, value = TRUE)

to_long <- function(d, value_name, id_col = "city") {
  yc <- year_cols(names(d))
  out <- d %>%
    select(all_of(c(id_col, yc))) %>%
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
  ## Ranked formula: G = 2*sum(i*x)/(n*sum(x)) - (n+1)/n; city-equal weights.
  x <- sort(as.numeric(x)); x <- x[is.finite(x)]
  n <- length(x)
  if (n < 2 || sum(x) <= 0) return(NA_real_)
  i <- seq_len(n)
  2 * sum(i * x) / (n * sum(x)) - (n + 1) / n
}

gini_w <- function(x, w) {
  ## Population-weighted Gini. x = variable, w = weights.
  m <- is.finite(x) & is.finite(w) & (w > 0)
  x <- as.numeric(x)[m]; w <- as.numeric(w)[m]
  if (length(x) < 2 || sum(w) <= 0 || sum(w * x) <= 0) return(NA_real_)
  o <- order(x); x <- x[o]; w <- w[o]
  W <- sum(w); S <- sum(w * x)
  Wb <- c(0, head(cumsum(w), -1))
  Sb <- c(0, head(cumsum(w * x), -1))
  g <- sum(w * (x * Wb - Sb)) / (W * S)
  min(1, max(0, g))
}

## Flatten scalar fields and named result lists into one one-row data frame.
row <- function(...) {
  dots <- list(...)
  nms <- names(dots)
  if (is.null(nms)) nms <- rep("", length(dots))
  flat <- list()
  for (i in seq_along(dots)) {
    part <- dots[[i]]
    if (is.data.frame(part)) part <- as.list(part)
    if (is.list(part)) {
      flat <- c(flat, part)
    } else {
      e <- list(part); names(e) <- nms[i]
      flat <- c(flat, e)
    }
  }
  as.data.frame(flat, check.names = FALSE, stringsAsFactors = FALSE)
}

## ---------- Static inputs ---------------------------------------------------
PH <- wide(POP_HIST, c(1990, 2014)) %>% rename(pop = v)
UH <- wide(UR_HIST,  c(1990, 2022)) %>% rename(ur = v)
reg <- read_wide(REGION_FILE) %>%
  select(prov, city, region = group) %>%
  mutate(region = {
    y <- unname(REGION_EN[as.character(region)])
    ifelse(is.na(y), as.character(region), y)
  })

## Historical / future hazard metrics (long: city, year, h)
load_hist <- function(m) {
  fs <- sort(list.files(file.path(HIS, m), pattern = "\\.xlsx$", full.names = TRUE))
  acc <- lapply(fs, function(f) {
    d <- as.data.frame(read_excel(f, .name_repair = "minimal"))
    to_long(d, "h") %>% filter(year >= 1990, year <= 2014) %>% select(city, year, h)
  })
  bind_rows(acc) %>%
    group_by(city, year) %>%
    summarise(h = mean(h, na.rm = TRUE), .groups = "drop")
}

load_fut <- function(m, s) to_long(read_wide(MME(m, s)), "h") %>% select(city, year, h)

## Annual city panel for a window: P, h, U and the two exposure variables.
## E   = P x h       (total-population exposure, Methods 2.5.1 Eq. 1)
## Eurb= P x U x h   (urban-population exposure, Methods 2.5.1)
annual_panel <- function(h_long, pop_long, ur_long, y0, y1) {
  h_long %>%
    filter(year >= y0, year <= y1) %>%
    inner_join(pop_long %>% filter(year >= y0, year <= y1), by = c("city", "year")) %>%
    inner_join(ur_long  %>% filter(year >= y0, year <= y1), by = c("city", "year")) %>%
    transmute(city, year, P = pop, H = h, U = ur,
              E = pop * h, Eurb = pop * ur * h) %>%
    filter(if_all(all_of(c("P", "H", "U", "E", "Eurb")), ~ is.finite(.)))
}

## Period-mean factors for the decomposition: average each input first.
agg <- function(panel) {
  panel %>%
    group_by(city) %>%
    summarise(P = mean(P), H = mean(H), U = mean(U), .groups = "drop")
}

## City-period-mean Gini variables. Etot/Eurb are the period means of the
## ANNUAL products (mean_t P_t*h_t), NOT the product of period-mean factors.
gini_vars <- function(panel) {
  panel %>%
    group_by(city) %>%
    summarise(
      P    = mean(P),
      PU   = mean(P * U),
      Etot = mean(E),
      Eurb = mean(Eurb),
      H    = mean(H),                       # city-equal per-capita uses H_bar
      .groups = "drop")
}

## Population-weighted Gini inputs: variable = sum(E)/sum(P), weight = sum(P).
hw_vars <- function(panel) {
  panel %>%
    group_by(city) %>%
    summarise(Hw = sum(E) / sum(P), wP = sum(P), .groups = "drop") %>%
    filter(is.finite(Hw), is.finite(wP), wP > 0)
}

## Chained Laspeyres decompositions (vectorised over all cities in `b`/`f`).
d2 <- function(b, f) {
  H0 <- b$H; P0 <- b$P; H1 <- f$H; P1 <- f$P
  E0 <- H0 * P0; E1 <- H1 * P1
  Ec <- H1 * P0; Ep <- H0 * P1
  r <- list(c = sum(Ec - E0), p = sum(Ep - E0),
            cp = sum(E1 - Ec - Ep + E0),
            E0 = sum(E0), E1 = sum(E1))
  r$dE <- r$E1 - r$E0
  r
}

d3 <- function(b, f) {
  H0 <- b$H; P0 <- b$P; U0 <- b$U; H1 <- f$H; P1 <- f$P; U1 <- f$U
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

## ---------- Main ------------------------------------------------------------
P("Three-window recalculation: BASE 1995 2014, P1 2041 2060, ",
  "P2 2061 2080, P3 2081 2100")
P("Gini: Etot/Eurb = period-mean of annual exposure products; ",
  "H = gini(H_bar); Hw = gini_w(sum(E)/sum(P), sum(P))")
P(strrep("=", 110))

rowsN2 <- list(); rowsN3 <- list(); rowsR <- list()
rowsGN <- list(); rowsGR <- list(); rowsET <- list()

for (m in MET) {
  h_hist <- load_hist(m)
  pb_hist <- annual_panel(h_hist, PH, UH, BASE[1], BASE[2])
  b_agg  <- agg(pb_hist)
  b_gini <- gini_vars(pb_hist)
  b_hw   <- hw_vars(pb_hist)
  P(sprintf("\n[%s] baseline cities %d", MT[[m]], nrow(b_agg)))

  for (s in SC) {
    hf <- load_fut(m, s)
    pf <- annual_panel(hf, wide(POP_SSP(s)) %>% rename(pop = v),
                       wide(UR_SSP(s))  %>% rename(ur = v), 2041, 2100)
    for (w in WINS) {
      wn <- w[1]; y0 <- as.integer(w[2]); y1 <- as.integer(w[3])
      fp <- pf %>% filter(year >= y0, year <= y1)
      f_agg  <- agg(fp)
      f_gini <- gini_vars(fp)
      f_hw   <- hw_vars(fp)

      ## city-level join of period-mean factors (decomposition)
      j <- b_agg %>% inner_join(f_agg, by = "city", suffix = c("0", "1")) %>% drop_na()

      ## d2/d3 expect two frames with columns H,P[,U]; build explicitly.
      b2 <- j %>% transmute(H = H0, P = P0)
      f2 <- j %>% transmute(H = H1, P = P1)
      r2 <- d2(b2, f2)
      s2 <- shares(r2, c("c", "p", "cp"))
      rowsN2[[length(rowsN2) + 1L]] <-
        row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
            n = nrow(j), r2,
            resid = r2$c + r2$p + r2$cp - r2$dE, s2)

      b3 <- j %>% transmute(H = H0, P = P0, U = U0)
      f3 <- j %>% transmute(H = H1, P = P1, U = U1)
      r3 <- d3(b3, f3)
      s3 <- shares(r3, c("c", "p", "u", "inter", "cp", "cu", "pu", "cpu"))
      rowsN3[[length(rowsN3) + 1L]] <-
        row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
            n = nrow(j), r3,
            resid = r3$c + r3$p + r3$u + r3$inter - r3$dE, s3)

      ## Regional decomposition: sum city-level d3 terms within each region.
      jr <- j %>% inner_join(reg %>% select(city, region), by = "city") %>% drop_na()
      for (rg in REG) {
        q <- jr %>% filter(region == rg)
        if (nrow(q) == 0) next
        rb <- q %>% transmute(H = H0, P = P0, U = U0)
        rf <- q %>% transmute(H = H1, P = P1, U = U1)
        rr <- d3(rb, rf)
        sr <- shares(rr, c("c", "p", "u", "inter", "cp", "cu", "pu", "cpu"))
        rowsR[[length(rowsR) + 1L]] <-
          row(metric = m, scen = s, window = wn, y0 = y0, y1 = y1,
              unit = rg, n = nrow(q), rr,
              resid = rr$c + rr$p + rr$u + rr$inter - rr$dE, sr)
      }

      ## Regional change in total exposure P x h (sum of city products).
      ## E0 uses the BASE window for all future windows (see baseline), which
      ## is already materialised in b_gini via Etot (period-mean annual E).
      et0 <- b_gini %>% transmute(city, E0 = Etot)
      et1 <- f_gini %>% transmute(city, E1 = Etot)
      et <- et0 %>% inner_join(et1, by = "city") %>%
        inner_join(reg %>% select(city, region), by = "city") %>%
        group_by(region) %>% summarise(E0 = sum(E0), E1 = sum(E1), .groups = "drop")
      for (k in seq_len(nrow(et)))
        rowsET[[length(rowsET) + 1L]] <-
          row(metric = m, scen = s, window = wn,
              region = et$region[k], E0 = et$E0[k], E1 = et$E1[k],
              dR = 100 * (et$E1[k] / et$E0[k] - 1))

      ## Ginis: national + six regions, six definitions.
      g0j <- b_gini %>% inner_join(reg %>% select(city, region), by = "city")
      g1j <- f_gini %>% inner_join(reg %>% select(city, region), by = "city")
      w0j <- b_hw   %>% inner_join(reg %>% select(city, region), by = "city")
      w1j <- f_hw   %>% inner_join(reg %>% select(city, region), by = "city")
      keys <- c("P", "PU", "Etot", "Eurb", "H", "Hw")
      emit_gini <- function(rg) {
        q0 <- if (rg == "China") g0j else g0j %>% filter(region == rg)
        q1 <- if (rg == "China") g1j else g1j %>% filter(region == rg)
        z0 <- if (rg == "China") w0j else w0j %>% filter(region == rg)
        z1 <- if (rg == "China") w1j else w1j %>% filter(region == rg)
        rec <- list(region = rg, metric = m, scen = s, window = wn,
                    n = nrow(q0))
        for (k in c("P", "PU", "Etot", "Eurb", "H")) {
          g0 <- gini(q0[[k]]); g1 <- gini(q1[[k]])
          rec[[paste0("G0_", k)]] <- g0
          rec[[paste0("G1_", k)]] <- g1
          rec[[paste0("dG_", k)]] <- g1 - g0
        }
        g0w <- gini_w(z0$Hw, z0$wP); g1w <- gini_w(z1$Hw, z1$wP)
        rec$G0_Hw <- g0w; rec$G1_Hw <- g1w; rec$dG_Hw <- g1w - g0w
        rec
      }
      gN <- emit_gini("China")
      rowsGN[[length(rowsGN) + 1L]] <- row(gN)
      for (rg in REG) {
        gr <- emit_gini(rg)
        rowsGR[[length(rowsGR) + 1L]] <- row(gr)
      }
    }
  }
}

N2 <- bind_rows(rowsN2); N3 <- bind_rows(rowsN3); R3 <- bind_rows(rowsR)
GN <- bind_rows(rowsGN); GR <- bind_rows(rowsGR); ET <- bind_rows(rowsET)

## Enforce the published column order.
colN2 <- c("metric","scen","window","y0","y1","n","c","p","cp","E0","E1","dE",
           "resid","c_sh","p_sh","cp_sh")
colN3 <- c("metric","scen","window","y0","y1","n","c","p","u","cp","cu","pu","cpu",
           "E0","E1","inter","dE","resid","c_sh","p_sh","u_sh","inter_sh",
           "cp_sh","cu_sh","pu_sh","cpu_sh")
colR3 <- c("metric","scen","window","y0","y1","unit","n","c","p","u","cp","cu","pu",
           "cpu","E0","E1","inter","dE","resid","c_sh","p_sh","u_sh","inter_sh",
           "cp_sh","cu_sh","pu_sh","cpu_sh")
colGN <- c("region","metric","scen","window","n",
           "G0_P","G1_P","dG_P","G0_PU","G1_PU","dG_PU",
           "G0_Etot","G1_Etot","dG_Etot","G0_Eurb","G1_Eurb","dG_Eurb",
           "G0_H","G1_H","dG_H","G0_Hw","G1_Hw","dG_Hw")
colET <- c("metric","scen","window","region","E0","E1","dR")
N2 <- N2[, intersect(colN2, names(N2))]
N3 <- N3[, intersect(colN3, names(N3))]
R3 <- R3[, intersect(colR3, names(R3))]
GN <- GN[, intersect(colGN, names(GN))]
GR <- GR[, intersect(colGN, names(GR))]
ET <- ET[, intersect(colET, names(ET))]

write_out <- function(d, nm) {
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
             "w3_gnat.csv" = GN, "w3_grad.csv" = GR, "w3_reg_etot.csv" = ET)
for (nm in names(outs)) write_out(outs[[nm]], nm)

P(sprintf("\nMax residuals: %0.2e / %0.2e / %0.2e",
          max(abs(N2$resid)), max(abs(N3$resid)), max(abs(R3$resid))))

## --------------------------------------------------------------- Summary
P("\n[NATIONAL, 3-FACTOR] metric  scenario  window       dE      climate%  pop%  urban%  inter%")
for (i in seq_len(nrow(N3))) {
  r <- N3[i, ]
  P(sprintf("  %-4s %-8s %-2s %11.3e %7.1f %6.1f %6.1f %6.1f",
            MT[[r$metric]], SN[[r$scen]], r$window, r$dE,
            r$c_sh, r$p_sh, r$u_sh, r$inter_sh))
}
P("\n[NATIONAL GINI] metric  scenario  window  G0_Etot  G1_Etot   dG_Etot   dG_H   dG_Hw")
for (i in seq_len(nrow(GN))) {
  r <- GN[i, ]
  P(sprintf("  %-4s %-8s %-2s  %7.3f  %7.3f  %+7.3f  %+7.3f  %+7.3f",
            MT[[r$metric]], SN[[r$scen]], r$window,
            r$G0_Etot, r$G1_Etot, r$dG_Etot, r$dG_H, r$dG_Hw))
}

writeLines(LOG, file.path(OUT, "run_log.txt"), useBytes = TRUE)
cat("\ndone -> output/decomposition_gini/w3_*.csv\n")
