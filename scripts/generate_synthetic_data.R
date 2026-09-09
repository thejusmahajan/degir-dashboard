#!/usr/bin/env Rscript
# generate_synthetic_data.R — ONE-TIME script to create synthetic data from real rawdata
# Uses bootstrap resampling with perturbation (faster than synthpop CART).
# Run locally where real data exists. The synthetic output goes into data/.
# The real data NEVER enters the repo.

library(dplyr)
library(stringr)

set.seed(42)

# --- Load real data ---
# Path to the real registry extract. Deliberately NOT hard-coded: the real data lives only in
# the secure environment, and its location is not published here.
real_path <- Sys.getenv("DEGIR_RAW_PATH", unset = "")
if (!nzchar(real_path)) stop("Set DEGIR_RAW_PATH to the real extract before running this script.")
stopifnot(file.exists(real_path))
rawdata <- readRDS(real_path)
cat("Real data dimensions:", nrow(rawdata), "x", ncol(rawdata), "\n")

# --- Select columns ---
cols_to_keep <- c(
  "customer_number", "Behandlungsjahr", "Behandlungsmonat",
  "Intervention", "b1_int_region", "ambulant", "Geschlecht",
  "a_modul_a", "a_modul_b", "a_modul_c", "a_modul_d", "a_modul_e", "a_modul_f",
  "Komplikationen", "Major Komplikationen",
  "Kein Therapiebedarf, keine Konsequenzen", "Symptomatische Behandlung",
  "Hospitalisation <48h", "Hospitalisation >48h",
  "Dauerschäden", "Eingriffsletalität",
  "Erfolg_computed", "b4_te_technischer-erfolg",
  "CTDI", "DFP", "DLP", "DLZ",
  "b1_int_behandlungsdatum",
  "b1_int_beginn-der-intervention-lag-ausserhalb-des-routinetagdienstes",
  "filter_summary"
)

cols_available <- intersect(cols_to_keep, colnames(rawdata))
cat("Using", length(cols_available), "of", length(cols_to_keep), "columns\n")
df <- rawdata %>% select(all_of(cols_available))

# --- Pseudonymize clinic IDs FIRST (before sampling) ---
# Map top 15 clinics by volume + rest become numbered "Klinik_16"..
clinic_counts <- sort(table(df$customer_number), decreasing = TRUE)
top15 <- names(clinic_counts[1:15])
clinic_map <- setNames(paste0("Klinik_", sprintf("%02d", seq_along(top15))), top15)

# Map all other clinics to numbered IDs too (16+)
other_clinics <- setdiff(names(clinic_counts), top15)
other_map <- setNames(paste0("Klinik_", sprintf("%02d", 15 + seq_along(other_clinics))), other_clinics)

full_map <- c(clinic_map, other_map)
# NOTE (2026-09-09): as.character() here is load-bearing. If customer_number is a factor,
# `full_map[df$customer_number]` indexes the named vector by the factor's INTEGER LEVEL CODES
# rather than by its labels, so clinics are relabelled in alphabetical order instead of by
# volume. The shipped data/synthetic_rawdata.rds was generated before this was noticed and
# therefore carries the scrambled mapping - see README, 'A bug in this script'.
df$customer_number <- full_map[as.character(df$customer_number)]

# Collapse smaller clinics (keep top 15 individually, group rest into 5 buckets)
bucket_size <- ceiling(length(other_clinics) / 5)
for (i in seq_along(other_clinics)) {
  bucket <- ceiling(i / bucket_size)
  old_id <- paste0("Klinik_", sprintf("%02d", 15 + i))
  new_id <- paste0("Klinik_Ref_", LETTERS[bucket])
  df$customer_number[df$customer_number == old_id] <- new_id
}

cat("Clinics after pseudonymization:", length(unique(df$customer_number)), "\n")
cat("Clinic sizes:\n")
print(sort(table(df$customer_number), decreasing = TRUE)[1:20])

# --- Bootstrap resample to 10K rows ---
syn <- df %>% slice_sample(n = 10000, replace = TRUE)

# --- Perturb continuous columns ---
perturb_numeric <- function(x, noise_sd = 0.1) {
  valid <- !is.na(x) & is.finite(x) & x != 0
  if (sum(valid) == 0) return(x)
  col_sd <- sd(x[valid], na.rm = TRUE)
  if (is.na(col_sd) || col_sd == 0) return(x)
  x[valid] <- x[valid] + rnorm(sum(valid), mean = 0, sd = col_sd * noise_sd)
  x
}

dose_cols <- c("CTDI", "DFP", "DLP", "DLZ")
for (col in intersect(dose_cols, colnames(syn))) {
  syn[[col]] <- perturb_numeric(syn[[col]], noise_sd = 0.15)
  syn[[col]][!is.na(syn[[col]]) & syn[[col]] < 0] <- 0
}

# --- Perturb dates (shift ±0-30 days) ---
date_shift <- sample(-30:30, nrow(syn), replace = TRUE)
syn$b1_int_behandlungsdatum <- syn$b1_int_behandlungsdatum + date_shift
syn$Behandlungsmonat <- as.integer(format(syn$b1_int_behandlungsdatum, "%m"))

# --- Shuffle some categorical columns to break record linkage ---
shuffle_frac <- function(x, frac = 0.1) {
  n <- length(x)
  n_shuffle <- ceiling(n * frac)
  idx <- sample(n, n_shuffle)
  x[idx] <- sample(x[idx])
  x
}
syn$b1_int_region <- shuffle_frac(syn$b1_int_region, 0.15)
syn$Geschlecht <- shuffle_frac(syn$Geschlecht, 0.1)

# --- Ensure correct types ---
syn$Erfolg_computed <- factor(syn$Erfolg_computed,
                               levels = c("Erfolg", "Teilerfolg", "Misserfolg"))
syn$customer_number <- as.character(syn$customer_number)
syn$Intervention <- as.character(syn$Intervention)

cat("\nFinal synthetic data:", nrow(syn), "x", ncol(syn), "\n")
cat("Clinics:", length(unique(syn$customer_number)), "\n")
cat("Interventions:", length(unique(syn$Intervention)), "\n")
cat("Date range:", as.character(range(syn$b1_int_behandlungsdatum, na.rm = TRUE)), "\n")
cat("\nClinic distribution in synthetic:\n")
print(sort(table(syn$customer_number), decreasing = TRUE))

# --- Save ---
saveRDS(syn, "data/synthetic_rawdata.rds")
cat("\nSaved to data/synthetic_rawdata.rds\n")
