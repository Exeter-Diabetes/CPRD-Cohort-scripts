# Longitudinal CKD stages already defined in shared/04_ckd_stages.R
# This script: define baseline CKD stage at each drug start date

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

drug_start_stop <- analysis$cached2("drug_start_stop")


############################################################################################

# Get pointer to longitudinal CKD stage table

ckd_stages_from_algorithm <- an(cprd, "all_patid")$cached2("ckd_stages_from_algorithm")


################################################################################################################################

# Merge with CKD stages (1 row per patid) to get CKD stages at drug start (1 row per drug period)

ckd_stage_at_index(ckd_stages_from_algorithm, drug_start_stop %>% select(patid, dstartdate, drug_class, drug_substance, drug_instance), index = "dstartdate", style = "mm", out_keys = keys_for$mm$out_keys) %>%
  analysis$cached2("ckd_stages", indexes=c("patid", "dstartdate", "drug_substance"))

#analysis$cached2("ckd_stages") %>% count()
#6,244,052
