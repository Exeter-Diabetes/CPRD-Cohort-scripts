
# Cleans and combines code occurrences (medcodes, ICD10 codes, OPCS4 codes) for comorbidities, and medcodes for the eFI deficits
# One long table per item for all patients (no index dates): c_all_patid_clean_{item}_codes (patid, date, source, code) and c_all_patid_clean_{deficit}_medcodes (patid, date, code)
# Raw code tables come from 01_raw_pulls.R; sources used per item come from the codelists on the server (sources_of()), not from which raw tables exist

# Clean:
## Remove medcodes before DOB or after lcd/deregistration
## Remove HES codes before DOB or after the HES end date (patids_with_linkage)

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd


############################################################################################

# Raw table handle: the re-pulled table under the stage prefix if there is one (flagged in 01_raw_pulls.R), else the raw table (stage prefix too with fresh_raw)

raw_handle <- function(cprd, name) {
  a <- an(cprd, "all_patid")
  if (a$tableExists(paste0(a$name, "_", name))) a$cached2(name) else an(cprd, "all_patid", raw = TRUE)$cached2(name)
}


############################################################################################

# Comorbidity items used by any cohort
## frailty_simple and fh_diabetes are replaced by their derived items (frailty by severity, family history positive / negative) as in the archived scripts
## Derived items are used when the item they come from is in the cohort's list
## New primary cause hospitalisation (d_order=1) for heart failure, incident MI and incident stroke comorbidities are derived items too
## Don't want to include ICD10 codes for hypertension (no_icd10 in 00_config.R) - previous note: "Hypertension is really a chronic condition and it should really be diagnosed in primary care. I would be suspicious of the diagnosis in people with only a HES code. Might be one to look at in future and see if it triangulates with treatment (but a very low priority item I would say) - trust the GPs on hypertension."
## Can also decide whether only want primary reasons for hospitalisation (d_order=1) for ICD10 codes

comorb_items <- function(co) {
  x <- items_for(co, "comorbidities")
  d <- names(derived_codes)[vapply(derived_codes, function(z) z$from %in% x, TRUE)]
  c(d, setdiff(x, c("frailty_simple", "fh_diabetes")))
}

# One clean table per item, with the sources from the codelists
code_items <- lapply(unique(unlist(lapply(cohorts, comorb_items))), function(i) list(name = i, sources = sources_of(i, con$codes)))
code_items <- Filter(function(it) length(it$sources) > 0, code_items)   # items with no codes in this codelist version

make_clean_codes <- function(it, ctx) {
  analysis <- an(ctx$cprd, "all_patid")
  sh <- short_of(it$name)
  suffix <- c(gp = "medcodes", icd10 = "icd10", opcs4 = "opcs4")
  name <- paste0("clean_", sh, "_codes")
  raw <- setNames(lapply(it$sources, function(s) raw_handle(ctx$cprd, paste0("raw_", sh, "_", suffix[[s]]))), it$sources)
  clean_codes(raw, it$sources, ctx$cprd$tables$validDateLookup, ctx$hes_end) %>%
    analysis$cached2(name, indexes = "patid")
  invisible(name)
}

run_items(code_items, make_clean_codes, ctx = con, n_workers = n_workers, label = "clean codes")


############################################################################################

# eFI deficits (medcodes; deficit names shortened as in the raw table names)

efi_deficits <- unique(unlist(lapply(cohorts, items_for, "efi")))

make_clean_efi <- function(d, ctx) {
  analysis <- an(ctx$cprd, "all_patid")
  sh <- short_of(d)
  name <- paste0("clean_", sh, "_medcodes")
  raw_handle(ctx$cprd, paste0("raw_", sh, "_medcodes")) %>%
    clean_events(ctx$cprd$tables$validDateLookup, "obsdate", "medcodeid") %>%
    analysis$cached2(name, indexes = "patid")
  invisible(name)
}

run_items(efi_deficits, make_clean_efi, ctx = con, n_workers = n_workers, label = "clean eFI deficit")
