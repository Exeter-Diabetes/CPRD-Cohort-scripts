
# Prescriptions to start and stop dates per drug class and drug substance (MASTERMIND)
# ohaandins, ohains (1 row per substance; same-day duplicates keep an unordered first row, so ties can differ between runs),
# all_scripts_long (183-day gaps), class and substance start-stop, drug_start_stop
# Clean OHA and insulin tables come from 03_diabetes_cohort.R

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

# Join OHA and insulin prescriptions (already extracted in the diabetes cohort script) to make the ohaandins table

clean_oha_prodcodes <- an(cprd, "all_patid")$cached2("clean_oha_prodcodes")
#clean_oha_prodcodes %>% count()
# 195,224,495

clean_insulin_prodcodes <- an(cprd, "all_patid")$cached2("clean_insulin_prodcodes")

#clean_insulin_prodcodes %>% count()
# 41,531,048


analysis <- an(cprd, "mm")

insulin <- clean_insulin_prodcodes %>%
  mutate(drug_class_1="INS",
         drug_class_2=NA,
         drug_substance_1=insulin_cat,
         drug_substance_2=NA) %>%
  select(-insulin_cat)

ohaandins <- clean_oha_prodcodes %>%
  union_all(insulin) %>%
  analysis$cached2("ohaandins", indexes=c("patid", "date"))

#ohaandins %>% count()
# 236,755,543

#ohaandins %>% filter(!is.na(drug_substance_2)) %>% count()
# 2,540,170

# so should be 236,755,543 + 2,540,170 = 239,295,713 when reshape long in next step


############################################################################################

# Make ohains table: as per ohaandins but with 1 row per drug substance and duplicates for patid / date / drug substance removed

# Sort out combination medications

## Raw data has single line for combination meds - expand so there is 1 line per drug class/substance
## Raw data has drug_class_1, drug_class_2, drug_substance_1 and drug_substance_2 columns from ohaLookup; numbers match i.e. drug_class_1==drug_substance_1 etc.
## Pivotting reshapes to give 1 line per drug class/substance

## Check that no rows have NA in drug class columns - if so, will lose them at this stage


#ohaandins %>% filter(is.na(drug_class_1)) %>% count()
# 0 - perfect

ohains <- ohaandins %>%
  pivot_longer(cols=c(starts_with("drug_class"), starts_with("drug_substance")), names_to=c(".value", "row"), names_pattern="([A-Za-z]+_[A-Za-z]+)_(\\d+)") %>%
  select(-row) %>%
  filter(!is.na(drug_class)) %>%
  analysis$cached2("ohains_interim_1", indexes=c("patid", "date"))

#ohains %>% count()
#239,295,713 - correct as above


# Remove patid/date/drug substance duplicates
## First convert all insulin to same drug substance as don't want to separate out these

#ohains %>% mutate(drug_substance=ifelse(drug_class=="INS", "Insulin", drug_substance)) %>% distinct(patid, date, drug_substance) %>% count()
#221,563,735 - should get this below

ohains <- ohains %>%
  mutate(drug_substance=ifelse(drug_class=="INS", "Insulin", drug_substance)) %>%
  group_by(patid, date, drug_class, drug_substance) %>%
  filter(row_number()==1) %>%
  ungroup() %>%
  analysis$cached2("ohains", indexes=c("patid", "date"))

#ohains %>% count()
#221,563,735 = correct as above (NB: is slightly higher than when ran for Martha, as have categorised prodcodeid where we're not sure if high or low dose as its own drug substance ('Semaglutide, dose unclear'))


############################################################################################

# all_scripts_long table: as per ohains table but with start and stop variables added

# Define whether date is start or stop for each drug class
## Find time from previous script (dprevuse) and to next script (dnextuse) for same person and same drug class
## If no previous script/previous script more than 6 months (183 days) earlier, define as start date (dstart=1)
## If no next script/next script more than 6 months (183 days) later, define as stop date (dstop=1)

all_scripts_long <- ohains %>%
  group_by(patid, drug_class) %>%
  dbplyr::window_order(date) %>%
  mutate(dnextuse_class=datediff(lead(date), date),
         dprevuse_class=datediff(date, lag(date)),
         dstart_class=dprevuse_class>(!!win$drug_gap) | is.na(dprevuse_class),
         dstop_class=dnextuse_class>(!!win$drug_gap) | is.na(dnextuse_class)) %>%
  ungroup() %>%
  group_by(patid, drug_substance) %>%
  dbplyr::window_order(date) %>%
  mutate(dnextuse_substance=datediff(lead(date), date),
         dprevuse_substance=datediff(date, lag(date)),
         dstart_substance=dprevuse_substance>(!!win$drug_gap) | is.na(dprevuse_substance),
         dstop_substance=dnextuse_substance>(!!win$drug_gap) | is.na(dnextuse_substance)) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_long_interim_1", indexes=c("patid", "date"))


# Define number of drug classes started (numstart) and stopped on each date (numstop)

all_scripts_long <- all_scripts_long %>%
  group_by(patid, date) %>%
  mutate(numstart_class=sum(dstart_class, na.rm=TRUE),
         numstop_class=sum(dstop_class, na.rm=TRUE),
         numstart_substance=sum(dstart_substance, na.rm=TRUE),
         numstop_substance=sum(dstop_substance, na.rm=TRUE)) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_long", indexes=c("patid", "date"))



# drug_class_start_stop = 1 line per patid / drug class instance (continuous period of drug use)
## Below section is identical to this but uses drug substance

# Just keep dates where a drug is started or stopped
## Pull out start and stop dates on rows where dstart==1
## Each row either has both start and stop date, or start on one date and next date for same patid and drug class will be stop date

drug_class_start_stop <- all_scripts_long %>%
  filter(dstart_class==1 | dstop_class==1) %>%
  group_by(patid, drug_class) %>%
  dbplyr::window_order(date, desc(dstart_class)) %>%
  mutate(dstartdate_class=if_else(dstart_class==1, date, as.Date(NA)),
         dstopdate_class=if_else(dstart_class==1 & dstop_class==1, date, 
                                 if_else(dstart_class==1 & dstop_class==0, lead(date), as.Date(NA)))) %>%
  ungroup() %>%
  analysis$cached2("drug_class_start_stop_interim_1", indexes=c("patid", "dstart_class"))


# Just keep rows where dstart==1 - 1 row per drug class instance, and only keep variables which apply to whole instance, not those relating to specific scripts within the instance

drug_class_start_stop <- drug_class_start_stop %>%
  filter(dstart_class==1) %>%
  select(patid, drug_class, dstartdate_class, dstopdate_class) %>%
  analysis$cached2("drug_class_start_stop_interim_2", indexes=c("patid", "dstartdate_class"))

#drug_class_start_stop %>% count()
#5,990,512


# Add drug order count within each patid: how many periods of medication have they had
## If multiple meds started on same day, use minimum for both/all drugs

drug_class_start_stop <- drug_class_start_stop %>%
  group_by(patid) %>%
  dbplyr::window_order(dstartdate_class) %>%
  mutate(drug_order=row_number()) %>%
  ungroup() %>%
  group_by(patid, dstartdate_class) %>%
  mutate(drug_order=min(drug_order, na.rm=TRUE)) %>%  #means meds started on same day have same drug_order
  ungroup() %>%
  analysis$cached2("drug_class_start_stop_interim_3", indexes=c("patid", "drug_class", "dstartdate_class"))


# Add drug instance count for each patid / drug class instance e.g. if several periods of MFN usage, these should be labelled 1, 2 etc. based on start date

drug_class_start_stop <- drug_class_start_stop %>%
  group_by(patid, drug_class) %>%
  dbplyr::window_order(dstartdate_class) %>%
  mutate(drug_instance=row_number()) %>%
  ungroup() %>%
  analysis$cached2("drug_class_start_stop_interim_4", indexes=c("patid", "drug_class", "dstartdate_class"))


# Add drug line for each patid / drug class: on first usage of this drug, how many previous distinct drug classes had been used + 1 
## If multiple meds started on same day, use minimum for both/all drugs

drug_line <- drug_class_start_stop %>%
  filter(drug_instance==1) %>%  # same as just keeping 1 row per patid/ drug class with minimum start date
  group_by(patid) %>%
  dbplyr::window_order(dstartdate_class) %>%
  mutate(drugline_all=row_number()) %>%
  ungroup() %>%
  
  group_by(patid, dstartdate_class) %>%
  mutate(drugline_all=min(drugline_all, na.rm=TRUE)) %>%
  ungroup() %>%
  
  select(patid, drug_class, drugline_all) 

drug_class_start_stop <- drug_class_start_stop %>%
  inner_join(drug_line, by=c("patid", "drug_class")) %>%
  analysis$cached2("drug_class_start_stop", indexes=c("patid", "dstartdate_class", "drug_class", "drug_instance"))

#drug_class_start_stop %>% count()
#5,990,512


############################################################################################

# drug_substance_start_stop = 1 line per patid / drug substance instance (continuous period of drug use)
# Identical to above code - except uses substance rather than class and doesn't calculate drug_order, drug_instance and drug_line

# First, add in number of prescriptions in drug substance period (actually number of days as duplicates for patid, substance and date removed earlier)

drug_substance_start_stop <- all_scripts_long %>%
  group_by(patid, drug_substance) %>%
  dbplyr::window_order(date) %>%
  mutate(drug_substance_starts=cumsum(dstart_substance==1)) %>%
  ungroup() %>%
  group_by(patid, drug_substance, drug_substance_starts) %>%
  mutate(scripts_in_substance_period=n()) %>%
  ungroup() %>%
  analysis$cached2("drug_substance_start_stop_interim_1", indexes=c("patid", "date", "dstart_substance", "dstop_substance"))


# Just keep dates where a drug is started or stopped
## Pull out start and stop dates on rows where dstart==1
## Each row either has both start and stop date, or start on one date and next date for same patid and drug class will be stop date

drug_substance_start_stop <- drug_substance_start_stop %>%
  filter(dstart_substance==1 | dstop_substance==1) %>%
  group_by(patid, drug_substance) %>%
  dbplyr::window_order(date) %>%
  mutate(dstartdate_substance=if_else(dstart_substance==1, date, as.Date(NA)),
         dstopdate_substance=if_else(dstart_substance==1 & dstop_substance==1, date, 
                                     if_else(dstart_substance==1 & dstop_substance==0, lead(date), as.Date(NA)))) %>%
  ungroup() %>%
  analysis$cached2("drug_substance_start_stop_interim_2", indexes=c("patid", "dstartdate_substance"))


# Just keep rows where dstart==1 - 1 row per drug class instance, and only keep variables which apply to whole instance, not those relating to specific scripts within the instance

drug_substance_start_stop <- drug_substance_start_stop %>%
  filter(dstart_substance==1) %>%
  select(patid, drug_class, drug_substance, dstartdate_substance, dstopdate_substance, scripts_in_substance_period) %>%
  analysis$cached2("drug_substance_start_stop", indexes=c("patid", "dstartdate_substance", "drug_substance"))

#drug_substance_start_stop %>% count()
#6,244,052


############################################################################################

# Combine drug_start_stop tables
## Copy down class-specific variables (drug_order, drug_instance, drugline_all) to all drug substance starts within this drug class period

drug_start_stop <- drug_substance_start_stop %>%
  left_join(drug_class_start_stop, by=c("patid", "drug_class", c("dstartdate_substance"="dstartdate_class"))) %>%
  mutate(drug_class_start=ifelse(!is.na(dstopdate_class), 1L, 0L)) %>%
  group_by(patid, drug_class) %>%
  dbplyr::window_order(dstartdate_substance) %>%
  mutate(drug_class_starts=cumsum(drug_class_start==1)) %>%
  dbplyr::window_order() %>%
  ungroup() %>%
  group_by(patid, drug_class, drug_class_starts) %>%
  mutate(drug_order=max(drug_order, na.rm=TRUE),
         drug_instance=max(drug_instance, na.rm=TRUE),
         drugline_all=max(drugline_all, na.rm=TRUE),
         dstopdate_class=max(dstopdate_class, na.rm=TRUE)) %>%
  ungroup() %>%
  select(patid, dstartdate=dstartdate_substance, drug_class_start, drug_class, dstopdate_class, drug_order, drug_instance, drugline_all, drug_substance, dstopdate_substance, scripts_in_substance_period) %>%
  analysis$cached2("drug_start_stop_interim_1", indexes=c("patid", "dstartdate", "drug_class", "drug_substance"))



## Define different substance periods within same drug class period (patid - drug_class - drug_order defines unique drug class period)
# 0 - only substance in drug class period (NB: if full drug class period is 1 script only, substance_status will still be 0)
# 1 - multiple substances within drug class period, this one covers full drug class period (NB: if full drug class period is 1 script only, substance_status will be 4 not 1)
# 2 - multiple substance within drug class period, this one has >1 script and is started at start of drug class period but stops before end of drug class period
# 3 - multiple substance within drug class period, this one has >1 script and is during drug class period
# 4 - multiple substances within drug class period, this one has only 1 script (can be at beginning or during of drug class period). NB: if full drug class period is 1 script only, subtance_status will be 4 not 1

# 1a-c, 2a-c, 3a-c, 4a-c if multiple substances meet definition: ordered by drug substance alphabetically

drug_start_stop <- drug_start_stop %>%
  group_by(patid, drug_class, drug_order) %>%
  mutate(total_substance_count=n()) %>%
  ungroup() %>%
  mutate(substance_status=ifelse(total_substance_count==1, 0L,
                                 ifelse(scripts_in_substance_period==1, 4L,
                                        ifelse(total_substance_count>1 & scripts_in_substance_period>1 & drug_class_start==1 & dstopdate_substance==dstopdate_class, 1L,
                                               ifelse(total_substance_count>1 & scripts_in_substance_period>1 & drug_class_start==1 & dstopdate_substance<dstopdate_class, 2L,
                                                      ifelse(total_substance_count>1 & scripts_in_substance_period>1 & drug_class_start==0, 3L, NA)))))) %>%
  
  group_by(patid, drug_class, drug_order, substance_status) %>%
  dbplyr::window_order(drug_substance) %>%
  mutate(substance_status_count=n(),
         substance_order=row_number()) %>%
  dbplyr::window_order() %>%
  ungroup() %>%
  
  mutate(substance_status=ifelse(substance_status_count==1, substance_status,
                                 ifelse(substance_status_count>1 & substance_order==1, paste0(substance_status, "a"),
                                        ifelse(substance_status_count>1 & substance_order==2, paste0(substance_status, "b"),
                                               ifelse(substance_status_count>1 & substance_order==3, paste0(substance_status, "c"),
                                                      ifelse(substance_status_count>1 & substance_order==4, paste0(substance_status, "d"),
                                                             ifelse(substance_status_count>1 & substance_order==5, paste0(substance_status, "e"),
                                                                    ifelse(substance_status_count>1 & substance_order==6, paste0(substance_status, "f"),
                                                                           ifelse(substance_status_count>1 & substance_order==7, paste0(substance_status, "g"),
                                                                                  ifelse(substance_status_count>1 & substance_order==8, paste0(substance_status, "h"),
                                                                                         ifelse(substance_status_count>1 & substance_order==9, paste0(substance_status, "i"),
                                                                                                ifelse(substance_status_count>1 & substance_order==10, paste0(substance_status, "j"), NA)))))))))))) %>%
  
  select(patid, dstartdate, drug_class_start, drug_class, dstopdate_class, drug_order, drug_instance, drugline_all, drug_substance, substance_status, dstopdate_substance, scripts_in_substance_period) %>%
  
  analysis$cached2("drug_start_stop", indexes=c("patid", "dstartdate", "drug_class", "drug_substance"))


#drug_start_stop %>% count()
#6,244,052


