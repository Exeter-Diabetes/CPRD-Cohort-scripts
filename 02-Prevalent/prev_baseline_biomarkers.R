
# Finds biomarker values at baseline (index date 01/02/2020) from the clean biomarker tables
# (features/01_biomarkers.R; HbA1c and eGFR from shared/03_diabetes_cohort.R and shared/04_ckd_stages.R)

# Baseline: -2 years to +7 days relative to index date for all except:
## HbA1c: -6 months to +7 days (HbA1c2yrs has same window as other biomarkers)
## Height: mean of all values >= index date

# Closest value to the index date; if several (same day / equidistant days) use minimum test result, except for eGFR - use maximum
# Rules and column names for each biomarker: closest_value() and the pv_* entries in shared/00_config.R

# NB: in treatment response cohort, baseline HbA1c set to missing if occurs before previous treatment change


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Biomarkers: keep today's variables for the comparison (remove after); ACR from separate and eGFR first, HbA1c (2 year value) last, height not included
## Each biomarker: closest value to index date, one narrow table

biomarkers <- closest_biomarkers("prev")

make_baseline <- function(b, ctx) {
  analysis <- an(ctx$cprd, "prev")
  name <- paste0("baseline_biomarkers_interim_", b)
  clean <- an(ctx$cprd, "all_patid")$cached2(paste0("clean_", b, "_medcodes"))
  closest_value(clean, analysis$cached2("index_dates"), cv_entries$pv_base, b) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(biomarkers, make_baseline, ctx = con, n_workers = n_workers, label = "baseline biomarker")


## HbA1c: have 2 year value from above; now add in between 6 months prior and 7 days after index date

baseline_hba1c <- closest_value(an(cprd, "all_patid")$cached2("clean_hba1c_medcodes"), index_dates, cv_entries$pv_hba1c, "hba1c")


## Height - only keep readings at/post-index date, and find mean

baseline_height <- mean_after(an(cprd, "all_patid")$cached2("clean_height_medcodes"), index_dates)


############################################################################################

# Join all baseline values (all patients)

baseline_biomarkers <- index_dates %>%
  select(patid)

for (b in biomarkers) {
  baseline_biomarkers <- baseline_biomarkers %>%
    left_join(analysis$cached2(paste0("baseline_biomarkers_interim_", b)), by="patid")
}

baseline_biomarkers <- baseline_biomarkers %>%
  left_join(baseline_hba1c, by="patid") %>%
  left_join(baseline_height, by="patid") %>%
  analysis$cached2("baseline_biomarkers", unique_indexes="patid")
