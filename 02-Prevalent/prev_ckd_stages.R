# Longitudinal CKD stages already defined from shared/04_ckd_stages.R
# This script: define baseline CKD stage at index date (01/02/2020)

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")


############################################################################################

# Get pointer to longitudinal CKD stage table

ckd_stages_from_algorithm <- an(cprd, "all_patid")$cached2("ckd_stages_from_algorithm")

index_dates <- analysis$cached2("index_dates")


################################################################################################################################

# Merge with CKD stages (1 row per patid, all patients)
## Pre stage: latest stage up to 7 days after index date

ckd_stage_at_index(ckd_stages_from_algorithm, index_dates, index = "index_date", style = "pv") %>%
  analysis$cached2("ckd_stages", unique_indexes = "patid")
