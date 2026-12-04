
# Finds earliest pre-index date, latest pre-index date, and earliest post-index date script for each non-diabetes medication, relative to index date (diagnosis date)
# Uses the clean prescription tables (features/02_medications.R)

# First post-index date script is the earliest script on any date (not only after the index date)


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "at_diag")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Medications: keep today's variables for the comparison (remove after)

meds <- items_for("at_diag", "meds")

make_med <- function(m, ctx) {
  analysis <- an(ctx$cprd, "at_diag")
  name <- paste0("non_diabetes_meds_int_", m)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", m, "_prodcodes")), analysis$cached2("index_dates"), "patid",
             out = code_names(code_out$ad_meds, m), post_after = NULL) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(meds, make_med, ctx = con, n_workers = n_workers, label = "medication")


# Cache final version

non_diabetes_meds <- index_dates

for (m in meds) {
  non_diabetes_meds <- non_diabetes_meds %>%
    left_join(analysis$cached2(paste0("non_diabetes_meds_int_", m)), by="patid")
}

non_diabetes_meds <- non_diabetes_meds %>%
  analysis$cached2("non_diabetes_meds", unique_indexes="patid")
