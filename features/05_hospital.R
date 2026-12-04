
# All non-elective emergency hospital admissions (HES): one long table for all patients (no index dates)
# Cohort scripts find the previous and next admission relative to their own index dates

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "all_patid")


############################################################################################

# All non-elective emergency hospital admission dates
all_emerg_hosp <- cprd$tables$hesHospital %>%
  filter(!is.na(admidate) & !(admimeth %in% c("11", "12", "13"))) %>%
  inner_join(cprd$tables$hesEpisodes, by=c("patid", "spno")) %>%
  filter(eorder==1) %>%
  inner_join(cprd$tables$hesDiagnosisEpi, by=c("patid", "epikey")) %>%
  filter(d_order==1) %>%
  select(patid, emerg_hosp_date=admidate.x, admimeth=admimeth.x, episode_start=epistart.x, diagnosis_code=ICD) %>%
  analysis$cached2("emerg_hosp", indexes="patid")
