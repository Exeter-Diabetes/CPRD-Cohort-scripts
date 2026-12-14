
# Combines the drug class and drug substance start and stop dates (shared/07_drug_periods.R) into drug combinations
# all_scripts: 1 line per patid / date where script issued, with drug class and drug substance info in wide format, drug combinations and insulin types
# combo_class_start_stop, combo_substance_start_stop, combo_start_stop: 1 line per patid / drug combo instance (continuous period of drug combo use), with when other drug classes/substances added or removed


############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "mm")

clean_oha_prodcodes <- an(cprd, "all_patid")$cached2("clean_oha_prodcodes")
clean_insulin_prodcodes <- an(cprd, "all_patid")$cached2("clean_insulin_prodcodes")

# Prescriptions with start and stop variables per drug class and drug substance (shared/07_drug_periods.R)
all_scripts_long <- analysis$cached2("all_scripts_long")

# Drug classes and drug substances in dataset (37 of 38 possible drug substances: no acetohexamide): drug_classes and drug_substances in shared/00_config.R
drugclasses <- drug_classes
drugsubstances <- drug_substances


############################################################################################


# Reshape all_scripts_long wide by drug class and drug substance - so 1 row per patid/date

all_scripts_class_wide <- all_scripts_long %>%
  pivot_wider(id_cols=c(patid, date, numstart_class, numstop_class),
              names_from=drug_class,
              values_from=c(dstart_class, dstop_class),
              values_fill=list(dstart_class=FALSE, dstop_class=FALSE)) %>%
  analysis$cached2("all_scripts_class_wide", indexes=c("patid", "date"))

#all_scripts_class_wide %>% count()
#155,411,996

all_scripts_substance_wide <- all_scripts_long %>%
  pivot_wider(id_cols=c(patid, date, numstart_substance, numstop_substance),
              names_from=drug_substance,
              values_from=c(dstart_substance, dstop_substance),
              values_fill=list(dstart_substance=FALSE, dstop_substance=FALSE)) %>%
  analysis$cached2("all_scripts_substance_wide", indexes=c("patid", "date"))

#all_scripts_substance_wide %>% count()
#155,411,996

all_scripts <- all_scripts_class_wide %>%
  inner_join(all_scripts_substance_wide, by=c("patid", "date")) %>%
  analysis$cached2("all_scripts_interim_1", indexes=c("patid", "date"))

#all_scripts %>% count()
#155,411,996


# Use numstart and numstop to work out total number of drug classes patient is on at each date (numdrugs; they can be on a drug even if not prescribed on that date)
## Add numstop to numdrugs so that drug stopped is included in numdrugs count on the date it is stopped

all_scripts <- all_scripts %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(cu_numstart_class=cumsum(numstart_class),
         cu_numstop_class=cumsum(numstop_class),
         numdrugs_class=cu_numstart_class-cu_numstop_class+numstop_class,
         cu_numstart_substance=cumsum(numstart_substance),
         cu_numstop_substance=cumsum(numstop_substance),
         numdrugs_substance=cu_numstart_substance-cu_numstop_substance+numstop_substance) %>%
  ungroup()


# Make variable for what combination of drugs patient is on at each date
## First make binary variables for each drug for whether patient was on the drug (whether or not prescribed) at each date
## When this was initially run with loops, it took a very long time (5-6 hours) as each iteration of the loop produces another temporary table - so have removed loop here and 2 loops in subsequent code

##NB: only 1 'Acarbose' variable cerated - for class and substance - could name them differently in the future

all_scripts <- all_scripts %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(Acarbose=cumsum(dstart_class_Acarbose)>cumsum(dstop_class_Acarbose) | dstart_class_Acarbose==1 | dstop_class_Acarbose==1,
         DPP4=cumsum(dstart_class_DPP4)>cumsum(dstop_class_DPP4) | dstart_class_DPP4==1 | dstop_class_DPP4==1,
         GIPGLP1=cumsum(dstart_class_GIPGLP1)>cumsum(dstop_class_GIPGLP1) | dstart_class_GIPGLP1==1 | dstop_class_GIPGLP1==1,
         Glinide=cumsum(dstart_class_Glinide)>cumsum(dstop_class_Glinide) | dstart_class_Glinide==1 | dstop_class_Glinide==1,
         GLP1=cumsum(dstart_class_GLP1)>cumsum(dstop_class_GLP1) | dstart_class_GLP1==1 | dstop_class_GLP1==1,
         MFN=cumsum(dstart_class_MFN)>cumsum(dstop_class_MFN) | dstart_class_MFN==1 | dstop_class_MFN==1,
         SGLT2=cumsum(dstart_class_SGLT2)>cumsum(dstop_class_SGLT2) | dstart_class_SGLT2==1 | dstop_class_SGLT2==1,
         SU=cumsum(dstart_class_SU)>cumsum(dstop_class_SU) | dstart_class_SU==1 | dstop_class_SU==1,
         TZD=cumsum(dstart_class_TZD)>cumsum(dstop_class_TZD) | dstart_class_TZD==1 | dstop_class_TZD==1,
         INS=cumsum(dstart_class_INS)>cumsum(dstop_class_INS) | dstart_class_INS==1 | dstop_class_INS==1,
         
         `Acarbose`=cumsum(`dstart_substance_Acarbose`)>cumsum(`dstop_substance_Acarbose`) | `dstart_substance_Acarbose`==1 | `dstop_substance_Acarbose`==1,
         `Albiglutide`=cumsum(`dstart_substance_Albiglutide`)>cumsum(`dstop_substance_Albiglutide`) | `dstart_substance_Albiglutide`==1 | `dstop_substance_Albiglutide`==1,
         `Alogliptin`=cumsum(`dstart_substance_Alogliptin`)>cumsum(`dstop_substance_Alogliptin`) | `dstart_substance_Alogliptin`==1 | `dstop_substance_Alogliptin`==1,
         `Canagliflozin`=cumsum(`dstart_substance_Canagliflozin`)>cumsum(`dstop_substance_Canagliflozin`) | `dstart_substance_Canagliflozin`==1 | `dstop_substance_Canagliflozin`==1,
         `Chlorpropamide`=cumsum(`dstart_substance_Chlorpropamide`)>cumsum(`dstop_substance_Chlorpropamide`) | `dstart_substance_Chlorpropamide`==1 | `dstop_substance_Chlorpropamide`==1,
         `Dapagliflozin`=cumsum(`dstart_substance_Dapagliflozin`)>cumsum(`dstop_substance_Dapagliflozin`) | `dstart_substance_Dapagliflozin`==1 | `dstop_substance_Dapagliflozin`==1,
         `Dulaglutide`=cumsum(`dstart_substance_Dulaglutide`)>cumsum(`dstop_substance_Dulaglutide`) | `dstart_substance_Dulaglutide`==1 | `dstop_substance_Dulaglutide`==1,
         `Empagliflozin`=cumsum(`dstart_substance_Empagliflozin`)>cumsum(`dstop_substance_Empagliflozin`) | `dstart_substance_Empagliflozin`==1 | `dstop_substance_Empagliflozin`==1,
         `Ertugliflozin`=cumsum(`dstart_substance_Ertugliflozin`)>cumsum(`dstop_substance_Ertugliflozin`) | `dstart_substance_Ertugliflozin`==1 | `dstop_substance_Ertugliflozin`==1,
         `Exenatide`=cumsum(`dstart_substance_Exenatide`)>cumsum(`dstop_substance_Exenatide`) | `dstart_substance_Exenatide`==1 | `dstop_substance_Exenatide`==1,
         `Exenatide prolonged-release`=cumsum(`dstart_substance_Exenatide prolonged-release`)>cumsum(`dstop_substance_Exenatide prolonged-release`) | `dstart_substance_Exenatide prolonged-release`==1 | `dstop_substance_Exenatide prolonged-release`==1,
         `Glibenclamide`=cumsum(`dstart_substance_Glibenclamide`)>cumsum(`dstop_substance_Glibenclamide`) | `dstart_substance_Glibenclamide`==1 | `dstop_substance_Glibenclamide`==1,
         `Gliclazide`=cumsum(`dstart_substance_Gliclazide`)>cumsum(`dstop_substance_Gliclazide`) | `dstart_substance_Gliclazide`==1 | `dstop_substance_Gliclazide`==1,
         `Glimepiride`=cumsum(`dstart_substance_Glimepiride`)>cumsum(`dstop_substance_Glimepiride`) | `dstart_substance_Glimepiride`==1 | `dstop_substance_Glimepiride`==1,
         `Glipizide`=cumsum(`dstart_substance_Glipizide`)>cumsum(`dstop_substance_Glipizide`) | `dstart_substance_Glipizide`==1 | `dstop_substance_Glipizide`==1,
         `Gliquidone`=cumsum(`dstart_substance_Gliquidone`)>cumsum(`dstop_substance_Gliquidone`) | `dstart_substance_Gliquidone`==1 | `dstop_substance_Gliquidone`==1,
         `Glymidine`=cumsum(`dstart_substance_Glymidine`)>cumsum(`dstop_substance_Glymidine`) | `dstart_substance_Glymidine`==1 | `dstop_substance_Glymidine`==1,
         `High-dose semaglutide`=cumsum(`dstart_substance_High-dose semaglutide`)>cumsum(`dstop_substance_High-dose semaglutide`) | `dstart_substance_High-dose semaglutide`==1 | `dstop_substance_High-dose semaglutide`==1,
         `Insulin`=cumsum(`dstart_substance_Insulin`)>cumsum(`dstop_substance_Insulin`) | `dstart_substance_Insulin`==1 | `dstop_substance_Insulin`==1,
         `Linagliptin`=cumsum(`dstart_substance_Linagliptin`)>cumsum(`dstop_substance_Linagliptin`) | `dstart_substance_Linagliptin`==1 | `dstop_substance_Linagliptin`==1,
         `Liraglutide`=cumsum(`dstart_substance_Liraglutide`)>cumsum(`dstop_substance_Liraglutide`) | `dstart_substance_Liraglutide`==1 | `dstop_substance_Liraglutide`==1,
         `Lixisenatide`=cumsum(`dstart_substance_Lixisenatide`)>cumsum(`dstop_substance_Lixisenatide`) | `dstart_substance_Lixisenatide`==1 | `dstop_substance_Lixisenatide`==1,
         `Low-dose semaglutide`=cumsum(`dstart_substance_Low-dose semaglutide`)>cumsum(`dstop_substance_Low-dose semaglutide`) | `dstart_substance_Low-dose semaglutide`==1 | `dstop_substance_Low-dose semaglutide`==1,
         `Metformin`=cumsum(`dstart_substance_Metformin`)>cumsum(`dstop_substance_Metformin`) | `dstart_substance_Metformin`==1 | `dstop_substance_Metformin`==1,
         `Nateglinide`=cumsum(`dstart_substance_Nateglinide`)>cumsum(`dstop_substance_Nateglinide`) | `dstart_substance_Nateglinide`==1 | `dstop_substance_Nateglinide`==1,
         `Oral semaglutide`=cumsum(`dstart_substance_Oral semaglutide`)>cumsum(`dstop_substance_Oral semaglutide`) | `dstart_substance_Oral semaglutide`==1 | `dstop_substance_Oral semaglutide`==1,
         `Pioglitazone`=cumsum(`dstart_substance_Pioglitazone`)>cumsum(`dstop_substance_Pioglitazone`) | `dstart_substance_Pioglitazone`==1 | `dstop_substance_Pioglitazone`==1,
         `Repaglinide`=cumsum(`dstart_substance_Repaglinide`)>cumsum(`dstop_substance_Repaglinide`) | `dstart_substance_Repaglinide`==1 | `dstop_substance_Repaglinide`==1,
         `Rosiglitazone`=cumsum(`dstart_substance_Rosiglitazone`)>cumsum(`dstop_substance_Rosiglitazone`) | `dstart_substance_Rosiglitazone`==1 | `dstop_substance_Rosiglitazone`==1,
         `Saxagliptin`=cumsum(`dstart_substance_Saxagliptin`)>cumsum(`dstop_substance_Saxagliptin`) | `dstart_substance_Saxagliptin`==1 | `dstop_substance_Saxagliptin`==1,
         `Semaglutide, dose unclear`=cumsum(`dstart_substance_Semaglutide, dose unclear`)>cumsum(`dstop_substance_Semaglutide, dose unclear`) | `dstart_substance_Semaglutide, dose unclear`==1 | `dstop_substance_Semaglutide, dose unclear`==1,
         `Sitagliptin`=cumsum(`dstart_substance_Sitagliptin`)>cumsum(`dstop_substance_Sitagliptin`) | `dstart_substance_Sitagliptin`==1 | `dstop_substance_Sitagliptin`==1,
         `Tirzepatide`=cumsum(`dstart_substance_Tirzepatide`)>cumsum(`dstop_substance_Tirzepatide`) | `dstart_substance_Tirzepatide`==1 | `dstop_substance_Tirzepatide`==1,
         `Tolazamide`=cumsum(`dstart_substance_Tolazamide`)>cumsum(`dstop_substance_Tolazamide`) | `dstart_substance_Tolazamide`==1 | `dstop_substance_Tolazamide`==1,
         `Tolbutamide`=cumsum(`dstart_substance_Tolbutamide`)>cumsum(`dstop_substance_Tolbutamide`) | `dstart_substance_Tolbutamide`==1 | `dstop_substance_Tolbutamide`==1,
         `Troglitazone`=cumsum(`dstart_substance_Troglitazone`)>cumsum(`dstop_substance_Troglitazone`) | `dstart_substance_Troglitazone`==1 | `dstop_substance_Troglitazone`==1,
         `Vildagliptin`=cumsum(`dstart_substance_Vildagliptin`)>cumsum(`dstop_substance_Vildagliptin`) | `dstart_substance_Vildagliptin`==1 | `dstop_substance_Vildagliptin`==1) %>%
  ungroup() %>% 
  analysis$cached2("all_scripts_interim_2", indexes=c("patid", "date"))


# Add in insulin start and stop dates (remember, changes in substance not treated as break)

all_scripts <- all_scripts %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(INS_startdate=if_else(dstart_substance_Insulin==1, date, as.Date(NA)),
         INS_stopdate=if_else(dstop_substance_Insulin==1, date, as.Date(NA))) %>%
  fill(INS_startdate, .direction="down") %>%
  fill(INS_stopdate, .direction="up") %>%
  mutate(INS_startdate=if_else(INS==0, as.Date(NA), INS_startdate),
         INS_stopdate=if_else(INS==0, as.Date(NA), INS_stopdate)) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_interim_3", indexes=c("patid", "date", "INS"))


# Add in insulin subtypes within last 6 months

## Make table of all insulin prescriptions with type

insulin_from_combinations <- clean_oha_prodcodes %>%
  filter(drug_class_1=="INS" | drug_class_2=="INS") %>%
  mutate(insulin_type = case_when(drug_class_1 == "INS" ~ drug_substance_1,
                                  drug_class_2 == "INS" ~ drug_substance_2,
                                  TRUE ~ NA_character_)) %>%
  select(patid, date, insulin_type) %>%
  analysis$cached2("insulin_from_combinations", indexes=c("patid", "date", "insulin_type"))


## Convert to one line per patid/date

all_insulin_scripts <- insulin_from_combinations %>%
  union_all((clean_insulin_prodcodes %>% transmute(patid, date, insulin_type=insulin_cat))) %>%
  analysis$cached2("all_insulin_scripts", indexes=c("patid", "date", "insulin_type"))

#all_insulin_scripts %>% distinct(insulin_type)


## Add binary variables for insulin type

insulin_scripts_wide_with_window <- all_insulin_scripts %>%
  mutate(basal=as.integer(insulin_type=="Basal insulin"),
         bolus=as.integer(insulin_type=="Bolus insulin"),
         mix=as.integer(insulin_type=="Mix insulin"),
         intermediate=as.integer(insulin_type=="Intermediate insulin")) %>%
  group_by(patid, date) %>%
  summarise(basal=max(basal, na.rm=TRUE),
            bolus=max(bolus, na.rm=TRUE),
            intermediate=max(intermediate, na.rm=TRUE),
            mix=max(mix, na.rm=TRUE),
            .groups="drop") %>%
  mutate(date_plus_6_months = sql("date + INTERVAL 183 DAY")) %>%
  analysis$cached2("insulin_scripts_wide_with_window", indexes=c("patid", "date", "date_plus_6_months", "basal", "bolus", "intermediate", "mix"))
  

## Join with main table and find whether within 6 months of each script there was a prescription for each insulin type

insulin_flags <- all_scripts %>%
  select(patid, date) %>%
  left_join(insulin_scripts_wide_with_window, by=join_by(patid==patid, x$date>=y$date, x$date<=y$date_plus_6_months)) %>%
  rename(date=date.x) %>%
  group_by(patid, date) %>%
  summarise(basal_ins_within_6_months=coalesce(as.integer(max(basal, na.rm=TRUE)>0), 0L),
            bolus_ins_within_6_months=coalesce(as.integer(max(bolus, na.rm=TRUE)>0), 0L),
            intermediate_ins_within_6_months=coalesce(as.integer(max(intermediate, na.rm=TRUE)>0), 0L),
            mix_ins_within_6_months=coalesce(as.integer(max(mix, na.rm=TRUE)>0), 0L),
            .groups="drop") %>%
  analysis$cached2("insulin_flags", indexes=c("patid", "date"))

#insulin_flags %>% count()
#155,411,996 - correct


all_scripts <- all_scripts %>%
  left_join(insulin_flags, by=c("patid", "date")) %>%
  analysis$cached2("all_scripts_interim_4", indexes=c("patid", "date"))


## Use binary drug class columns to make single 'drugcombo' column with the names of all the drug classes patient is on at each date
## Previous step ran really slowly (5-6 hours) - each iteration of the loop produces another temporary table - so have removed 2 x loops here

all_scripts <- all_scripts %>%
  select(-c(starts_with("dstart"), starts_with("dstop"))) %>%
  mutate(drug_class_combo=paste0(ifelse(Acarbose==1, "Acarbose_", NA),
                                 ifelse(DPP4==1, "DPP4_", NA),
                                 ifelse(GIPGLP1==1, "GIPGLP1_", NA),
                                 ifelse(Glinide==1, "Glinide_", NA),
                                 ifelse(GLP1==1, "GLP1_", NA),
                                 ifelse(MFN==1, "MFN_", NA),
                                 ifelse(SGLT2==1, "SGLT2_", NA),
                                 ifelse(SU==1, "SU_", NA),
                                 ifelse(TZD==1, "TZD_", NA),
                                 ifelse(INS==1, "INS_", NA)),
         drug_class_combo=ifelse(str_sub(drug_class_combo, -1, -1)=="_", str_sub(drug_class_combo, 1, -2), drug_class_combo),
         drug_substance_combo=paste0(ifelse(`Acarbose`==1, "Acarbose_", NA),
                                     ifelse(`Albiglutide`==1, "Albiglutide_", NA),
                                     ifelse(`Alogliptin`==1, "Alogliptin_", NA),
                                     ifelse(`Canagliflozin`==1, "Canagliflozin_", NA),
                                     ifelse(`Chlorpropamide`==1, "Chlorpropamide_", NA),
                                     ifelse(`Dapagliflozin`==1, "Dapagliflozin_", NA),
                                     ifelse(`Dulaglutide`==1, "Dulaglutide_", NA),
                                     ifelse(`Empagliflozin`==1, "Empagliflozin_", NA),
                                     ifelse(`Ertugliflozin`==1, "Ertugliflozin_", NA),
                                     ifelse(`Exenatide`==1, "Exenatide_", NA),
                                     ifelse(`Exenatide prolonged-release`==1, "Exenatide prolonged-release_", NA),
                                     ifelse(`Glibenclamide`==1, "Glibenclamide_", NA),
                                     ifelse(`Gliclazide`==1, "Gliclazide_", NA),
                                     ifelse(`Glimepiride`==1, "Glimepiride_", NA),
                                     ifelse(`Glipizide`==1, "Glipizide_", NA),
                                     ifelse(`Gliquidone`==1, "Gliquidone_", NA),
                                     ifelse(`Glymidine`==1, "Glymidine_", NA),
                                     ifelse(`High-dose semaglutide`==1, "High-dose semaglutide_", NA),
                                     ifelse(`Insulin`==1, "Insulin_", NA),
                                     ifelse(`Linagliptin`==1, "Linagliptin_", NA),
                                     ifelse(`Liraglutide`==1, "Liraglutide_", NA),
                                     ifelse(`Lixisenatide`==1, "Lixisenatide_", NA),
                                     ifelse(`Low-dose semaglutide`==1, "Low-dose semaglutide_", NA),
                                     ifelse(`Metformin`==1, "Metformin_", NA),
                                     ifelse(`Nateglinide`==1, "Nateglinide_", NA),
                                     ifelse(`Oral semaglutide`==1, "Oral semaglutide_", NA),
                                     ifelse(`Pioglitazone`==1, "Pioglitazone_", NA),
                                     ifelse(`Repaglinide`==1, "Repaglinide_", NA),
                                     ifelse(`Rosiglitazone`==1, "Rosiglitazone_", NA),
                                     ifelse(`Saxagliptin`==1, "Saxagliptin_", NA),
                                     ifelse(`Semaglutide, dose unclear`==1, "Semaglutide, dose unclear_", NA),
                                     ifelse(`Sitagliptin`==1, "Sitagliptin_", NA),
                                     ifelse(`Tirzepatide`==1, "Tirzepatide_", NA),
                                     ifelse(`Tolazamide`==1, "Tolazamide_", NA),
                                     ifelse(`Tolbutamide`==1, "Tolbutamide_", NA),
                                     ifelse(`Troglitazone`==1, "Troglitazone_", NA),
                                     ifelse(`Vildagliptin`==1, "Vildagliptin_", NA)),
         drug_substance_combo=ifelse(str_sub(drug_substance_combo, -1, -1)=="_", str_sub(drug_substance_combo, 1, -2), drug_substance_combo))


# Recalculate numdrugs (number of different drug classes patient is on at each date) and check it matches earlier calculation

all_scripts <- all_scripts %>%
  mutate(numdrugs_class2=Acarbose + DPP4 + GIPGLP1 + Glinide + GLP1 + MFN + SGLT2 + SU + TZD + INS,
         numdrugs_substance2=`Acarbose` + `Albiglutide` + `Alogliptin` + `Canagliflozin` + `Chlorpropamide` + `Dapagliflozin` + `Dulaglutide` + `Empagliflozin` + `Ertugliflozin` + `Exenatide` + `Exenatide prolonged-release` + `Glibenclamide` + `Gliclazide` + `Glimepiride` + `Glipizide` + `Gliquidone` + `Glymidine` + `High-dose semaglutide` + `Insulin` + `Linagliptin` + `Liraglutide` + `Lixisenatide` + `Low-dose semaglutide` + `Metformin` + `Nateglinide` + `Oral semaglutide` + `Pioglitazone` + `Repaglinide` + `Rosiglitazone` + `Saxagliptin` + `Semaglutide, dose unclear` + `Sitagliptin` + `Tirzepatide` + `Tolazamide` + `Tolbutamide` + `Troglitazone` + `Vildagliptin`) %>%
  analysis$cached2("all_scripts_interim_5", indexes=c("patid", "date"))


#all_scripts %>% filter(numdrugs_class!=numdrugs_class2 | is.na(numdrugs_class) | is.na(numdrugs_class2)) %>% count()
# 0 - perfect

#all_scripts %>% filter(numdrugs_substance!=numdrugs_substance2 | is.na(numdrugs_substance) | is.na(numdrugs_substance2)) %>% count()
# 0 - perfect

# Define whether date is start or stop for each drug combination
## Coded differently to drug classes as patient can only be on one combination at once 
## Find time from previous script (dcprevuse) and to next script (dncextuse) for same person and same drug combo
## If previous script is for a different drug combo or no previous script, define as start date (dcstart=1)
## If next script is for a different drug combo or no next script, define as stop date (dcstop=1)

all_scripts <- all_scripts %>%
  group_by(patid, drug_class_combo) %>%
  dbplyr::window_order(date) %>%
  mutate(dcnextuse_class=datediff(lead(date), date),
         dcprevuse_class=datediff(date, lag(date))) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_interim_6", indexes=c("patid", "date"))


## Have to do in 2 parts otherwise crashes

all_scripts_a <- all_scripts %>% 
  filter(patid<4000000000000) %>%
  group_by(patid, drug_substance_combo) %>%
  dbplyr::window_order(date) %>%
  mutate(dcnextuse_substance=datediff(lead(date), date),
         dcprevuse_substance=datediff(date, lag(date))) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_interim_7a", indexes=c("patid", "date"))

all_scripts_b <- all_scripts %>% 
  filter(patid>=4000000000000) %>%
  group_by(patid, drug_substance_combo) %>%
  dbplyr::window_order(date) %>%
  mutate(dcnextuse_substance=datediff(lead(date), date),
         dcprevuse_substance=datediff(date, lag(date))) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_interim_7b", indexes=c("patid", "date"))


all_scripts <- all_scripts_a %>%
  union_all(all_scripts_b) %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(dcstart_class=drug_class_combo!=lag(drug_class_combo) | is.na(dcprevuse_class),
         dcstop_class=drug_class_combo!=lead(drug_class_combo) | is.na(dcnextuse_class),
         dcstart_substance=drug_substance_combo!=lag(drug_substance_combo) | is.na(dcprevuse_substance),
         dcstop_substance=drug_substance_combo!=lead(drug_substance_combo) | is.na(dcnextuse_substance)) %>%
  ungroup() %>%
  analysis$cached2("all_scripts_interim_8", indexes=c("patid", "date"))

#all_scripts %>% count()
#155,411,996


# Add 'gaps': defined as break of >6 months (183 days) in prescribing of combination
## Update start and stop dates based on these

all_scripts <- all_scripts %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(stopgap_class=ifelse(dcnextuse_class>(!!win$drug_gap) & drug_class_combo==lead(drug_class_combo), 1L, NA),
         startgap_class=ifelse((dcprevuse_class>(!!win$drug_gap) | is.na(dcprevuse_class)), 1L, NA),
         dcstop_class=ifelse(!is.na(stopgap_class) & stopgap_class==1 & dcstop_class==0, 1L, dcstop_class),
         dcstart_class=ifelse(!is.na(startgap_class) & startgap_class==1 & dcstart_class==0, 1L, dcstart_class),
         
         stopgap_substance=ifelse(dcnextuse_substance>(!!win$drug_gap) & drug_substance_combo==lead(drug_substance_combo), 1L, NA),
         startgap_substance=ifelse((dcprevuse_substance>(!!win$drug_gap) | is.na(dcprevuse_substance)), 1L, NA),
         dcstop_substance=ifelse(!is.na(stopgap_substance) & stopgap_substance==1 & dcstop_substance==0, 1L, dcstop_substance),
         dcstart_substance=ifelse(!is.na(startgap_substance) & startgap_substance==1 & dcstart_substance==0, 1L, dcstart_substance)) %>%
  ungroup()


# Add in time to last prescription date for each patient (any drug class)

all_scripts <- all_scripts %>%
  group_by(patid) %>%
  mutate(timetolastpx=datediff(max(date, na.rm=TRUE), date)) %>%
  ungroup() %>%
  analysis$cached2("all_scripts", indexes=c("patid", "date"))

#all_scripts %>% count()
#155,411,996

############################################################################################

# combo_class_start_stop = 1 line per patid / drug combo instance (continuous period of drug combo use) BASED ON DRUG CLASSES
# Next section of code is similar, but based on drug substances

# Similar process to that for drug classes above:
## Just keep dates where a drug is started or stopped
## Pull out start and stop dates on rows where dcstart==1
## Each row either has both start and stop date, or start on one date and next date for same patid will be stop date (as can only be on one drug combo at once)

combo_class_start_stop <- all_scripts %>%
  filter(dcstart_class==1 | dcstop_class==1) %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(dcstartdate=if_else(dcstart_class==1, date, as.Date(NA)),
         dcstopdate=if_else(dcstart_class==1 & dcstop_class==1, date, 
                            if_else(dcstart_class==1 & dcstop_class==0, lead(date), as.Date(NA)))) %>%
  ungroup() %>%
  analysis$cached2("combo_class_start_stop_interim_1", indexes=c("patid", "dcstart_class"))


# Just keep rows where dcstart==1 - 1 row per drug combo instance, and only keep variables which apply to whole instance

combo_class_start_stop <- combo_class_start_stop %>%
  filter(dcstart_class==1) %>%
  select(patid, drug_class_combo, numdrugs_class, dcstartdate, dcstopdate, Acarbose, DPP4, GIPGLP1, Glinide, GLP1, INS, MFN, SGLT2, SU, TZD, INS_startdate, INS_stopdate, basal_ins_within_6_months, bolus_ins_within_6_months, intermediate_ins_within_6_months, mix_ins_within_6_months) %>%
  analysis$cached2("combo_class_start_stop_interim_2", indexes=c("patid", "dcstartdate"))

#combo_class_start_stop %>% count()
#7,207,116


# Add drugcomborder count within each patid: how many periods of medication have they had
## Also add 'nextdcdate': date next combination started (use stop date if last combination before end of prescriptions)

combo_class_start_stop <- combo_class_start_stop %>%
  group_by(patid) %>%
  dbplyr::window_order(dcstartdate) %>%
  mutate(drugcomboorder=row_number(),
         nextdcdate=if_else(is.na(lead(dcstartdate)), dcstopdate, lead(dcstartdate))) %>%
  ungroup() %>%
  analysis$cached2("combo_class_start_stop_interim_3", indexes=c("patid", "dcstartdate"))


# Define what current and next drug combination represents in terms of adding/removing/swapping

combo_class_start_stop <- combo_class_start_stop %>%
  mutate(add=0L,
         adddrug=NA,
         rem=0L,
         remdrug=NA,
         nextadd=0L,
         nextadddrug=NA,
         nextrem=0L,
         nextremdrug=NA
  )

for (i in drugclasses) {
  
  drug_col <- as.symbol(i)
  
  combo_class_start_stop <- combo_class_start_stop %>%
    group_by(patid) %>%
    dbplyr::window_order(drugcomboorder) %>%
    mutate(add=ifelse(drug_col==1 & !is.na(lag(drug_col)) & lag(drug_col)==0, add+1L, add),
           adddrug=ifelse(drug_col==1 & !is.na(lag(drug_col)) & lag(drug_col)==0,
                          ifelse(is.na(adddrug), i, paste(adddrug, "&", i)), adddrug),
           
           rem=ifelse(drug_col==0 & !is.na(lag(drug_col)) & lag(drug_col)==1, rem+1L, rem),
           remdrug=ifelse(drug_col==0 & !is.na(lag(drug_col)) & lag(drug_col)==1, ifelse(is.na(remdrug), i, paste(remdrug, "&", i)), remdrug),
           
           nextrem=ifelse(drug_col==1 & !is.na(lead(drug_col)) & lead(drug_col)==0, nextrem+1L, nextrem),
           nextremdrug=ifelse(drug_col==1 & !is.na(lead(drug_col)) & lead(drug_col)==0, ifelse(is.na(nextremdrug), i, paste(nextremdrug, "&", i)), nextremdrug),
           
           nextadd=ifelse(drug_col==0 & !is.na(lead(drug_col)) & lead(drug_col)==1, nextadd+1L, nextadd),
           nextadddrug=ifelse(drug_col==0 & !is.na(lead(drug_col)) & lead(drug_col)==1, ifelse(is.na(nextadddrug), i, paste(nextadddrug, "&", i)), nextadddrug)) %>%
    ungroup()
}

combo_class_start_stop <- combo_class_start_stop %>% analysis$cached2("combo_class_start_stop_interim_4", indexes=c("patid", "dcstartdate"))


combo_class_start_stop <- combo_class_start_stop %>%
  
  mutate(swap=add>=1 & rem>=1,
         nextswap=nextadd>=1 & nextrem>=1,
         
         drugchange=case_when(
           add>=1 & rem==0 ~ "add",
           add==0 & rem>=1 ~ "remove",
           add>=1 & rem>=1 ~ "swap",
           add==0 & rem==0 & drugcomboorder==1 ~ "start of px",
           add==0 & rem==0 & drugcomboorder!=1 ~ "stop - break"),
         
         nextdrugchange=case_when(
           nextadd>=1 & nextrem==0 ~ "add",
           nextadd==0 & nextrem>=1 ~ "remove",
           nextadd>=1 & nextrem>=1 ~ "swap",
           nextadd==0 & nextrem==0 & nextdcdate!=dcstopdate ~ "stop - break",
           nextadd==0 & nextrem==0 & nextdcdate==dcstopdate ~ "stop - end of px")) %>%
  
  analysis$cached2("combo_class_start_stop_interim_5", indexes=c("patid", "dcstartdate"))



# Add date of next drug combination (if last combination or before break, use stop date of current combination), date when a different drug class added or removed, and date when previous combination first prescribed

combo_class_start_stop <- combo_class_start_stop %>%
  group_by(patid) %>%
  dbplyr::window_order(dcstartdate) %>%
  mutate(datechange_class=ifelse(is.na(lead(dcstartdate)) | datediff(lead(dcstartdate), dcstopdate)>(!!win$drug_gap), dcstopdate, lead(dcstartdate)),
         dateaddrem_class=ifelse(is.na(lead(dcstartdate)), NA, lead(dcstartdate)),
         dateprevcombo_class=lag(dcstartdate)) %>%
  ungroup()


# Add variable to indicate whether multiple drug classes started on the same day, plus timetochange, timetoaddrem and timeprevcombo variables

combo_class_start_stop <- combo_class_start_stop %>%
  mutate(multi_drug_start_class=ifelse(add>1 | (drugcomboorder==1 & numdrugs_class>1), 1L, 0L),
         timetochange_class=datediff(datechange_class, dcstartdate),
         timetoaddrem_class=datediff(dateaddrem_class, dcstartdate),
         timeprevcombo_class=datediff(dcstartdate, dateprevcombo_class)) %>% 
  analysis$cached2("combo_class_start_stop", indexes=c("patid", "dcstartdate"))

#combo_class_start_stop %>% count()
#7,207,116


############################################################################################

# combo_substance_start_stop = 1 line per patid / drug combo instance (continuous period of drug combo use) BASED ON DRUG SUBSTANCES
# Previous section of code is similar, but based on drug substances

# Similar process to that for drug classes above:
## Just keep dates where a drug is started or stopped
## Pull out start and stop dates on rows where dcstart==1
## Each row either has both start and stop date, or start on one date and next date for same patid will be stop date (as can only be on one drug combo at once)

combo_substance_start_stop <- all_scripts %>%
  filter(dcstart_substance==1 | dcstop_substance==1) %>%
  group_by(patid) %>%
  dbplyr::window_order(date) %>%
  mutate(dcstartdate=if_else(dcstart_substance==1, date, as.Date(NA)),
         dcstopdate=if_else(dcstart_substance==1 & dcstop_substance==1, date, 
                            if_else(dcstart_substance==1 & dcstop_substance==0, lead(date), as.Date(NA)))) %>%
  ungroup() %>%
  analysis$cached2("combo_substance_start_stop_interim_1", indexes=c("patid", "dcstart_substance"))


# Just keep rows where dcstart==1 - 1 row per drug combo instance, and only keep variables which apply to whole instance

combo_substance_start_stop <- combo_substance_start_stop %>%
  filter(dcstart_substance==1) %>%
  select(patid, drug_substance_combo, numdrugs_substance, dcstartdate, dcstopdate, all_of(drugclasses), all_of(drugsubstances), INS_startdate, INS_stopdate, basal_ins_within_6_months, bolus_ins_within_6_months, intermediate_ins_within_6_months, mix_ins_within_6_months) %>%
  analysis$cached2("combo_substance_start_stop_interim_2", indexes=c("patid", "dcstartdate"))

#combo_substance_start_stop %>% count()
#7,523,780


# Add drugcomborder count within each patid: how many periods of medication have they had
## Also add 'nextdcdate': date next combination started (use stop date if last combination before end of prescriptions)

combo_substance_start_stop <- combo_substance_start_stop %>%
  group_by(patid) %>%
  dbplyr::window_order(dcstartdate) %>%
  mutate(drugcomboorder=row_number(),
         nextdcdate=if_else(is.na(lead(dcstartdate)), dcstopdate, lead(dcstartdate))) %>%
  ungroup() %>%
  analysis$cached2("combo_substance_start_stop_interim_3", indexes=c("patid", "dcstartdate"))


# Define what current and next drug combination represents in terms of adding/removing/swapping

combo_substance_start_stop <- combo_substance_start_stop %>%
  mutate(add=0L,
         adddrug=NA,
         rem=0L,
         remdrug=NA,
         nextadd=0L,
         nextadddrug=NA,
         nextrem=0L,
         nextremdrug=NA
  )

for (i in drugsubstances) {
  
  drug_col <- as.symbol(i)
  
  combo_substance_start_stop <- combo_substance_start_stop %>%
    group_by(patid) %>%
    dbplyr::window_order(drugcomboorder) %>%
    mutate(add=ifelse(drug_col==1 & !is.na(lag(drug_col)) & lag(drug_col)==0, add+1L, add),
           adddrug=ifelse(drug_col==1 & !is.na(lag(drug_col)) & lag(drug_col)==0,
                          ifelse(is.na(adddrug), i, paste(adddrug, "&", i)), adddrug),
           
           rem=ifelse(drug_col==0 & !is.na(lag(drug_col)) & lag(drug_col)==1, rem+1L, rem),
           remdrug=ifelse(drug_col==0 & !is.na(lag(drug_col)) & lag(drug_col)==1, ifelse(is.na(remdrug), i, paste(remdrug, "&", i)), remdrug),
           
           nextrem=ifelse(drug_col==1 & !is.na(lead(drug_col)) & lead(drug_col)==0, nextrem+1L, nextrem),
           nextremdrug=ifelse(drug_col==1 & !is.na(lead(drug_col)) & lead(drug_col)==0, ifelse(is.na(nextremdrug), i, paste(nextremdrug, "&", i)), nextremdrug),
           
           nextadd=ifelse(drug_col==0 & !is.na(lead(drug_col)) & lead(drug_col)==1, nextadd+1L, nextadd),
           nextadddrug=ifelse(drug_col==0 & !is.na(lead(drug_col)) & lead(drug_col)==1, ifelse(is.na(nextadddrug), i, paste(nextadddrug, "&", i)), nextadddrug)) %>%
    ungroup()
}

combo_substance_start_stop <- combo_substance_start_stop %>% analysis$cached2("combo_substance_start_stop_interim_4", indexes=c("patid", "dcstartdate"))


combo_substance_start_stop <- combo_substance_start_stop %>%
  
  mutate(swap=add>=1 & rem>=1,
         nextswap=nextadd>=1 & nextrem>=1,
         
         drugchange=case_when(
           add>=1 & rem==0 ~ "add",
           add==0 & rem>=1 ~ "remove",
           add>=1 & rem>=1 ~ "swap",
           add==0 & rem==0 & drugcomboorder==1 ~ "start of px",
           add==0 & rem==0 & drugcomboorder!=1 ~ "stop - break"),
         
         nextdrugchange=case_when(
           nextadd>=1 & nextrem==0 ~ "add",
           nextadd==0 & nextrem>=1 ~ "remove",
           nextadd>=1 & nextrem>=1 ~ "swap",
           nextadd==0 & nextrem==0 & nextdcdate!=dcstopdate ~ "stop - break",
           nextadd==0 & nextrem==0 & nextdcdate==dcstopdate ~ "stop - end of px")) %>%
  
  analysis$cached2("combo_substance_start_stop_interim_5", indexes=c("patid", "dcstartdate"))



# Add time until next drug combination (if last combination or before break, use stop date of current combination), time until a different drug substance added or removed, and time since previous combination prescribed, as well as date of next drug combo

combo_substance_start_stop <- combo_substance_start_stop %>%
  group_by(patid) %>%
  dbplyr::window_order(dcstartdate) %>%
  mutate(datechange_substance=ifelse(is.na(lead(dcstartdate)) | datediff(lead(dcstartdate), dcstopdate)>(!!win$drug_gap), dcstopdate, lead(dcstartdate)),
         dateaddrem_substance=ifelse(is.na(lead(dcstartdate)), NA, lead(dcstartdate)),
         dateprevcombo_substance=lag(dcstartdate)) %>%
  ungroup()


# Add variable to indicate whether multiple drug substances started on the same day, plus timetochange, timetoaddrem and timeprevcombo variables

combo_substance_start_stop <- combo_substance_start_stop %>%
  mutate(multi_drug_start_substance=ifelse(add>1 | (drugcomboorder==1 & numdrugs_substance>1), 1L, 0L),
         timetochange_substance=datediff(datechange_substance, dcstartdate),
         timetoaddrem_substance=datediff(dateaddrem_substance, dcstartdate),
         timeprevcombo_substance=datediff(dcstartdate, dateprevcombo_substance)) %>% 
  analysis$cached2("combo_substance_start_stop", indexes=c("patid", "dcstartdate"))

#combo_substance_start_stop %>% count()
#7,523,780


############################################################################################

# Combine combo_start_stop tables
## Only include variables which we are currently using and binary drug class / drug substance variables (Acarbose columns from two tables are identical: remove from drug class table)
## Add ncurrtx variable: number of distinct major drug CLASSES (DPP4, GIPGLP1, GLP1, INS, MFN, SGLT2, SU, TZD - i.e. not Acarbose or Glinides), not including one being initiated (i.e. DPP4+GIPGLP1+GLP1+INS+MFN+SGLT2+SU+TZD)
## If rows are only present when considering drug substance changes, ncurrtx is missing (NA)

## Copy down and recalculate timetochange_class, timetoaddrem_class and timeprevcombo_class for all rows

combo_start_stop <- combo_substance_start_stop %>%
  select(patid, dcstartdate, dcstopdate_substance=dcstopdate, drug_substance_combo, datechange_substance, dateaddrem_substance, dateprevcombo_substance, multi_drug_start_substance, all_of(drugsubstances), timetochange_substance, timetoaddrem_substance, timeprevcombo_substance, INS_startdate, INS_stopdate, basal_ins_within_6_months, bolus_ins_within_6_months, intermediate_ins_within_6_months, mix_ins_within_6_months) %>%
  left_join((combo_class_start_stop %>% select(patid, dcstartdate, dcstopdate_class=dcstopdate, drug_class_combo, datechange_class, dateaddrem_class, dateprevcombo_class, multi_drug_start_class, all_of(drugclasses), -Acarbose, timetochange_class, timetoaddrem_class, timeprevcombo_class)), by=c("patid", "dcstartdate")) %>%
  mutate(drug_class_combo_change=ifelse(!is.na(dcstopdate_class), 1L, 0L)) %>%
  
  group_by(patid) %>%
  dbplyr::window_order(dcstartdate) %>%
  mutate(drug_class_changes=cumsum(drug_class_combo_change==1)) %>%
  dbplyr::window_order() %>%
  ungroup() %>%
  analysis$cached2("combo_start_stop_interim_1", indexes=c("patid", "drug_class_changes"))


combo_start_stop <- combo_start_stop %>%
  group_by(patid, drug_class_changes) %>%
  mutate(datechange_class=max(datechange_class, na.rm=TRUE),
         dateaddrem_class=max(dateaddrem_class, na.rm=TRUE),
         dateprevcombo_class=max(dateprevcombo_class, na.rm=TRUE),
         
         Acarbose=max(Acarbose, na.rm=TRUE),
         DPP4=max(DPP4, na.rm=TRUE),
         GIPGLP1=max(GIPGLP1, na.rm=TRUE),
         Glinide=max(Glinide, na.rm=TRUE),
         GLP1=max(GLP1, na.rm=TRUE),
         INS=max(INS, na.rm=TRUE),
         MFN=max(MFN, na.rm=TRUE),
         SGLT2=max(SGLT2, na.rm=TRUE),
         SU=max(SU, na.rm=TRUE),
         TZD=max(TZD, na.rm=TRUE)) %>%
  
  ungroup() %>%
  
  mutate(timetochange_class=datediff(datechange_class, dcstartdate),
         timetoaddrem_class=datediff(dateaddrem_class, dcstartdate),
         timeprevcombo_class=datediff(dcstartdate, dateprevcombo_class)) %>%
  
  select(patid, dcstartdate, dcstopdate_class, drug_class_combo, timetochange_class, timetoaddrem_class, timeprevcombo_class, multi_drug_start_class, all_of(drugclasses), dcstopdate_substance, drug_substance_combo, timetochange_substance, timetoaddrem_substance, timeprevcombo_substance, multi_drug_start_substance, all_of(drugsubstances), INS_startdate, INS_stopdate, basal_ins_within_6_months, bolus_ins_within_6_months, intermediate_ins_within_6_months, mix_ins_within_6_months) %>%
  mutate(ncurrtx=DPP4+GIPGLP1+GLP1+INS+MFN+SGLT2+SU+TZD-1) %>%
  analysis$cached2("combo_start_stop", indexes=c("patid", "dcstartdate"))

#combo_start_stop %>% count()
#7,523,780
