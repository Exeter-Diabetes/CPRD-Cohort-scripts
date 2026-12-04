
# Index dates for the prevalent cohort: every patient in the patient table, index date 01/02/2020 for all
# Read by the other prevalent scripts; the cohort itself (diagnosed, registered, with HES records) is defined in prev_final_merge

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")

prev_index_date <- as.Date("2020-02-01")


############################################################################################

index_dates <- cprd$tables$patient %>%
  select(patid) %>%
  mutate(index_date=as.Date(!!as.character(prev_index_date))) %>%
  analysis$cached2("index_dates", unique_indexes="patid")
