# Defines alcohol status at drug start according to our algorithm, described here: https://github.com/Exeter-Diabetes/CPRD-Codelists#alcohol-consumption
# Uses the clean alcohol code table (features/03_code_events.R)

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

clean_alcohol_medcodes <- an(cprd, "all_patid")$cached2("clean_alcohol_medcodes")

drug_start_stop <- analysis$cached2("drug_start_stop")


############################################################################################

# Find alcohol status according to algorithm at drug start dates (all drug periods)
## Codes before drug start date or up to 7 days after
## Harmful drinker (category 3) ever previously; most recent code (if different categories on the same day, use highest)

alcohol_status(clean_alcohol_medcodes, drug_start_stop %>% select(all_of(keys_for$mm$keys)), base = drug_start_stop %>% select(all_of(keys_for$mm$out_keys)),
               keys = keys_for$mm$keys, out_keys = keys_for$mm$out_keys, index_col = keys_for$mm$index_col,
               cache = function(x, name) x %>% analysis$cached2(paste0("alcohol_", name), indexes = c("patid", "dstartdate", "drug_substance"))) %>%
  analysis$cached2("alcohol", indexes = c("patid", "dstartdate", "drug_substance"))

#analysis$cached2("alcohol") %>% count()
#6,244,052
