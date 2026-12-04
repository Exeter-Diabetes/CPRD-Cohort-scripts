# Finds dates for non-diabetes medication prescriptions relative to drug start dates
# Uses the clean prescription tables (features/03_code_events.R); dates are found at the distinct drug start dates (mm_index_dates) and joined back to the drug periods
# Then finds earliest predrug, latest predrug, and earliest postdrug prescription for each medication

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

index_dates <- analysis$cached2("index_dates")

drug_start_stop <- analysis$cached2("drug_start_stop")


############################################################################################

# Medications: keep today's variables for the comparison (remove after)
## Remove topical_candidal_meds as needs to be used in combination with genital_infection_nonspec (see 04_mm_comorbidities.R)

meds <- setdiff(items_for("mm", "meds"), "topical_candidal_meds")

make_med <- function(m, ctx) {
  analysis <- an(ctx$cprd, "mm")
  name <- paste0("non_diabetes_meds_interim_", m)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", m, "_prodcodes")), analysis$cached2("index_dates"), c("patid", "index_date"),
             out = code_names(code_out$mm_meds, m)) %>%
    select(patid, index_date, all_of(unname(code_names(code_out$mm_meds, m)[c("earliest", "latest", "post")]))) %>%
    analysis$cached2(name, indexes=c("patid", "index_date"))
  invisible(name)
}

run_items(meds, make_med, ctx = con, n_workers = n_workers, label = "medication")


# Cache final version and rename definite_genital_infection_meds to prodspecific_gi

non_diabetes_meds <- index_dates

for (g in seq_len(ceiling(length(meds) / 20))) {
  grp <- meds[((g - 1) * 20 + 1):min(g * 20, length(meds))]
  grp_table <- analysis$cached2(paste0("non_diabetes_meds_interim_", grp[1]))
  for (m in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("non_diabetes_meds_interim_", m)), by=c("patid", "index_date"))
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("non_diabetes_meds_group_", g), indexes=c("patid", "index_date"))
  non_diabetes_meds <- non_diabetes_meds %>% left_join(grp_table, by=c("patid", "index_date"))
}

non_diabetes_meds <- drug_start_stop %>%
  select(patid, dstartdate, drug_class, drug_substance, drug_instance) %>%
  left_join(non_diabetes_meds, by=c("patid", "dstartdate"="index_date")) %>%
  rename(predrug_earliest_prodspecific_gi=predrug_earliest_definite_genital_infection_meds,
         predrug_latest_prodspecific_gi=predrug_latest_definite_genital_infection_meds,
         postdrug_first_prodspecific_gi=postdrug_first_definite_genital_infection_meds) %>%
  analysis$cached2("non_diabetes_meds", indexes=c("patid", "dstartdate", "drug_substance"))

#non_diabetes_meds %>% count()
#6,244,052
