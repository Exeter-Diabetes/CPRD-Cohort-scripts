# Index dates for the treatment response cohort: one row per patient and drug start date (drug periods from shared/07_drug_periods.R)
# Read by the other scripts in this folder

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")


############################################################################################

drug_start_stop <- analysis$cached2("drug_start_stop")

index_dates <- drug_start_stop %>%
  distinct(patid, index_date=dstartdate) %>%
  analysis$cached2("index_dates", indexes=c("patid", "index_date"))

#index_dates %>% count()
# FIRST-RUN: fill in (distinct patid / dstartdate in drug_start_stop; <= 6,244,052)
