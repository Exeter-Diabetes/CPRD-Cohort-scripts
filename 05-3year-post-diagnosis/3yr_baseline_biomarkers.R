
# Finds biomarker values at baseline (index date = 3 years post-diagnosis) from the clean biomarker tables
# (features/01_biomarkers.R; HbA1c and eGFR from shared/03_diabetes_cohort.R and shared/04_ckd_stages.R)

# Baseline: -2 years to +7 days relative to index date for all except:
## HbA1c: -6 months to +7 days
## Height: mean of all values >= index date

# NB: in treatment response cohort, baseline HbA1c set to missing if occurs before previous treatment change

# Closest value to the index date; if several (same day / equidistant days) use minimum test result, except for eGFR - use maximum
# Rules and column names for each biomarker: closest_value() and the 3y_* entries in shared/00_config.R


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "3yr")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Biomarkers: keep today's variables for the comparison (remove after); eGFR first, HbA1c last, height not included
## Each biomarker: closest value to index date, one narrow table

biomarkers <- closest_biomarkers("3yr")

make_baseline <- function(b, ctx) {
  analysis <- an(ctx$cprd, "3yr")
  name <- paste0("baseline_biomarkers_interim_", b)
  clean <- an(ctx$cprd, "all_patid")$cached2(paste0("clean_", b, "_medcodes"))
  closest_value(clean, analysis$cached2("index_dates"), if (b == "hba1c") cv_entries$`3y_hba1c` else cv_entries$`3y_base`, b) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(biomarkers, make_baseline, ctx = con, n_workers = n_workers, label = "baseline biomarker")


# Index dates plus all baseline values except HbA1c

baseline_biomarkers <- index_dates

for (b in setdiff(biomarkers, "hba1c")) {
  baseline_biomarkers <- baseline_biomarkers %>%
    left_join(analysis$cached2(paste0("baseline_biomarkers_interim_", b)), by="patid")
}

baseline_biomarkers <- baseline_biomarkers %>%
  analysis$cached2("baseline_biomarkers_interim_pre", unique_indexes="patid")


############################################################################################

# ACR two consecutive high readings (confirmed ACR table: features/01_biomarkers.R)

acr_confirmed_high <- an(cprd, "all_patid")$cached2("acr_confirmed_v1")

# Join ACR readings with index dates
acr_idx <- acr_confirmed_high %>%
  inner_join(baseline_biomarkers %>% select(patid), by = "patid") %>%
  inner_join(index_dates, by = "patid") %>%
  select(patid, index_date, confirm_date_acr_high)

# Create pre and post index date flags
acr_flags <- acr_idx %>%
  group_by(patid) %>%
  summarise(
    preacr_confirmed_earliest =
      min(if_else(confirm_date_acr_high <= index_date, confirm_date_acr_high, as.Date(NA))),
    preacr_confirmed_latest =
      max(if_else(confirm_date_acr_high <= index_date, confirm_date_acr_high, as.Date(NA))),
    postacr_confirmed_earliest =
      min(if_else(confirm_date_acr_high >  index_date, confirm_date_acr_high, as.Date(NA))),
    .groups = "drop"
  ) %>%
  mutate(
    preacr_confirmed  = as.integer(!is.na(preacr_confirmed_earliest)),
    postacr_confirmed = as.integer(!is.na(postacr_confirmed_earliest))
  )

# Join ACR confirmation flags to baseline biomarkers
baseline_biomarkers_acr <- baseline_biomarkers %>%
  left_join(
    acr_flags %>%
      select(
        patid,
        preacr_confirmed,
        preacr_confirmed_earliest,
        preacr_confirmed_latest,
        postacr_confirmed,
        postacr_confirmed_earliest
      ),
    by = "patid"
  ) %>%
  mutate(
    preacr_confirmed  = coalesce(preacr_confirmed, 0L),
    postacr_confirmed = coalesce(postacr_confirmed, 0L)
  )


############################################################################################

### Add in 40% decline in eGFR outcome: both based on single measurement and where confirmed by a second measurement at least 28 days later
### Join index dates with all longitudinal eGFR measurements, and only keep later eGFR measurements which are <=60% of the baseline value
### Those with null eGFR do get dropped

egfr_long <- an(cprd, "all_patid")$cached2("clean_egfr_medcodes")

post_egfr_40_dates <- baseline_biomarkers %>%
  select(patid, index_date, preegfr) %>%
  filter(!is.na(preegfr)) %>%
  left_join(egfr_long, by = "patid") %>%
  filter(datediff(date, index_date) > 0,
         testvalue <= 0.6 * preegfr) %>%
  rename(egfr_40_date = date)

# eGFR 40% decline confirmation: any later eGFR (>= 28 days after first low) also <= 60% of baseline
post_egfr40_decline_confirmed <- post_egfr_40_dates %>%
  select(patid, index_date, preegfr, egfr_40_date) %>%
  inner_join(egfr_long, by = "patid") %>%
  filter(datediff(date, egfr_40_date) >= 28,
         testvalue <= 0.6 * preegfr) %>%
  group_by(patid, index_date) %>%
  summarise(
    postegfr_40_decline_confirmed_earliest = min(date, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(postegfr_40_decline_confirmed = 1L) %>%
  analysis$cached2("postegfr_40_decline_confirmed", indexes="patid")

## confirmed 50% decline in eGFR
post_egfr_50_dates <- baseline_biomarkers %>%
  select(patid, index_date, preegfr) %>%
  filter(!is.na(preegfr)) %>%
  left_join(egfr_long, by = "patid") %>%
  filter(datediff(date, index_date) > 0,
         testvalue <= 0.5 * preegfr) %>%
  rename(egfr_50_date = date)

# eGFR 50% decline confirmation: any later eGFR (>= 28 days after first low) also <= 50% of baseline
post_egfr50_decline_confirmed <- post_egfr_50_dates %>%
  select(patid, index_date, preegfr, egfr_50_date) %>%
  inner_join(egfr_long, by = "patid") %>%
  filter(datediff(date, egfr_50_date) >= 28,
         testvalue <= 0.5 * preegfr) %>%
  group_by(patid, index_date) %>%
  summarise(
    postegfr_50_decline_confirmed_earliest = min(date, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(postegfr_50_decline_confirmed = 1L) %>%
  analysis$cached2("postegfr_50_decline_confirmed", indexes="patid")


# Join eGFR 40% and 50% decline to baseline biomarkers
baseline_biomarkers <- baseline_biomarkers_acr %>%
  left_join(post_egfr40_decline_confirmed, by = c("patid","index_date")) %>%
  left_join(post_egfr50_decline_confirmed, by = c("patid","index_date")) %>%
  mutate(
    postegfr_40_decline_confirmed = coalesce(postegfr_40_decline_confirmed, 0L),
    postegfr_50_decline_confirmed = coalesce(postegfr_50_decline_confirmed, 0L)
  )


############################################################################################

## Height - only keep readings at/post-index date, and find mean

baseline_height <- mean_after(an(cprd, "all_patid")$cached2("clean_height_medcodes"), index_dates)

baseline_biomarkers <- baseline_biomarkers %>%
  left_join(baseline_height, by="patid")


#baseline_biomarkers %>% summarise(missing_bmi = mean(ifelse(is.na(prebmi), 1, 0)), mean_bmi = mean(prebmi, na.rm = TRUE))
# __% missing BMI, mean BMI = __ (fill in at the next run)

# Extend prebmi window - if prebmi is missing take BMI value one year after diagnosis or up to 5 years before diagnosis

bmi_fill <- closest_value(an(cprd, "all_patid")$cached2("clean_bmi_medcodes"), index_dates, cv_entries$`3y_bmi_fill`)

baseline_biomarkers <- baseline_biomarkers %>%
  fill_prebmi(bmi_fill)

#baseline_biomarkers %>% summarise(missing_bmi = mean(ifelse(is.na(prebmi), 1, 0)), mean_bmi = mean(prebmi, na.rm = TRUE))
# % missing BMI after extending window = __%, mean BMI = __ (fill in at the next run)


## Join HbA1c to main table

baseline_hba1c <- analysis$cached2("baseline_biomarkers_interim_hba1c")

baseline_biomarkers <- baseline_biomarkers %>%
  left_join(baseline_hba1c, by="patid") %>%
  analysis$cached2("baseline_biomarkers", unique_indexes="patid")
