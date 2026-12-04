# Defines smoking status at drug start dates according to both our algorithm, and QRISK2 algorithm (both described here: https://github.com/drkgyoung/Exeter_Diabetes_codelists#smoking)
# Both use same medcodes, but 'smoking' has our categories and 'qrisk_smoking' has QRISK2 categories
# Uses the clean smoking code table (features/03_code_events.R)

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

clean_smoking_medcodes <- an(cprd, "all_patid")$cached2("clean_smoking_medcodes")

drug_start_stop <- analysis$cached2("drug_start_stop")


############################################################################################

# Find smoking status according to both algorithms at drug start dates (all drug periods)
## Codes before drug start date or up to 7 days after
## Our algorithm: most recent code (if both non- and ex-smoker, use ex-smoker; conflicting categories, use next most recent code); non-smoker with any active smoker code before is ex-smoker
## QRISK2: codes within 5 years on the most recent date, testvalue used only with a valid unit; if conflicting categories, use minimum; plus uncoded version of the QRISK2 category

smoking_status(clean_smoking_medcodes, drug_start_stop %>% select(all_of(keys_for$mm$keys)), base = drug_start_stop %>% select(all_of(keys_for$mm$out_keys)),
               keys = keys_for$mm$keys, out_keys = keys_for$mm$out_keys, index_col = keys_for$mm$index_col,
               cache = function(x, name) x %>% analysis$cached2(paste0("smoking_", name), indexes = c("patid", "dstartdate", "drug_substance"))) %>%
  analysis$cached2("smoking", indexes = c("patid", "dstartdate", "drug_substance"))

#analysis$cached2("smoking") %>% count()
#6,244,052
