
# Defines alcohol status at index date (01/02/2020) from the clean alcohol codes (features/04_smoking_alcohol.R)

# Algorithm described here: https://github.com/Exeter-Diabetes/CPRD-Codelists#alcohol-consumption


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")

clean_alcohol_medcodes <- an(cprd, "all_patid")$cached2("clean_alcohol_medcodes")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Find alcohol status according to algorithm at index date (all patients)
## Codes before index date or up to 7 days after
## Harmful drinker ever (category 3) counts as harmful; otherwise most recent code, if different categories on same day use highest

alcohol_status(clean_alcohol_medcodes, index_dates, base = index_dates %>% select(patid),
               cache = function(x, name) x %>% analysis$cached2(paste0("alcohol_", name), indexes = "patid")) %>%
  analysis$cached2("alcohol", unique_indexes="patid")
