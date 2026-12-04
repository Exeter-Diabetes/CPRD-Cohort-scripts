
# Finds dates for diabetes medication and BP medication (for QRISK2 score) scripts in GP records relative to the index date (01/02/2020)
# Uses the clean prescription tables (features/02_medications.R for BP medications and statins; shared/03_diabetes_cohort.R for OHA and insulin)

# Finds earliest pre-index date, latest pre-index date, and earliest post-index date script for each drug


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Define medications
## BP medications and statins: keep today's variables for the comparison (remove after)
## OHA classes (a combination product counts for each of its components) and insulin (insulin prescriptions plus insulin in combination with OHAs) are filtered from the clean OHA and insulin tables

dm_classes <- c(acarbose="Acarbose", dpp4="DPP4", glinide="Glinide", glp1="GLP1", mfn="MFN", sglt2="SGLT2", su="SU", tzd="TZD")

meds <- c(items_for("prev", "meds"), names(dm_classes), "insulin")


############################################################################################

# Find earliest pre-index date, latest pre-index date and first post-index date dates
## One narrow table per medication

make_med <- function(m, ctx) {
  analysis <- an(ctx$cprd, "prev")
  all_patid <- an(ctx$cprd, "all_patid")
  name <- paste0("medications_interim_", m)
  if (m %in% names(dm_classes)) {
    cl <- dm_classes[[m]]
    scripts <- all_patid$cached2("clean_oha_prodcodes") %>%
      filter(drug_class_1==cl | drug_class_2==cl) %>%
      select(patid, date)
  } else if (m == "insulin") {
    scripts <- all_patid$cached2("clean_insulin_prodcodes") %>%
      select(patid, date) %>%
      union_all(all_patid$cached2("clean_oha_prodcodes") %>%
                  filter(drug_class_1=="INS" | drug_class_2=="INS") %>%
                  select(patid, date))
  } else {
    scripts <- all_patid$cached2(paste0("clean_", m, "_prodcodes"))
  }
  code_dates(scripts, analysis$cached2("index_dates"), "patid", out = code_names(code_out$ad_meds, m)) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(meds, make_med, ctx = con, n_workers = n_workers, label = "medication")


# Cache final version
## Calcium channel blocker columns keep their earlier names (the codelist is now ca_channel_blockers)

medications <- index_dates %>%
  select(patid)

for (m in meds) {
  medications <- medications %>%
    left_join(analysis$cached2(paste0("medications_interim_", m)), by="patid")
}

medications <- medications %>%
  rename(pre_index_date_earliest_calcium_channel_blockers=pre_index_date_earliest_ca_channel_blockers,
         pre_index_date_latest_calcium_channel_blockers=pre_index_date_latest_ca_channel_blockers,
         post_index_date_first_calcium_channel_blockers=post_index_date_first_ca_channel_blockers) %>%
  analysis$cached2("medications", unique_indexes="patid")
