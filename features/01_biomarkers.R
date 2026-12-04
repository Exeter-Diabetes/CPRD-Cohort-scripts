
# Cleans all biomarker readings: one long table per biomarker for all patients (no index dates; cohort scripts join their own index dates)
# Raw biomarker tables come from 01_raw_pulls.R; clean HbA1c and eGFR tables are made in 03_diabetes_cohort.R and 04_ckd_stages.R
# Also makes ACR from separate urine albumin and creatinine, all ACR readings combined, and the confirmed high ACR tables used by the cohort scripts

# Clean biomarkers:
## Only keep those within acceptable value limits
## Only keep those with valid unit codes (numunitid)
## If multiple values on the same day, take mean
## Remove those with invalid dates (before DOB or after LCD/deregistration)
## Rules for urine albumin and creatinine, eosinophils, haematocrit and haemoglobin: see clean_biomarker() in 00_functions.R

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

# Biomarkers used by any cohort (HbA1c and eGFR are made in the shared scripts)

biomarkers <- setdiff(unique(unlist(lapply(cohorts, items_for, "biomarkers"))), c("hba1c", "egfr"))

make_clean_biomarker <- function(b, ctx) {
  analysis <- an(ctx$cprd, "all_patid")
  name <- paste0("clean_", b, "_medcodes")
  raw_handle(ctx$cprd, paste0("raw_", b, "_medcodes")) %>%
    clean_biomarker(b, ctx$cprd$tables$validDateLookup) %>%
    analysis$cached2(name, indexes = "patid")
  invisible(name)
}

run_items(biomarkers, make_clean_biomarker, ctx = con, n_workers = n_workers, label = "clean biomarker")


############################################################################################

analysis <- an(cprd, "all_patid")

# Make ACR from separate urine albumin and urine creatinine measurements on the same day
# Then clean values

clean_acr_from_separate_medcodes <- clean_acr_separate(analysis$cached2("clean_albumin_urine_medcodes"),
                                                       analysis$cached2("clean_creatinine_urine_medcodes")) %>%
  analysis$cached2("clean_acr_from_separate_medcodes", indexes = "patid")


# All ACR readings - if both on same day, use value not from separate (no duplicate patid-date combos in either clean_acr_medcodes or clean_acr_from_separate_medcodes tables)

acr_together <- analysis$cached2("clean_acr_medcodes")
acr_separate <- analysis$cached2("clean_acr_from_separate_medcodes")

acr_long <- acr_together %>%
  mutate(source="together") %>%
  union_all((acr_separate %>% mutate(source="separate"))) %>%
  group_by(patid, date) %>%
  mutate(count=n()) %>%
  ungroup() %>%
  filter(count==1 | (count==2 & source=="together")) %>%
  select(patid, date, testvalue) %>%
  analysis$cached2("acr_long", indexes = c("patid", "date"))


############################################################################################

# Confirmed high ACR, rule v1 (at-diagnosis and 3-year cohorts): two consecutive high readings at least 90 days apart, sex-specific thresholds
## One row per confirmation; the cohort scripts keep their own patients and set the pre- and post-index flags

diabetes_cohort <- an(cprd, "all")$cached2("diabetes_cohort")

acr_long_gender <- acr_long %>%
  left_join(
    diabetes_cohort %>% select(patid, gender),
    by = "patid"
  )

acr_confirmed_high <- acr_long_gender %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  # Sex specific ACR thresholds
  mutate(
    threshold = case_when(
      gender == 1L ~ 2.5,
      gender == 2L ~ 3.5,
      TRUE         ~ 3.0 # if gender is missing use > 3
    ),
    acr_high   = testvalue > threshold,
    prev_high  = lag(acr_high),
    prev_date  = lag(date),
    gap_days   = datediff(date, prev_date)
  ) %>%
  # two consecutive highs and at least 90 days apart
  filter(acr_high & prev_high & gap_days >= 90) %>%
  ungroup() %>%
  select(
    patid,
    gender, threshold,
    first_high_date       = prev_date,
    confirm_date_acr_high = date, # second consecutive test as confirmation date
    gap_days
  ) %>%
  distinct() %>%
  analysis$cached2("acr_confirmed_v1", indexes = "patid")


# Confirmed ACR, rule v2 (MASTERMIND): for every reading, the previous and next reading and whether the reading is confirmed
## Confirmed if >=3 and the previous reading is >=3 and up to 730 days earlier, or the next reading is >=3
## Cohort script joins on patid and the date of its baseline ACR

acr_confirmed <- acr_long %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(preacr_previous=ifelse(row_number()==1, NA, lag(testvalue)),
         preacr_previous_date=ifelse(row_number()==1, NA, lag(date)),
         preacr_next = ifelse(row_number()==n(), NA, lead(testvalue)),
         preacr_next_date=ifelse(row_number()==n(), NA, lead(date))) %>%
  ungroup() %>%
  mutate(preacr_confirmed = ifelse(testvalue >= 3 & (preacr_previous >= 3 & datediff(preacr_previous_date, date) <=7 & datediff(preacr_previous_date, date) >= -730 | preacr_next >= 3), TRUE, FALSE)) %>%
  select(patid, date, preacr_confirmed, preacr_previous, preacr_previous_date, preacr_next, preacr_next_date) %>%
  analysis$cached2("acr_confirmed_v2", indexes = c("patid", "date"))
