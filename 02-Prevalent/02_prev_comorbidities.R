
# Finds dates for comorbidity code occurrences in GP and HES records relative to the index date (01/02/2020)
# Uses the clean code tables (features/03_code_events.R)

# Finds earliest and latest pre-index date occurrence, and earliest post-index date occurrence for each comorbidity

# Plus binary 'is there a pre-index date occurrence?' variables


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "prev")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Define comorbidities: keep today's variables for the comparison (remove after)
## Frailty by severity and primary cause hospitalisation for heart failure replace frailty_simple and come first
## Comorbidities with no codes in the codelist version (no sources_of() result) are not made

comorbids <- items_for("prev", "comorbidities")

comorbids <- c("frailty_mild", "frailty_moderate", "frailty_severe", "primary_hhf", setdiff(comorbids, "frailty_simple"))

comorbids <- comorbids[vapply(comorbids, function(i) length(sources_of(i, con$codes)) > 0, TRUE)]


############################################################################################

# Find earliest pre-index date, latest pre-index date and first post-index date dates
## One narrow table per comorbidity

make_comorbidity <- function(i, ctx) {
  analysis <- an(ctx$cprd, "prev")
  short_i <- short_of(i)
  name <- paste0("comorbidities_interim_", short_i)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", short_i, "_codes")), analysis$cached2("index_dates"), "patid",
             out = code_names(code_out$ad_comorb, i)) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(comorbids, make_comorbidity, ctx = con, n_workers = n_workers, label = "comorbidity")


# Join the tables in groups to stay under the MySQL limit on joined tables

comorbidities <- index_dates %>%
  select(patid)

for (g in seq_len(ceiling(length(comorbids) / 20))) {
  grp <- comorbids[((g - 1) * 20 + 1):min(g * 20, length(comorbids))]
  grp_table <- analysis$cached2(paste0("comorbidities_interim_", short_of(grp[1])))
  for (i in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("comorbidities_interim_", short_of(i))), by="patid")
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("comorbidities_group_", g), unique_indexes="patid")
  comorbidities <- comorbidities %>% left_join(grp_table, by="patid")
}

comorbidities <- comorbidities %>% analysis$cached2("comorbidities", unique_indexes="patid")
