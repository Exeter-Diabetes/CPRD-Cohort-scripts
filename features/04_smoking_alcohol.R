
# Cleans smoking and alcohol code occurrences in GP records: one long table each for all patients (no index dates)
# Raw tables come from 01_raw_pulls.R

# Smoking: keep testvalue, numunitid and medcodeid - need for QRISK2
# Remove duplicates for patid, date, 2 x categories and testvalue

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "all_patid")


############################################################################################

# Raw table handle: the re-pulled table under the stage prefix if there is one (flagged in 01_raw_pulls.R), else the raw table (stage prefix too with fresh_raw)

raw_handle <- function(cprd, name) {
  a <- an(cprd, "all_patid")
  if (a$tableExists(paste0(a$name, "_", name))) a$cached2(name) else an(cprd, "all_patid", raw = TRUE)$cached2(name)
}

## Check codelists are identical
#con$codes$smoking %>% count()          #198
#con$codes$qrisk2_smoking %>% count()   #198
#con$codes$smoking %>% inner_join(con$codes$qrisk2_smoking, by="medcodeid") %>% count()  #198

raw_smoking_medcodes <- raw_handle(cprd, "raw_smoking_medcodes")
raw_alcohol_medcodes <- raw_handle(cprd, "raw_alcohol_medcodes")


############################################################################################

# Clean: remove if before DOB or after lcd/deregistration

clean_smoking_medcodes <- raw_smoking_medcodes %>%
  inner_join(cprd$tables$validDateLookup, by="patid") %>%
  filter(obsdate>=min_dob & obsdate<=gp_end_date) %>%
  select(patid, date=obsdate, medcodeid, smoking_cat, qrisk2_smoking_cat, testvalue, numunitid) %>%
  distinct() %>%
  analysis$cached2("clean_smoking_medcodes", indexes="patid")

clean_alcohol_medcodes <- raw_alcohol_medcodes %>%
  inner_join(cprd$tables$validDateLookup, by="patid") %>%
  filter(obsdate>=min_dob & obsdate<=gp_end_date) %>%
  select(patid, date=obsdate, alcohol_cat) %>%
  distinct() %>%
  analysis$cached2("clean_alcohol_medcodes", indexes="patid")
