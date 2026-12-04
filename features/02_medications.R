
# Cleans non-diabetes medication scripts (GP prescriptions): one long table per medication for all patients (no index dates)
# Raw prescription tables (patid, date) come from 01_raw_pulls.R
# Remove scripts before DOB or after lcd/deregistration

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd


############################################################################################

# Raw table handle: the re-pulled table under the stage prefix if there is one (flagged in 01_raw_pulls.R), else the raw table (stage prefix too with fresh_raw)

raw_handle <- function(cprd, name) {
  a <- an(cprd, "all_patid")
  if (a$tableExists(paste0(a$name, "_", name))) a$cached2(name) else an(cprd, "all_patid", raw = TRUE)$cached2(name)
}


############################################################################################

# Medications used by any cohort
## topical_candidal_meds is used with genital_infection_nonspec in the comorbidity scripts
## Diabetes medications are not made here (clean OHA and insulin tables come from 03_diabetes_cohort.R)

meds <- unique(unlist(lapply(cohorts, items_for, "meds")))

make_clean_med <- function(m, ctx) {
  analysis <- an(ctx$cprd, "all_patid")
  name <- paste0("clean_", m, "_prodcodes")
  raw_handle(ctx$cprd, paste0("raw_", m, "_prodcodes")) %>%
    clean_events(ctx$cprd$tables$validDateLookup, "date") %>%
    analysis$cached2(name, indexes = "patid")
  invisible(name)
}

run_items(meds, make_clean_med, ctx = con, n_workers = n_workers, label = "clean medication")
