# Finds dates for comorbidity code occurrences in GP and HES records relative to drug start dates
# Uses the clean code tables (features/03_code_events.R); the drug start dates are the distinct dates in mm_index_dates, results are joined back to the drug periods
# Then finds earliest predrug, latest predrug, and earliest postdrug occurrence for each comorbidity
# Plus binary 'is there a predrug occurrence?' variables
# Also find binary yes/no whether they had hospital admission in previous year to drug start, and when first postdrug hospital admission was for any cause, and what this cause is (ICD-10 code)


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

index_dates <- analysis$cached2("index_dates")

drug_start_stop <- analysis$cached2("drug_start_stop")

prev_year_admission <- 365   # admission in the previous year: more than 0 and fewer than this many days before drug start


############################################################################################

# Define comorbidities: keep today's variables for the comparison (remove after)
## Frailty by severity, primary cause hospitalisation (heart failure, incident MI, incident stroke) and family history of diabetes positive / negative
## replace frailty_simple / fh_diabetes and come first, so tables for later comorbidities keep their place in the list
## Leave genital_infection_nonspec, amputation and family history of diabetes for now as need to be processed differently

comorbids <- items_for("mm", "comorbidities")

comorbids <- c("frailty_mild", "frailty_moderate", "frailty_severe", "primary_hhf", "primary_incident_mi", "primary_incident_stroke",
               setdiff(comorbids, c("frailty_simple", "fh_diabetes", "genital_infection_nonspec", "hosp_cause_majoramputation", "hosp_cause_minoramputation")))


############################################################################################

# Find earliest predrug date, latest predrug date and first postdrug date (per distinct drug start date)
## One narrow table per comorbidity: same columns as the archived script, in the order earliest, latest, first post, then the binary variable

make_comorbidity <- function(i, ctx) {
  analysis <- an(ctx$cprd, "mm")
  short_i <- short_of(i)
  name <- paste0("comorbidities_interim_", short_i)
  out <- code_names(code_out$mm_comorb, i)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", short_i, "_codes")), analysis$cached2("index_dates"), c("patid", "index_date"), out = out) %>%
    select(patid, index_date, all_of(unname(out[c("earliest", "latest", "post", "flag")]))) %>%
    analysis$cached2(name, indexes=c("patid", "index_date"))
  invisible(name)
}

run_items(comorbids, make_comorbidity, ctx = con, n_workers = n_workers, label = "comorbidity")


# Join the tables in groups to stay under the MySQL limit on joined tables

comorbidities <- index_dates

for (g in seq_len(ceiling(length(comorbids) / 20))) {
  grp <- comorbids[((g - 1) * 20 + 1):min(g * 20, length(comorbids))]
  grp_table <- analysis$cached2(paste0("comorbidities_interim_", short_of(grp[1])))
  for (i in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("comorbidities_interim_", short_of(i))), by=c("patid", "index_date"))
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("comorbidities_group_", g), indexes=c("patid", "index_date"))
  comorbidities <- comorbidities %>% left_join(grp_table, by=c("patid", "index_date"))
}

# Drug periods with the values of their drug start date

comorbidities <- drug_start_stop %>%
  select(patid, dstartdate, drug_class, drug_substance, drug_instance) %>%
  left_join(comorbidities, by=c("patid", "dstartdate"="index_date"))


############################################################################################

# Make separate tables for genital infection, amputation and fh_diabetes as need to combine 2 x amputation codes / combine positive and negative fh_diabetes codes first

clean_codes_table <- function(i) an(cprd, "all_patid")$cached2(paste0("clean_", short_of(i), "_codes"))

## Unspecific GI variable - have to have genital_infection_nonspec medcode and topical_candidal_meds prodcode on same day

unspecific_gi_events <- clean_codes_table("genital_infection_nonspec") %>%
  inner_join(an(cprd, "all_patid")$cached2("clean_topical_candidal_meds_prodcodes") %>% select(patid, topical_candidal_meds_date=date), by="patid") %>%
  filter(date==topical_candidal_meds_date) %>%
  select(-topical_candidal_meds_date)

out <- code_names(code_out$mm_comorb, "unspecific_gi")
unspecific_gi <- code_dates(unspecific_gi_events, index_dates, c("patid", "index_date"), out = out) %>%
  select(patid, index_date, all_of(unname(out[c("earliest", "latest", "post", "flag")]))) %>%
  analysis$cached2("comorbidities_interim_unspecific_gi", indexes=c("patid", "index_date"))


## Amputation variable - use earliest of hosp_cause_majoramputation and hosp_cause_minoramputation

amputation <- clean_codes_table("hosp_cause_majoramputation") %>% union_all(clean_codes_table("hosp_cause_minoramputation"))

out <- code_names(code_out$mm_comorb, "amputation")
amputation_outcome <- code_dates(amputation, index_dates, c("patid", "index_date"), out = out) %>%
  select(patid, index_date, all_of(unname(out[c("earliest", "latest", "post", "flag")]))) %>%
  analysis$cached2("comorbidities_interim_amputation_outcome", indexes=c("patid", "index_date"))


## Family history of diabetes - binary variable or missing

fh_diabetes_positive_latest <- clean_codes_table("fh_diabetes_positive") %>%
  pre_index(index_dates) %>%
  group_by(patid, index_date) %>%
  summarise(fh_diabetes_positive_latest=max(date, na.rm=TRUE)) %>%
  ungroup()

fh_diabetes_negative_latest <- clean_codes_table("fh_diabetes_negative") %>%
  pre_index(index_dates) %>%
  group_by(patid, index_date) %>%
  summarise(fh_diabetes_negative_latest=max(date, na.rm=TRUE)) %>%
  ungroup()

fh_diabetes <- index_dates %>%
  left_join(fh_diabetes_positive_latest, by=c("patid", "index_date")) %>%
  left_join(fh_diabetes_negative_latest, by=c("patid", "index_date")) %>%
  mutate(fh_diabetes=ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest==fh_diabetes_negative_latest, NA,
                            ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest>fh_diabetes_negative_latest, 1L,
                                   ifelse(!is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest) & fh_diabetes_positive_latest<fh_diabetes_negative_latest, 0L,
                                          ifelse(!is.na(fh_diabetes_positive_latest) & is.na(fh_diabetes_negative_latest), 1L,
                                                 ifelse(is.na(fh_diabetes_positive_latest) & !is.na(fh_diabetes_negative_latest), 0L, NA)))))) %>%
  select(patid, index_date, fh_diabetes) %>%
  analysis$cached2("comorbidities_interim_fh_diabetes", indexes=c("patid", "index_date"))


############################################################################################

# Drug start dates (one row per patient and date) for the hospital admission and referral tables

period_dates <- index_dates %>%
  select(patid, dstartdate=index_date)

# Make separate table for whether hospital admission in previous year to drug start, and with first postdrug emergency hospitalisation for any cause, and what this cause is
## Admimeth never missing in hesHospital

hosp_admi_prev_year <- period_dates %>%
  inner_join(cprd$tables$hesPrimaryDiagHosp, by="patid") %>%
  filter(!is.na(admidate) & datediff(dstartdate, admidate)<!!prev_year_admission & datediff(dstartdate, admidate)>0) %>%
  group_by(patid, dstartdate) %>%
  summarise(hosp_admission_prev_year=1L, .groups = "drop")

hosp_admi_prev_year_count <- period_dates %>%
  inner_join(cprd$tables$hesPrimaryDiagHosp, by="patid") %>%
  filter(!is.na(admidate) & datediff(dstartdate, admidate)<!!prev_year_admission & datediff(dstartdate, admidate)>0) %>%
  group_by(patid, dstartdate) %>%
  summarise(hosp_admission_prev_year_count=n()) %>%
  ungroup()

# Pre drug initiation latest hospital admission
prev_hosp_admi <- period_dates %>%
  inner_join(cprd$tables$hesHospital, by = c("patid")) %>%
  filter(!is.na(admidate) & admidate <= dstartdate & admimeth!="11" & admimeth!="12" & admimeth!="13") %>%
  group_by(patid, dstartdate) %>%
  mutate(latest_spell = max(spno, na.rm = TRUE)) %>% # have confirmed that highest spell number = latest spell
  filter(spno==latest_spell) %>%
  ungroup() %>%
  inner_join(cprd$tables$hesEpisodes, by=c("patid", "spno")) %>%
  filter(eorder==1) %>% #for episode, use episode order number to identify epikey of earliest episode within spell
  inner_join(cprd$tables$hesDiagnosisEpi, by=c("patid", "epikey")) %>%
  filter(d_order==1) %>%
  select(patid, dstartdate, predrug_latest_emergency_hosp=epistart.x, predrug_latest_emergency_hosp_cause=ICD)

# Can have multiple episodes and multiple spells starting on same date - need first episode of first spell
next_hosp_admi <- period_dates %>%
  inner_join(cprd$tables$hesHospital, by="patid") %>%
  filter(!is.na(admidate) & admidate>dstartdate & admimeth!="11" & admimeth!="12" & admimeth!="13") %>%
  group_by(patid, dstartdate) %>%
  mutate(earliest_spell=min(spno, na.rm=TRUE)) %>% #have confirmed that lower spell number = earlier spell
  filter(spno==earliest_spell) %>%
  ungroup() %>%
  inner_join(cprd$tables$hesEpisodes, by=c("patid", "spno")) %>%
  filter(eorder==1) %>% #for episode, use episode order number to identify epikey of earliest episode within spell
  inner_join(cprd$tables$hesDiagnosisEpi, by=c("patid", "epikey")) %>%
  filter(d_order==1) %>%
  select(patid, dstartdate, postdrug_first_emergency_hosp=epistart.x, postdrug_first_emergency_hosp_cause=ICD)


hosp_admi <- period_dates %>%
  left_join(hosp_admi_prev_year, by=c("patid", "dstartdate")) %>%
  left_join(hosp_admi_prev_year_count, by=c("patid", "dstartdate")) %>%
  left_join(next_hosp_admi, by=c("patid", "dstartdate")) %>%
  left_join(prev_hosp_admi, by = c("patid", "dstartdate")) %>%
  analysis$cached2("comorbidities_interim_hosp_admi", indexes=c("patid", "dstartdate"))


# Latest predrug urgent referral from the referrals table
prev_urgent_referrals <- period_dates %>%
  inner_join(
    cprd$tables$refUrgency %>%
      filter(description == "Urgent") %>% # making sure it is only urgent
      select(-description) %>%
      left_join(
        cprd$tables$referral %>%
          select(patid, obsid, refurgencyid), by = c("refurgencyid")
      ) %>% 
      select(-refurgencyid) %>%
      left_join(
        cprd$tables$observation %>% 
          select(patid, obsid, obsdate), by = c("patid", "obsid")
      ) %>%
      select(-obsid), by = c("patid")
  ) %>%
  filter(!is.na(obsdate) & obsdate <= dstartdate) %>%
  group_by(patid, dstartdate) %>%
  mutate(latest_ref = max(obsdate, na.rm = TRUE)) %>% # have confirmed that highest ref number = latest ref
  filter(obsdate == latest_ref) %>%
  ungroup() %>%
  # This distinct was added to ensure only one row per patid-dstartdate. 
  #  The rows have already been thinned to be only the most recent pre drug but a patient
  #  could have multiple referrals in one day. If the specific test being referred is important,
  #  then this line might need to be changed.
  distinct() %>%
  select(patid, dstartdate, predrug_latest_urgent_ref = obsdate)


referrals <- period_dates %>%
  left_join(prev_urgent_referrals, by = c("patid", "dstartdate")) %>%
  analysis$cached2("comorbidities_interim_referrals", indexes = c("patid", "dstartdate"))

############################################################################################

# Join together interim_comorbidity_table with unspecific_gi, amputation, family history of diabetes and hospital admission tables
### Also rename genital_infection to medspecific_gi

comorbidities <- comorbidities %>%
  left_join(unspecific_gi, by=c("patid", "dstartdate"="index_date")) %>%
  rename(predrug_earliest_medspecific_gi=predrug_earliest_genital_infection,
         predrug_latest_medspecific_gi=predrug_latest_genital_infection,
         postdrug_first_medspecific_gi=postdrug_first_genital_infection,
         predrug_medspecific_gi=predrug_genital_infection) %>%
  left_join(amputation_outcome, by=c("patid", "dstartdate"="index_date")) %>%
  left_join(fh_diabetes, by=c("patid", "dstartdate"="index_date")) %>%
  left_join(hosp_admi, by=c("patid", "dstartdate")) %>%
  left_join(referrals, by=c("patid", "dstartdate")) %>%
  analysis$cached2("comorbidities", indexes=c("patid", "dstartdate", "drug_substance"))

#comorbidities %>% count()
#6,244,052
