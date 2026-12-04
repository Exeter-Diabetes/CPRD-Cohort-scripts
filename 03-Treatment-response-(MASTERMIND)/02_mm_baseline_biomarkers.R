# Finds biomarker values at baseline (drug start dates) from the clean biomarker tables
# (features/01_biomarkers.R; HbA1c and eGFR from shared/03_diabetes_cohort.R and shared/04_ckd_stages.R)
# Drug start dates come with timetochange_class and timetoaddrem_class from mm_combo_start_stop - needed for working out response biomarkers in 03_mm_response_biomarkers.R

# Baseline: -2 years to +7 days relative to drug start for all except:
## HbA1c: -6 months to +7 days, and excludes any before timeprevcombo
## Height: mean of all values >= drug start

# Closest value to the drug start date; if several use minimum test result, except for eGFR - use maximum
# Rules and column names for each biomarker: closest_value() and the mm_* entries below


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

drug_start_stop <- analysis$cached2("drug_start_stop")

combo_start_stop <- analysis$cached2("combo_start_stop")


############################################################################################

## Closest-value entries for this script (base entry cv_base / cv_mk() in shared/00_config.R)

mm_prehba1c_min <- -183   # prehba1c / prehba1c_cens only if the value is at most this many days before drug start

cv_entries <- c(cv_entries, list(
  # MM baseline: keys patid, dstartdate, drug_substance; HbA1c 2 year value from mm_base
  mm_base = cv_mk(keys = c("patid", "dstartdate", "drug_substance"), index_col = "dstartdate", diff = "drugdatediff",
                  out = c(value = "pre{b}", date = "pre{b}date", diff = "pre{b}drugdiff"),
                  out_for = list(hba1c = c(value = "prehba1c2yrs", date = "prehba1c2yrsdate", diff = "prehba1c2yrsdrugdiff"))),

  # MM HbA1c 12 month value; prehba1c* only if within mm_prehba1c_min days; row dropped (not replaced) if before timeprevcombo_class
  # extra = combo_start_stop table
  mm_hba1c = cv_mk(keys = c("patid", "dstartdate", "drug_substance"), index_col = "dstartdate", diff = "drugdatediff",
                   lower = -366, desc_for = NULL,
                   out = c(value = "prehba1c12m", date = "prehba1c12mdate", diff = "prehba1c12mdrugdiff"),
                   derive = function(d) d %>%
                     mutate(prehba1c = ifelse(prehba1c12mdrugdiff >= !!mm_prehba1c_min, prehba1c12m, NA),
                            prehba1cdate = ifelse(prehba1c12mdrugdiff >= !!mm_prehba1c_min, prehba1c12mdate, NA),
                            prehba1cdrugdiff = ifelse(prehba1c12mdrugdiff >= !!mm_prehba1c_min, prehba1c12mdrugdiff, NA)),
                   select = function(nm) c("patid", "dstartdate", "drug_substance", "prehba1c12m", "prehba1c12mdate",
                                           "prehba1c12mdrugdiff", "prehba1c", "prehba1cdate", "prehba1cdrugdiff"),
                   tail = function(d, extra) d %>%
                     left_join((extra %>% select(patid, dcstartdate, timeprevcombo_class)), by = c("patid", c("dstartdate" = "dcstartdate"))) %>%
                     filter(prehba1c12mdrugdiff >= 0 | is.na(timeprevcombo_class) | (!is.na(timeprevcombo_class) & abs(prehba1c12mdrugdiff) <= timeprevcombo_class)) %>%
                     select(-timeprevcombo_class)),

  # MM baseline GLP1 cens: rows of glp1_group_start_cens==1; filter before the derive; extra = glp1_cens_periods
  mm_hba1c_cens = cv_mk(keys = c("patid", "dstartdate", "drug_substance"), index_col = "dstartdate", diff = "drugdatediff",
                        lower = -366, desc_for = NULL,
                        out = c(value = "prehba1c12m_cens", date = "prehba1c12mdate_cens", diff = "prehba1c12mdrugdiff_cens"),
                        prepare = function(d, extra) d %>%
                          inner_join((extra %>% filter(glp1_group_start_cens == 1) %>% select(patid, dstartdate, drug_substance, timeprevcombo_cens)),
                                     by = c("patid", "dstartdate", "drug_substance")),
                        mid = function(d, extra) d %>%
                          filter(prehba1c12mdrugdiff_cens >= 0 | is.na(timeprevcombo_cens) | (!is.na(timeprevcombo_cens) & abs(prehba1c12mdrugdiff_cens) <= timeprevcombo_cens)),
                        derive = function(d) d %>%
                          mutate(prehba1c_cens = ifelse(prehba1c12mdrugdiff_cens >= !!mm_prehba1c_min, prehba1c12m_cens, NA),
                                 prehba1cdate_cens = ifelse(prehba1c12mdrugdiff_cens >= !!mm_prehba1c_min, prehba1c12mdate_cens, NA),
                                 prehba1cdrugdiff_cens = ifelse(prehba1c12mdrugdiff_cens >= !!mm_prehba1c_min, prehba1c12mdrugdiff_cens, NA)),
                        select = function(nm) c("patid", "dstartdate", "drug_substance", "prehba1c_cens", "prehba1cdate_cens",
                                                "prehba1cdrugdiff_cens", "prehba1c12m_cens", "prehba1c12mdate_cens", "prehba1c12mdrugdiff_cens"))
))


############################################################################################

# Drug start dates with timetoaddrem_class and timetochange_class

period_dates <- function(analysis) {
  analysis$cached2("drug_start_stop") %>%
    left_join(analysis$cached2("combo_start_stop") %>% select(patid, dcstartdate, timetoaddrem_class, timetochange_class), by=c("patid","dstartdate"="dcstartdate")) %>%
    select(patid, dstartdate, drug_class, drug_substance, drug_instance, timetoaddrem_class, timetochange_class)
}


# Biomarkers: keep today's variables for the comparison (remove after); eGFR first, HbA1c last, height not included
## Each biomarker: readings within -2 years to +15 months of a drug start (the response scripts read the same table), then the closest value, one narrow table

biomarkers <- closest_biomarkers("mm")

make_baseline <- function(b, ctx) {
  analysis <- an(ctx$cprd, "mm")
  name <- paste0("baseline_biomarkers_interim_", b)
  slim <- an(ctx$cprd, "all_patid")$cached2(paste0("clean_", b, "_medcodes")) %>%
    inner_join(analysis$cached2("index_dates"), by="patid") %>%
    filter(datediff(date, index_date)>=-730 & datediff(date, index_date)<=457) %>%
    distinct(patid, date, testvalue) %>%
    analysis$cached2(paste0("slim_", b), indexes="patid")
  closest_value(slim, period_dates(analysis), cv_entries$mm_base, b) %>%
    analysis$cached2(name, indexes=c("patid", "dstartdate", "drug_substance"))
  invisible(name)
}

run_items(biomarkers, make_baseline, ctx = con, n_workers = n_workers, label = "baseline biomarker")


# Drug periods plus all baseline values (HbA1c is the 2 year value, prehba1c2yrs)

baseline_biomarkers <- drug_start_stop %>%
  select(patid, dstartdate, drug_class, drug_substance, drug_instance)

for (b in biomarkers) {
  baseline_biomarkers <- baseline_biomarkers %>%
    left_join(analysis$cached2(paste0("baseline_biomarkers_interim_", b)), by=c("patid", "dstartdate", "drug_substance"))
}


## Height - only keep readings at/post drug start date, and find mean

baseline_height <- mean_after(an(cprd, "all_patid")$cached2("clean_height_medcodes"), period_dates(analysis), keys=keys_for$mm$keys, index_col="dstartdate")

baseline_biomarkers <- baseline_biomarkers %>%
  left_join(baseline_height, by=c("patid", "dstartdate", "drug_substance"))


## HbA1c: have 2 year value from above; now add in between 6 months prior and 7 days after drug start date (for prehba1c) or between 12 months prior and 7 days after (for prehba1c12m)
## Exclude if before timeprevcombo_class for 6 month and 12 month value (not 2 year value)

baseline_hba1c <- closest_value(analysis$cached2("slim_hba1c"), period_dates(analysis), cv_entries$mm_hba1c, "hba1c", extra=combo_start_stop) %>%
  analysis$cached2("baseline_biomarkers_hba1c_12m", indexes=c("patid", "dstartdate", "drug_substance"))

baseline_biomarkers <- baseline_biomarkers %>%
  left_join(baseline_hba1c, by=c("patid", "dstartdate", "drug_substance")) %>%
  relocate(height, .after=prehba1cdrugdiff) %>%
  analysis$cached2("baseline_biomarkers", indexes=c("patid", "dstartdate", "drug_substance"))

#baseline_biomarkers %>% count()
#6,244,052


############################################################################################

# GLP1 group-censored variables (_cens): GLP1 only, used for the _cens response variables in 03_mm_response_biomarkers.R
## Variables above only see changes of drug CLASS, so a switch between two GLP1s (e.g. liraglutide -> semaglutide) is not seen
## For the _cens variables, each group of similar GLP1s is treated as if it were its own drug class:
### Liraglutide/exenatide/lixisenatide: Liraglutide, Exenatide, Exenatide prolonged-release, Lixisenatide, Albiglutide
### Dulaglutide
### Oral semaglutide
### Injectable semaglutide: Low-dose semaglutide, Semaglutide, dose unclear, High-dose semaglutide (dose labels merged, so titration is not a change)
## Only first instance GLP1 class periods (drug_instance==1), as for the response variables

# Within the GLP1 class period, consecutive substance periods (ordered by start date) of the same GLP1 group form a run (glp1_group_run_cens)
## glp1_group_start_cens: 1 for the first substance period of the first run of each GLP1 group; 0 for the others (e.g. 'Semaglutide, dose unclear' after low-dose semaglutide, or a return to a GLP1 group used earlier in the class period)
## timetonextgroup_cens: days until the next run (a different GLP1 group) starts - response windows close at this date
## timetogroupstop_cens: days until the last script of this run - response windows close 91 days after this date
## timeprevcombo_cens: days since the previous change in drug class combination or GLP1 group (as timeprevcombo_class, but also counting GLP1 group changes)
## NB: two GLP1 groups started on the same day give timetonextgroup_cens=0 / timeprevcombo_cens=0, so neither gets a response

glp1_cens_periods <- drug_start_stop %>%
  filter(drug_class=="GLP1" & drug_instance==1) %>%
  mutate(glp1_group_cens=case_when(drug_substance=="Liraglutide" | drug_substance=="Exenatide" | drug_substance=="Exenatide prolonged-release" | drug_substance=="Lixisenatide" | drug_substance=="Albiglutide" ~ "Liraglutide/exenatide/lixisenatide",
                                   drug_substance=="Dulaglutide" ~ "Dulaglutide",
                                   drug_substance=="Oral semaglutide" ~ "Oral semaglutide",
                                   drug_substance=="Low-dose semaglutide" | drug_substance=="Semaglutide, dose unclear" | drug_substance=="High-dose semaglutide" ~ "Injectable semaglutide")) %>%
  group_by(patid) %>%
  dbplyr::window_order(dstartdate, drug_substance) %>%
  mutate(new_group_run=ifelse(is.na(lag(glp1_group_cens)) | lag(glp1_group_cens)!=glp1_group_cens, 1L, 0L)) %>%
  mutate(glp1_group_run_cens=cumsum(new_group_run)) %>%
  dbplyr::window_order() %>%
  ungroup() %>%
  group_by(patid, glp1_group_run_cens) %>%
  mutate(group_run_start=min(dstartdate, na.rm=TRUE),
         group_run_stop=max(dstopdate_substance, na.rm=TRUE)) %>%
  ungroup() %>%
  group_by(patid, glp1_group_cens) %>%
  mutate(first_group_run=min(glp1_group_run_cens, na.rm=TRUE)) %>%
  ungroup() %>%
  analysis$cached2("glp1_cens_periods_interim_1", indexes=c("patid", "dstartdate", "drug_substance"))


# Start of the previous and next run of a different GLP1 group

glp1_group_runs <- glp1_cens_periods %>%
  distinct(patid, glp1_group_run_cens, group_run_start) %>%
  group_by(patid) %>%
  dbplyr::window_order(glp1_group_run_cens) %>%
  mutate(prev_group_run_start=lag(group_run_start),
         next_group_run_start=lead(group_run_start)) %>%
  dbplyr::window_order() %>%
  ungroup()


# Latest change in drug class combination before each substance start: rows of combo_start_stop with dcstopdate_class are where the drug class combination changes
## For substance periods starting mid class period this is the start of the current drug class combination (timeprevcombo_class counts back to the start of the combination before that)

prev_class_change <- glp1_cens_periods %>%
  distinct(patid, dstartdate) %>%
  inner_join((combo_start_stop %>% filter(!is.na(dcstopdate_class)) %>% select(patid, class_change_date=dcstartdate)), by="patid") %>%
  filter(class_change_date<dstartdate) %>%
  group_by(patid, dstartdate) %>%
  summarise(prev_class_change_date=max(class_change_date, na.rm=TRUE)) %>%
  ungroup()


glp1_cens_periods <- glp1_cens_periods %>%
  inner_join((glp1_group_runs %>% select(-group_run_start)), by=c("patid", "glp1_group_run_cens")) %>%
  left_join(prev_class_change, by=c("patid", "dstartdate")) %>%
  mutate(glp1_group_start_cens=ifelse(dstartdate==group_run_start & glp1_group_run_cens==first_group_run, 1L, 0L),
         timetonextgroup_cens=datediff(next_group_run_start, dstartdate),
         timetogroupstop_cens=datediff(group_run_stop, dstartdate),
         dateprevcombo_cens=case_when(is.na(prev_group_run_start) ~ prev_class_change_date,
                                      is.na(prev_class_change_date) | prev_group_run_start>prev_class_change_date ~ prev_group_run_start,
                                      TRUE ~ prev_class_change_date)) %>%
  mutate(timeprevcombo_cens=datediff(dstartdate, dateprevcombo_cens)) %>%
  select(patid, dstartdate, drug_substance, glp1_group_cens, glp1_group_run_cens, glp1_group_start_cens, timetonextgroup_cens, timetogroupstop_cens, timeprevcombo_cens) %>%
  analysis$cached2("glp1_cens_periods", indexes=c("patid", "dstartdate", "drug_substance"))

#glp1_cens_periods %>% count()
#216,643


# Baseline HbA1c for GLP1 group starts (glp1_group_start_cens==1): as prehba1c/prehba1c12m above, but excluding values before timeprevcombo_cens rather than timeprevcombo_class

baseline_biomarkers_cens <- closest_value(analysis$cached2("slim_hba1c"), period_dates(analysis), cv_entries$mm_hba1c_cens, "hba1c", extra=glp1_cens_periods) %>%
  analysis$cached2("baseline_biomarkers_cens", indexes=c("patid", "dstartdate", "drug_substance"))

#baseline_biomarkers_cens %>% count()
#149,363
