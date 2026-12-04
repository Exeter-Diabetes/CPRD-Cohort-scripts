
# Finds dates for comorbidity code occurrences in GP and HES records relative to index dates (diagnosis dates)
# Uses the clean code tables (features/03_code_events.R); the next and previous emergency admissions are found here from the HES tables

# Finds earliest and latest pre-index date occurrence, and earliest post-index date occurrence for each comorbidity

# Plus binary 'is there a pre-index date occurrence?' variables


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "at_diag")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Define comorbidities: keep today's variables for the comparison (remove after)
## Frailty by severity, primary cause hospitalisation (heart failure, incident MI, incident stroke) and family history of diabetes positive / negative
## replace frailty_simple / fh_diabetes and come first, so tables for later comorbidities keep their place in the list
## Leave amputation and family history of diabetes for now as need to be processed differently

comorbids <- items_for("at_diag", "comorbidities")

comorbids <- c("frailty_mild", "frailty_moderate", "frailty_severe", "primary_hhf", "primary_incident_mi", "primary_incident_stroke",
               setdiff(comorbids, c("frailty_simple", "fh_diabetes", "hosp_cause_majoramputation", "hosp_cause_minoramputation")))


############################################################################################

# Find earliest pre-index date, latest pre-index date and first post-index date dates
## One narrow table per comorbidity

# column names use this name for the bipolar / schizophrenia code list
column_name <- function(i) ifelse(i == "qresearch_bipolardepressionorschizophrenia", "qresearch_bipolarschiz", i)

make_comorbidity <- function(i, ctx) {
  analysis <- an(ctx$cprd, "at_diag")
  short_i <- short_of(i)
  name <- paste0("comorbidities_interim_", short_i)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", short_i, "_codes")), analysis$cached2("index_dates"), "patid",
             out = code_names(code_out$ad_comorb, column_name(i))) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(comorbids, make_comorbidity, ctx = con, n_workers = n_workers, label = "comorbidity")


# Join the tables in groups to stay under the MySQL limit on joined tables

comorbidities <- index_dates

for (g in seq_len(ceiling(length(comorbids) / 20))) {
  grp <- comorbids[((g - 1) * 20 + 1):min(g * 20, length(comorbids))]
  grp_table <- analysis$cached2(paste0("comorbidities_interim_", short_of(grp[1])))
  for (i in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("comorbidities_interim_", short_of(i))), by="patid")
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("comorbidities_group_", g), unique_indexes="patid")
  comorbidities <- comorbidities %>% left_join(grp_table, by="patid")
}


############################################################################################

# Make separate tables for amputation and fh_diabetes as need to combine 2 x amputation codes / combine positive and negative fh_diabetes codes first

clean_codes_table <- function(i) an(cprd, "all_patid")$cached2(paste0("clean_", short_of(i), "_codes"))

## Amputation variable - use earliest of hosp_cause_majoramputation and hosp_cause_minoramputation

amputation <- clean_codes_table("hosp_cause_majoramputation") %>% union_all(clean_codes_table("hosp_cause_minoramputation"))

amputation_outcome <- code_dates(amputation, index_dates, "patid", out = code_names(code_out$ad_comorb, "amputation")) %>%
  select(patid, pre_index_date_earliest_amputation, pre_index_date_latest_amputation, post_index_date_first_amputation, pre_index_date_amputation) %>%
  analysis$cached2("comorbidities_interim_amputation_outcome", unique_indexes="patid")


## Family history of diabetes - binary variable or missing

fh_diabetes_positive_latest <- clean_codes_table("fh_diabetes_positive") %>%
  pre_index(index_dates) %>%
  group_by(patid) %>%
  summarise(fh_diabetes_positive_latest=max(date, na.rm=TRUE)) %>%
  ungroup()

fh_diabetes_negative_latest <- clean_codes_table("fh_diabetes_negative") %>%
  pre_index(index_dates) %>%
  group_by(patid) %>%
  summarise(fh_diabetes_negative_latest=max(date, na.rm=TRUE)) %>%
  ungroup()

fh_diabetes <- index_dates %>%
  left_join(fh_diabetes_positive_latest, by="patid") %>%
  left_join(fh_diabetes_negative_latest, by="patid") %>%
  mutate(fh_diabetes=ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest==fh_diabetes_negative_latest, NA,
                            ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest>fh_diabetes_negative_latest, 1L,
                                   ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest<fh_diabetes_negative_latest, 0L,
                                          ifelse(!is.na(fh_diabetes_positive_latest) & is.na(fh_diabetes_negative_latest), 1L,
                                                 ifelse(is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest), 0L, NA)))))) %>%
  select(patid, index_date, fh_diabetes) %>%
  analysis$cached2("comorbidities_interim_fh_diabetes", unique_indexes="patid")

############################################################################################

# Add next non-elective hospital admission (post diag date)

next_hosp_admi <- index_dates %>%
  inner_join(cprd$tables$hesHospital, by="patid") %>%
  filter(!is.na(admidate) & admidate>index_date & admimeth!="11" & admimeth!="12" & admimeth!="13") %>%
  group_by(patid) %>%
  mutate(earliest_spell=min(spno, na.rm=TRUE)) %>% #have confirmed that lower spell number = earlier spell
  filter(spno==earliest_spell) %>%
  ungroup() %>%
  inner_join(cprd$tables$hesEpisodes, by=c("patid", "spno")) %>%
  filter(eorder==1) %>% #for episode, use episode order number to identify epikey of earliest episode within spell
  inner_join(cprd$tables$hesDiagnosisEpi, by=c("patid", "epikey")) %>%
  filter(d_order==1) %>%
  select(patid, index_date, postdiag_first_emergency_hosp=epistart.x, postdiag_first_emergency_hosp_cause=ICD) %>%
  analysis$cached2("next_hosp_admi", unique_indexes="patid")


# Add previous non-elective hospital admission (pre diag date)
pre_emerg_events <- index_dates %>%
  inner_join(cprd$tables$hesHospital, by = "patid") %>%
  filter(
    !is.na(admidate),
    admidate < index_date,
    datediff(admidate, index_date) >= !!(-win$prior_emerg),
    !(admimeth %in% c("11", "12", "13"))
  ) %>%
  group_by(patid, index_date) %>%
  summarise(
    pre_index_date_earliest_emerg_hosp = min(admidate, na.rm = TRUE),
    pre_index_date_latest_emerg_hosp   = max(admidate, na.rm = TRUE),
    .groups = "drop"
  )

pre_emerg_hosp <- index_dates %>%
  left_join(pre_emerg_events, by = c("patid", "index_date")) %>%
  mutate(
    pre_index_date_emerg_hosp =
      as.integer(!is.na(pre_index_date_earliest_emerg_hosp))
  ) %>%
  analysis$cached2("pre_emerg_hosp", unique_indexes = "patid")



############################################################################################

# Rename severe retinopathy columns to proliferative retinopathy.
# severe_retinopathy will be created in 'at_diag_composite_comorbidities' and be a composite
# of multiple severe retinopathy outcomes
comorbidities <- comorbidities %>%
  rename(
    pre_index_date_earliest_proliferative_retinopathy = pre_index_date_earliest_severe_retinopathy,
    pre_index_date_latest_proliferative_retinopathy   = pre_index_date_latest_severe_retinopathy,
    pre_index_date_proliferative_retinopathy          = pre_index_date_severe_retinopathy,
    post_index_date_first_proliferative_retinopathy   = post_index_date_first_severe_retinopathy
  )



# Join together interim_comorbidity_table with amputation, family history of diabetes and hospital admission tables

comorbidities <- comorbidities %>%
  left_join(amputation_outcome, by="patid") %>%
  left_join((fh_diabetes %>% select(-index_date)), by="patid") %>%
  left_join((next_hosp_admi %>% select(-index_date)), by="patid") %>%
  left_join((pre_emerg_hosp %>% select(-index_date)), by="patid") %>%
  analysis$cached2("comorbidities", unique_indexes="patid")
