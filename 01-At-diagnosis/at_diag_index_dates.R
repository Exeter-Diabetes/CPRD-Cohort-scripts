
# Index dates (diagnosis dates) for the at-diagnosis cohort: one row per patient with a diagnosis date
# Read by the other at-diagnosis scripts

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "at_diag")


############################################################################################

diabetes_cohort <- an(cprd, "all")$cached2("diabetes_cohort")

index_dates <- diabetes_cohort %>%
  filter(!is.na(dm_diag_date)) %>%
  select(patid, index_date=dm_diag_date) %>%
  analysis$cached2("index_dates", unique_indexes="patid")
