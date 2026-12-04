
# Index dates (3 years post-diagnosis) for the 3-year cohort: one row per patient with a 3-year index date
# Read by the other 3-year scripts

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "3yr")


############################################################################################

diabetes_cohort <- an(cprd, "all")$cached2("diabetes_cohort")

index_dates <- diabetes_cohort %>%
  filter(!is.na(index_date_3yr)) %>%
  select(patid, index_date=index_date_3yr) %>%
  analysis$cached2("index_dates", unique_indexes="patid")
