
# Settings, lists and per-cohort entries used by every script (source this file first, then 00_functions.R)
# Functions in 00_functions.R read these objects; nothing here touches the database


############################################################################################

# Run settings

stage <- "c_"                 # prefix of every table built in the rewrite (c_<current name>)
use_archived_lists <- TRUE    # TRUE: each cohort uses the item lists copied from the archived scripts (parity); FALSE: every cohort uses master
n_workers <- 1                # parallel loops; 1 = sequential

cprd_env <- "diabetes-jun2024"
cprd_conf <- "~/.aurum.yaml"
codelist_version <- "01/06/2024"

townsend_dir <- "../CPRD_Aurum/Mastermind/Townsend lookups/"   # IMD2019 and Townsend lookup files (CPRD_Aurum repo, relative to this repo)


############################################################################################

# Windows and thresholds (days)

win <- list(
  pre_index = 0,                              # code events pre-index: date <= index + this (default upper of pre_index())
  leeway = 7,                                 # smoking / alcohol / CKD stage pre-index: date <= index + this; CKD post-index stages: > index + this
  biomarker = c(lower = -730, upper = 7),     # closest value base window (days from the index date)
  hba1c = c(lower = -183, upper = 7),         # HbA1c closest value window
  bmi_fill_after = 365,                       # at_diag / 3yr BMI fill: readings up to this many days after the index come first
  bmi_fill_before = 1825,                     # at_diag / 3yr BMI fill: else readings up to this many days before the index
  prior_emerg = 730.5,                        # at_diag / 3yr: prior emergency admission window (days before the index)
  qrisk2_smoking = 1826,                      # QRISK2 smoking: codes within 5 years
  drug_gap = 183,                             # new drug or combination period after a gap of more than this (07_drug_periods, MM 01)
  efi_n = 36                                  # eFI denominator
)


############################################################################################

# Lists: one master list per kind; parity vectors copy today's script vectors per cohort

cohorts <- c("at_diag", "3yr", "prev", "mm")

master <- list(
  biomarkers = c("weight", "height", "bmi", "fastingglucose", "hdl", "triglyceride", "creatinine_blood", "ldl", "alt", "ast",
                 "totalcholesterol", "dbp", "sbp", "acr", "albumin_blood", "bilirubin", "haematocrit", "haemoglobin", "pcr",
                 "albumin_urine", "creatinine_urine", "eosinophils"),
  comorbidities = c("af", "angina", "anxiety_disorders", "asthma", "bph", "bronchiectasis", "ckd5_code", "cld", "copd",
                    "cysticfibrosis", "dementia", "dka", "falls", "fh_diabetes", "fh_premature_cvd", "frailty_simple",
                    "haem_cancer", "heartfailure", "hosp_cause_majoramputation", "hosp_cause_minoramputation", "hypertension",
                    "ihd", "incident_mi", "incident_stroke", "lowerlimbfracture", "micturition_control", "myocardialinfarction",
                    "osteoporosis", "otherneuroconditions", "pad", "pulmonaryfibrosis", "pulmonaryhypertension", "revasc",
                    "rheumatoidarthritis", "solid_cancer", "solidorgantransplant", "stroke", "tia", "unstableangina",
                    "urinary_frequency", "volume_depletion", "non_severe_retinopathy", "severe_retinopathy",
                    "non_severe_neuropathy", "painful_peripheral_neuropathy", "neuropathic_pain",
                    "foot_ulcer_infection_ischaemia", "gastroparesis", "charcot_foot", "lower_limb_amputation",
                    "vitreous_and_pre_retinal_haemorrhage", "blindness_and_visual_impairment", "acutepancreatitis",
                    "chronicpancreatitis", "pancreaticcancer", "surgicalpancreaticresection", "qresearch_polycystic_ovaries",
                    "qresearch_learning_disability", "qresearch_bipolardepressionorschizophrenia", "haemochromatosis",
                    "diabeticnephropathy", "neuropathy", "retinopathy", "ukpds_photocoagulation", "genital_infection",
                    "genital_infection_nonspec", "hypoglycaemia"),
  meds = c("ace_inhibitors", "beta_blockers", "ca_channel_blockers", "thiazide_diuretics", "loop_diuretics", "ksparing_diuretics",
           "statins", "arb", "finerenone", "oralsteroids", "antipsychotics", "definite_genital_infection_meds",
           "topical_candidal_meds", "oestrogens"),
  efi = c("efi_activity_limitation", "efi_anaemia_haematinic_deficiency", "efi_arthritis", "efi_atrial_fibrillation",
          "efi_cerebrovascular_disease", "efi_chronic_kidney_disease", "efi_diabetes", "efi_dizziness", "efi_dyspnoea", "efi_falls",
          "efi_foot_problems", "efi_fragility_fracture", "efi_hearing_impairment", "efi_heart_failure", "efi_heart_valve_disease",
          "efi_housebound", "efi_hypertension", "efi_hypotension_syncope", "efi_ischaemic_heart_disease",
          "efi_memory_cognitive_problems", "efi_mobility_and_transfer_problems", "efi_osteoporosis", "efi_parkinsonism_tremor",
          "efi_peptic_ulcer", "efi_peripheral_vascular_disease", "efi_requirement_for_care", "efi_respiratory_disease",
          "efi_skin_ulcer", "efi_sleep_disturbance", "efi_social_vulnerability", "efi_thyroid_disease", "efi_urinary_incontinence",
          "efi_urinary_system_disease", "efi_visual_impairment", "efi_weight_loss_anorexia"),
  response = c("weight", "bmi", "fastingglucose", "hdl", "triglyceride", "creatinine_blood", "ldl", "alt", "ast", "totalcholesterol",
               "dbp", "sbp", "acr", "hba1c", "egfr", "albumin_blood", "bilirubin", "haematocrit", "haemoglobin", "pcr",
               "acr_from_separate", "eosinophils")
)

# Today's vectors per cohort (copied from the archived scripts; to be removed once the new tables are accepted)
parity <- list(
  at_diag = list(
    biomarkers = c("weight", "height", "bmi", "hdl", "triglyceride", "creatinine_blood", "ldl", "alt", "ast", "totalcholesterol",
                   "dbp", "sbp", "acr", "fastingglucose"),
    comorbidities = c("af", "angina", "anxiety_disorders", "asthma", "bph", "bronchiectasis", "ckd5_code", "cld", "copd",
                      "cysticfibrosis", "dementia", "dka", "falls", "fh_diabetes", "fh_premature_cvd", "frailty_simple",
                      "haem_cancer", "heartfailure", "hosp_cause_majoramputation", "hosp_cause_minoramputation", "hypertension",
                      "ihd", "incident_mi", "incident_stroke", "lowerlimbfracture", "micturition_control", "myocardialinfarction",
                      "osteoporosis", "otherneuroconditions", "pad", "pulmonaryfibrosis", "pulmonaryhypertension", "revasc",
                      "rheumatoidarthritis", "solid_cancer", "solidorgantransplant", "stroke", "tia", "unstableangina",
                      "urinary_frequency", "volume_depletion", "non_severe_retinopathy", "severe_retinopathy",
                      "non_severe_neuropathy", "painful_peripheral_neuropathy", "neuropathic_pain",
                      "foot_ulcer_infection_ischaemia", "gastroparesis", "charcot_foot", "lower_limb_amputation",
                      "vitreous_and_pre_retinal_haemorrhage", "blindness_and_visual_impairment", "acutepancreatitis",
                      "chronicpancreatitis", "pancreaticcancer", "surgicalpancreaticresection", "qresearch_polycystic_ovaries",
                      "qresearch_learning_disability", "qresearch_bipolardepressionorschizophrenia", "haemochromatosis"),
    meds = c("ace_inhibitors", "beta_blockers", "ca_channel_blockers", "thiazide_diuretics", "loop_diuretics", "ksparing_diuretics",
             "statins", "arb", "finerenone", "oralsteroids", "antipsychotics"),
    efi = master$efi
  ),
  `3yr` = list(
    biomarkers = c("weight", "height", "bmi", "hdl", "triglyceride", "creatinine_blood", "ldl", "alt", "ast", "totalcholesterol",
                   "dbp", "sbp", "acr", "fastingglucose"),
    comorbidities = c("af", "angina", "anxiety_disorders", "asthma", "bph", "bronchiectasis", "ckd5_code", "cld", "copd",
                      "cysticfibrosis", "dementia", "dka", "falls", "fh_diabetes", "fh_premature_cvd", "frailty_simple",
                      "haem_cancer", "heartfailure", "hosp_cause_majoramputation", "hosp_cause_minoramputation", "hypertension",
                      "ihd", "incident_mi", "incident_stroke", "lowerlimbfracture", "micturition_control", "myocardialinfarction",
                      "osteoporosis", "otherneuroconditions", "pad", "pulmonaryfibrosis", "pulmonaryhypertension", "revasc",
                      "rheumatoidarthritis", "solid_cancer", "solidorgantransplant", "stroke", "tia", "unstableangina",
                      "urinary_frequency", "volume_depletion", "non_severe_retinopathy", "severe_retinopathy",
                      "non_severe_neuropathy", "painful_peripheral_neuropathy", "neuropathic_pain",
                      "foot_ulcer_infection_ischaemia", "gastroparesis", "charcot_foot", "lower_limb_amputation",
                      "vitreous_and_pre_retinal_haemorrhage", "blindness_and_visual_impairment", "acutepancreatitis",
                      "chronicpancreatitis", "pancreaticcancer", "surgicalpancreaticresection", "qresearch_polycystic_ovaries",
                      "qresearch_learning_disability", "qresearch_bipolardepressionorschizophrenia"),
    meds = c("ace_inhibitors", "beta_blockers", "ca_channel_blockers", "thiazide_diuretics", "loop_diuretics", "ksparing_diuretics",
             "statins", "arb", "finerenone", "oralsteroids", "antipsychotics"),
    efi = master$efi
  ),
  prev = list(
    biomarkers = c("weight", "height", "bmi", "hdl", "triglyceride", "creatinine_blood", "ldl", "alt", "ast", "totalcholesterol",
                   "dbp", "sbp", "acr", "albumin_urine", "creatinine_urine"),
    comorbidities = c("af", "angina", "asthma", "bronchiectasis", "ckd5_code", "cld", "copd", "cysticfibrosis", "dementia",
                      "diabeticnephropathy", "haem_cancer", "heartfailure", "hypertension", "ihd", "myocardialinfarction",
                      "neuropathy", "otherneuroconditions", "pad", "pulmonaryfibrosis", "pulmonaryhypertension", "retinopathy",
                      "revasc", "rheumatoidarthritis", "solid_cancer", "solidorgantransplant", "stroke", "tia", "fh_premature_cvd",
                      "frailty_simple"),
    meds = c("ace_inhibitors", "beta_blockers", "ca_channel_blockers", "thiazide_diuretics", "loop_diuretics",
             "ksparing_diuretics", "statins"),     # ca_channel_blockers = jun2024 name of calcium_channel_blockers
    efi = NULL
  ),
  mm = list(
    biomarkers = master$biomarkers,
    comorbidities = c("af", "angina", "anxiety_disorders", "asthma", "bph", "bronchiectasis", "ckd5_code", "cld", "copd",
                      "cysticfibrosis", "dementia", "diabeticnephropathy", "dka", "falls", "fh_diabetes", "fh_premature_cvd",
                      "frailty_simple", "haem_cancer", "heartfailure", "hosp_cause_majoramputation", "hosp_cause_minoramputation",
                      "hypertension", "ihd", "incident_mi", "incident_stroke", "lowerlimbfracture", "micturition_control",
                      "myocardialinfarction", "osteoporosis", "otherneuroconditions", "pad", "pulmonaryfibrosis",
                      "pulmonaryhypertension", "revasc", "rheumatoidarthritis", "solid_cancer", "solidorgantransplant", "stroke",
                      "tia", "ukpds_photocoagulation", "unstableangina", "urinary_frequency", "volume_depletion",
                      "genital_infection", "genital_infection_nonspec", "hypoglycaemia"),
    meds = c("ace_inhibitors", "beta_blockers", "ca_channel_blockers", "thiazide_diuretics", "loop_diuretics", "ksparing_diuretics",
             "statins", "arb", "finerenone", "oralsteroids", "definite_genital_infection_meds", "topical_candidal_meds",
             "oestrogens"),
    efi = master$efi,
    response = master$response
  )
)

# Long codelist names shortened for table names (64-character limit); same map for every cohort
short_map <- c(vitreous_and_pre_retinal_haemorrhage = "vitreous_and_pre_haemorrhage",
               painful_peripheral_neuropathy = "painful_neuropathy",
               foot_ulcer_infection_ischaemia = "foot_ulcer_ischaemia",
               blindness_and_visual_impairment = "blindness_and_vis_impairment",
               qresearch_bipolardepressionorschizophrenia = "qresearch_bipolarschiz",
               qresearch_learning_disability = "qresearch_learningdisab",
               efi_mobility_and_transfer_problems = "efi_mobility_transfer")

# Items made from another item's raw table (the primary_* ones keep d_order==1 rows of the ICD10 table)
derived_codes <- list(
  primary_hhf = list(from = "heartfailure", source = "icd10", filter = "d_order==1"),
  primary_incident_mi = list(from = "incident_mi", source = "icd10", filter = "d_order==1"),
  primary_incident_stroke = list(from = "incident_stroke", source = "icd10", filter = "d_order==1"),
  frailty_mild = list(from = "frailty_simple", source = "gp", filter = "frailty_simple_cat=='Mild'"),
  frailty_moderate = list(from = "frailty_simple", source = "gp", filter = "frailty_simple_cat=='Moderate'"),
  frailty_severe = list(from = "frailty_simple", source = "gp", filter = "frailty_simple_cat=='Severe'"),
  fh_diabetes_positive = list(from = "fh_diabetes", source = "gp", filter = "fh_diabetes_cat!='negative'"),
  fh_diabetes_negative = list(from = "fh_diabetes", source = "gp", filter = "fh_diabetes_cat=='negative'")
)

# OPCS4 match when pulling raw procedure codes (exact: codelist code equals OPCS; prefix: OPCS LIKE code%)
opcs_match <- c(at_diag = "exact", `3yr` = "exact", prev = "exact", mm = "prefix")
## Fix, not active: exact matching misses 3-character OPCS4 codes (K40 never equals K401), and ICD10 codes written
## without the dot (E145) never match the dotted HES / ONS codes (E14.5). Prefix match for every cohort, and compare
## codes with dots and a trailing X removed on both sides (pull_codes() in 00_functions.R and the joins in 05_death_causes.R)
# opcs_match <- c(at_diag = "prefix", `3yr` = "prefix", prev = "prefix", mm = "prefix")
# code_norm <- TRUE   # join on REPLACE(code, '.', '') LIKE CONCAT(REPLACE(TRIM(TRAILING 'X' FROM list_code), '.', ''), '%')


############################################################################################

# Code sources per item come from the codelists on the server (sources_of() in 00_functions.R)
no_icd10 <- "hypertension"   # items whose ICD10 codes are not used (hypertension is diagnosed in primary care)


############################################################################################

# Output column names (templates; {i} = item) for earliest / latest / flag / first-post columns

code_out <- list(
  ad_comorb = c(earliest = "pre_index_date_earliest_{i}", latest = "pre_index_date_latest_{i}",
                flag = "pre_index_date_{i}", post = "post_index_date_first_{i}"),
  ad_meds = c(earliest = "pre_index_date_earliest_{i}", latest = "pre_index_date_latest_{i}", post = "post_index_date_first_{i}"),
  ad_efi = c(earliest = "pre_index_date_earliest_{i}", flag = "pre_index_date_{i}"),
  mm_comorb = c(earliest = "predrug_earliest_{i}", latest = "predrug_latest_{i}", flag = "predrug_{i}", post = "postdrug_first_{i}"),
  mm_meds = c(earliest = "predrug_earliest_{i}", latest = "predrug_latest_{i}", post = "postdrug_first_{i}"),
  mm_efi = c(earliest = "predrug_earliest_{i}", flag = "predrug_{i}")
)
# 3yr and Prevalent use the at_diag names

# Code-event renames applied after the loops (old -> new, in the final comorbidity / meds table)
code_renames <- list(
  at_diag = c(severe_retinopathy = "proliferative_retinopathy"),
  `3yr` = c(severe_retinopathy = "proliferative_retinopathy"),
  mm = c(genital_infection = "medspecific_gi", definite_genital_infection_meds = "prodspecific_gi")
)

# Time-point keys of each cohort: columns that identify a row, and the index column in the index table
keys_for <- list(
  at_diag = list(keys = "patid", index_col = "index_date"),
  `3yr` = list(keys = "patid", index_col = "index_date"),
  prev = list(keys = "patid", index_col = "index_date"),
  mm = list(keys = c("patid", "dstartdate", "drug_substance"), index_col = "dstartdate",
            out_keys = c("patid", "dstartdate", "drug_class", "drug_substance", "drug_instance"))
)


############################################################################################

# Closest-value entries (the MM entries are at the top of the MM scripts). Base entry: window from win$biomarker, target 0, testvalue ascending, last tie diff,
# NULL rows count for the closest time, NULL pick dropped. Every other entry lists what differs.

cv_base <- list(form = "closest", keys = "patid", index_col = "index_date", diff = "datediff",
                window = "fixed", lower = win$biomarker[["lower"]], upper = win$biomarker[["upper"]], target = 0,
                desc_for = "egfr", tie_diff = TRUE, drop_null = TRUE,
                out = c(value = "pre{b}", date = "pre{b}date", diff = "pre{b}datediff"), out_for = NULL,
                prepare = NULL, mid = NULL, derive = NULL, select = NULL, tail = NULL)

cv_mk <- function(...) { x <- list(...); e <- cv_base; for (n in names(x)) e[n] <- list(x[[n]]); e }

cv_entries <- list(
  # at_diag, 3yr, Prevalent (index = constant date, no join)
  ad_base = cv_mk(),
  ad_hba1c = cv_mk(lower = win$hba1c[["lower"]], upper = win$hba1c[["upper"]], desc_for = NULL),
  ad_bmi_fill = cv_mk(form = "bmi_fill"),
  `3y_base` = cv_mk(),
  `3y_hba1c` = cv_mk(lower = win$hba1c[["lower"]], upper = win$hba1c[["upper"]], desc_for = NULL),
  `3y_bmi_fill` = cv_mk(form = "bmi_fill"),
  pv_base = cv_mk(out_for = list(hba1c = c(value = "prehba1c2yrs", date = "prehba1cdate2yrs", diff = "prehba1cdatediff2yrs"))),
  pv_hba1c = cv_mk(lower = win$hba1c[["lower"]], upper = win$hba1c[["upper"]], desc_for = NULL)
)


############################################################################################

# Biomarker cleaning rules (anything not listed: standard limits + units + same-day mean)

biomarker_rules <- c(eosinophils = "eosinophils", haematocrit = "haematocrit", haemoglobin = "haemoglobin",
                     albumin_urine = "albumin_urine", creatinine_urine = "creatinine_urine", hba1c = "hba1c")


############################################################################################

# Raw pull indexes (as the archived scripts), per kind

raw_indexes <- list(
  biomarker = c("patid", "obsdate", "testvalue", "numunitid"),
  hba1c = c("patid", "obsdate", "testvalue", "numunitid"),
  gp = c("patid", "obsdate"),
  icd10 = c("patid", "epistart"),
  opcs4 = c("patid", "evdate"),
  prodcodes = c("patid", "date")
)

# Death causes: stub, ICD10 codelist, flag name stem (primary table has {flag}_death_primary_cause)
# primary_only: no secondary / any table (stroke, mi); the cancer composites are built from haem + solid
death_causes <- list(
  list(stub = "cv", codelist = "icd10_cv_death", flag = "cv"),
  list(stub = "hf", codelist = "icd10_heartfailure", flag = "hf"),
  list(stub = "kf", codelist = "icd10_kf_death", flag = "kf"),
  list(stub = "stroke", codelist = "icd10_stroke", flag = "stroke", primary_only = TRUE),
  list(stub = "mi", codelist = "icd10_myocardialinfarction", flag = "mi", primary_only = TRUE),
  list(stub = "hyperglycaemia", codelist = "icd10_ukpds_hyperglycaemic_death", flag = "hyperglycaemia"),
  list(stub = "hypoglycaemia", codelist = "icd10_hypoglycaemia", flag = "hypoglycaemia"),
  list(stub = "pvd", codelist = "icd10_ukpds_pvd_death", flag = "pvd"),
  list(stub = "sudden", codelist = "icd10_ukpds_sudden_death", flag = "sudden"),
  list(stub = "haem_cancer", codelist = "icd10_haem_cancer", flag = "haem_cancer", cancer_part = TRUE),
  list(stub = "solid_cancer", codelist = "icd10_solid_cancer", flag = "solid_cancer", cancer_part = TRUE),
  list(stub = "pancreatic_cancer", codelist = "icd10_pancreaticcancer", flag = "pancreatic_cancer")
)

# Single codelists read by name in the shared scripts (checked with the biomarker, medication and eFI lists by report_sources())
fixed_codelists <- c("qof_diabetes", "diabetes_insipidus", "all_diabetes", "hba1c", "insulin", "ethnicity_5cat", "ethnicity_16cat",
                     "qrisk2_ethnicity", "creatinine_blood", "smoking", "qrisk2_smoking", "alcohol", vapply(death_causes, function(x) x$codelist, ""))

# Drug classes and substances (07_drug_periods.R, 01_mm_combos.R)
drug_classes <- c("Acarbose", "DPP4", "GIPGLP1", "Glinide", "GLP1", "INS", "MFN", "SGLT2", "SU", "TZD")
drug_substances <- c("Acarbose", "Albiglutide", "Alogliptin", "Canagliflozin", "Chlorpropamide", "Dapagliflozin", "Dulaglutide",
                     "Empagliflozin", "Ertugliflozin", "Exenatide", "Exenatide prolonged-release", "Glibenclamide", "Gliclazide",
                     "Glimepiride", "Glipizide", "Gliquidone", "Glymidine", "High-dose semaglutide", "Insulin", "Linagliptin",
                     "Liraglutide", "Lixisenatide", "Low-dose semaglutide", "Metformin", "Nateglinide", "Oral semaglutide",
                     "Pioglitazone", "Repaglinide", "Rosiglitazone", "Saxagliptin", "Semaglutide, dose unclear", "Sitagliptin",
                     "Tirzepatide", "Tolazamide", "Tolbutamide", "Troglitazone", "Vildagliptin")

# GLP1 groups treated as a drug class for the _cens variables
glp1_groups <- list(
  "Liraglutide/exenatide/lixisenatide" = c("Liraglutide", "Exenatide", "Exenatide prolonged-release", "Lixisenatide", "Albiglutide"),
  "Dulaglutide" = "Dulaglutide",
  "Oral semaglutide" = "Oral semaglutide",
  "Injectable semaglutide" = c("Low-dose semaglutide", "Semaglutide, dose unclear", "High-dose semaglutide")
)

# Practices CPRD recommends excluding (possible mergers)
practice_exclusion <- c("20024", "20036", "20091", "20171", "20178", "20202", "20254", "20389", "20430", "20452", "20469", "20487",
                        "20552", "20554", "20640", "20717", "20734", "20737", "20740", "20790", "20803", "20822", "20868", "20912",
                        "20996", "21001", "21015", "21078", "21112", "21118", "21172", "21173", "21277", "21281", "21331", "21334",
                        "21390", "21430", "21444", "21451", "21529", "21553", "21558", "21585")


############################################################################################

# Name patterns for tables made in loops, used by check_names() (prefix = analysis prefix without the stage)
# over = list name in master / efi / meds etc.; idx = index columns used on that table

name_patterns <- list(
  list(prefix = "all_patid", pattern = "raw_{x}_medcodes", over = "biomarkers", idx = c("patid", "obsdate", "testvalue", "numunitid")),
  list(prefix = "all_patid", pattern = "clean_{x}_medcodes", over = "biomarkers_clean", idx = c("patid", "date", "testvalue")),
  list(prefix = "all_patid", pattern = "raw_{x}_icd10", over = "comorbid_short", idx = c("patid", "epistart")),
  list(prefix = "all_patid", pattern = "raw_{x}_opcs4", over = "comorbid_short", idx = c("patid", "evdate")),
  list(prefix = "all_patid", pattern = "raw_{x}_medcodes", over = "comorbid_short", idx = c("patid", "obsdate")),
  list(prefix = "all_patid", pattern = "clean_{x}_codes", over = "comorbid_short", idx = c("patid", "date")),
  list(prefix = "all_patid", pattern = "raw_{x}_medcodes", over = "efi_short", idx = c("patid", "obsdate")),
  list(prefix = "all_patid", pattern = "clean_{x}_medcodes", over = "efi_short", idx = c("patid", "date")),
  list(prefix = "all_patid", pattern = "raw_{x}_prodcodes", over = "meds", idx = c("patid", "date")),
  list(prefix = "all_patid", pattern = "clean_{x}_prodcodes", over = "meds", idx = c("patid", "date")),
  list(prefix = "all", pattern = "death_{x}_primary", over = "death_stubs", idx = "patid"),
  list(prefix = "all", pattern = "death_{x}_secondary", over = "death_stubs", idx = "patid"),
  list(prefix = "all", pattern = "death_{x}_any", over = "death_stubs", idx = "patid"),
  list(prefix = "at_diag", pattern = "baseline_biomarkers_interim_{x}", over = "biomarkers_clean", idx = "patid"),
  list(prefix = "at_diag", pattern = "comorbidities_interim_{x}", over = "comorbid_short", idx = "patid"),
  list(prefix = "at_diag", pattern = "efi_interim_{x}", over = "efi_short", idx = "patid"),
  list(prefix = "at_diag", pattern = "non_diabetes_meds_int_{x}", over = "meds", idx = "patid"),
  list(prefix = "3yr", pattern = "baseline_biomarkers_interim_{x}", over = "biomarkers_clean", idx = "patid"),
  list(prefix = "3yr", pattern = "comorbidities_interim_{x}", over = "comorbid_short", idx = "patid"),
  list(prefix = "prev", pattern = "baseline_biomarkers_interim_{x}", over = "biomarkers_clean", idx = "patid"),
  list(prefix = "prev", pattern = "comorbidities_interim_{x}", over = "comorbid_short", idx = "patid"),
  list(prefix = "mm", pattern = "slim_{x}", over = "biomarkers_clean", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "baseline_biomarkers_interim_{x}", over = "biomarkers_clean", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "post6m_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "post12m_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "post6m_cens_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "post12m_cens_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "response_biomarkers_interim_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "response_cens_interim_{x}", over = "response", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "comorbidities_interim_{x}", over = "comorbid_short", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "efi_interim_{x}", over = "efi_short", idx = c("patid", "dstartdate", "drug_substance")),
  list(prefix = "mm", pattern = "non_diabetes_meds_interim_{x}", over = "meds", idx = c("patid", "dstartdate", "drug_substance"))
)
