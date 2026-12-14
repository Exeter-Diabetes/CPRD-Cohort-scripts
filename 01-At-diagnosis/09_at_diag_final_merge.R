
# Pull together static patient data from all_diabetes_cohort table with biomarker, comorbidity, and sociodemographic (smoking/alcohol) data at the index dates

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "at_diag")


############################################################################################

# Date for table names: fill in the run date, keep the same date when restarting a run

today <- "20261204"
#today <- format(Sys.Date(), "%Y%m%d")


############################################################################################

# Get handles to pre-existing data tables

## Cohort and patient characteristics including death causes
diabetes_cohort <- an(cprd, "all")$cached2("diabetes_cohort")
death_causes <- an(cprd, "all")$cached2("death_causes")

# Deprivation
townsend_score <- an(cprd, "all_patid")$cached2("townsend_score")


## Baseline biomarkers plus CKD stage
baseline_biomarkers <- analysis$cached2("baseline_biomarkers")
ckd_stages <- analysis$cached2("ckd_stages")

## Comorbidities (drop comorbidities that are repeated in composite comorbidities table)
comorbidities <- analysis$cached2("comorbidities") %>%
  select(-c(pre_index_date_earliest_non_severe_retinopathy,
            pre_index_date_latest_non_severe_retinopathy,
            pre_index_date_non_severe_retinopathy,
            post_index_date_first_non_severe_retinopathy,
            pre_index_date_earliest_non_severe_neuropathy,
            pre_index_date_latest_non_severe_neuropathy,
            pre_index_date_non_severe_neuropathy,
            post_index_date_first_non_severe_neuropathy
            ))


## Composite comorbidities (drop components already in the comorbidities table)
microvascular_complications <- analysis$cached2("microvascular_complications_relaxed") %>%
  select(-c(pre_index_date_proliferative_retinopathy, post_index_date_first_proliferative_retinopathy,
            pre_index_date_painful_peripheral_neuropathy, post_index_date_first_painful_peripheral_neuropathy,
            pre_index_date_neuropathic_pain, post_index_date_first_neuropathic_pain,
            pre_index_date_foot_ulcer_infection_ischaemia, post_index_date_first_foot_ulcer_infection_ischaemia,
            pre_index_date_latest_gastroparesis, post_index_date_first_gastroparesis,
            pre_index_date_charcot_foot, post_index_date_first_charcot_foot,
            pre_index_date_lower_limb_amputation, post_index_date_first_lower_limb_amputation,
            pre_index_date_vitreous_and_pre_retinal_haemorrhage, post_index_date_first_vitreous_and_pre_retinal_haemorrhage,
            pre_index_date_blindness_and_visual_impairment, post_index_date_first_blindness_and_visual_impairment))

## eFI
efi <- analysis$cached2("efi")

## Non-diabetes meds
non_diabetes_meds <- analysis$cached2("non_diabetes_meds")

## Smoking status
smoking <- analysis$cached2("smoking")

## Alcohol status
alcohol <- analysis$cached2("alcohol")


############################################################################################

# Bring together and remove if diagnosed before registration or within 90 days after, or if death<=diagnosis date

final_merge <- diabetes_cohort %>%
  filter(!is.na(dm_diag_date) & (is.na(death_date) | death_date>dm_diag_date)) %>%
  select(-c(dm_diag_date_all, dm_diag_age_all)) %>%
  left_join((baseline_biomarkers %>% select(-index_date)), by="patid") %>%
  left_join(ckd_stages, by="patid") %>%
  left_join((comorbidities %>% select(-index_date)), by="patid") %>%
  left_join((efi %>% select(-index_date)), by="patid") %>%
  left_join((non_diabetes_meds %>% select(-index_date)), by="patid") %>%
  left_join(smoking, by="patid") %>%
  left_join(alcohol, by="patid") %>%
  left_join(death_causes, by="patid") %>%
  left_join(townsend_score %>% select(-imd_decile), by = "patid") %>%
  left_join((microvascular_complications %>% select(-index_date)), by = "patid") %>%
  analysis$cached2(paste0("final_", today), unique_indexes="patid")
