
# Defines smoking status at index date (3 years post-diagnosis) from the clean smoking codes (features/04_smoking_alcohol.R)

# Both our algorithm, and QRISK2 algorithm (both described here: https://github.com/Exeter-Diabetes/CPRD-Codelists#smoking)

# Both use same medcodes, but 'smoking' has our categories and 'qrisk_smoking' has QRISK2 categories


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "3yr")

clean_smoking_medcodes <- an(cprd, "all_patid")$cached2("clean_smoking_medcodes")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Find smoking status according to both algorithms at index date (all patients in the patient table)
## Codes before index date or up to 7 days after
## Our algorithm: most recent code (if both non- and ex-smoker, use ex-smoker; conflicting categories, use next most recent code); non-smoker with any active smoker code before is ex-smoker
## QRISK2: codes within 5 years on the most recent date, testvalue used only with a valid unit; if conflicting categories, use minimum; plus uncoded version of the QRISK2 category

smoking_status(clean_smoking_medcodes, index_dates, base = cprd$tables$patient %>% select(patid),
               cache = function(x, name) x %>% analysis$cached2(paste0("smoking_", name), indexes = "patid")) %>%
  analysis$cached2("smoking", unique_indexes="patid")
