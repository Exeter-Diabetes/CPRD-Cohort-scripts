# Longitudinal CKD stages already defined from shared/04_ckd_stages.R
# This script: define baseline CKD stage at index date (3 years post-diagnosis)

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "3yr")


############################################################################################

# Get pointer to longitudinal CKD stage table

ckd_stages_from_algorithm <- an(cprd, "all_patid")$cached2("ckd_stages_from_algorithm")

index_dates <- analysis$cached2("index_dates")


################################################################################################################################

# Merge with index dates to get CKD stages at index date (1 row per patid)
## Pre stage: latest stage up to 7 days after index date
## Post stages: more than 7 days after index date; each stage has its own date + flag so a patient can appear in multiple columns as they progress over time

ckd_stage_at_index(ckd_stages_from_algorithm, index_dates, index = "index_date", style = "ad") %>%
  analysis$cached2("ckd_stages", unique_indexes = "patid")
