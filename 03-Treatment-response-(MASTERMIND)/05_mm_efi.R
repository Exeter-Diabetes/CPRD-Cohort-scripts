# Calculates electronic frailty index (https://pubmed.ncbi.nlm.nih.gov/26944937/) at drug start dates
# Polypharmacy assumed to be 1
# Uses the clean deficit code tables (features/03_code_events.R); deficits are found at the distinct drug start dates (mm_index_dates) and joined back to the drug periods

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

# Find if there has been any instance of predrug occurrence of deficit
## Deficit names shortened as in the table names (e.g. efi_mobility_transfer)

efi_deficits <- items_for("mm", "efi")
efi_deficits_short <- vapply(efi_deficits, short_of, "")

make_deficit <- function(deficit, ctx) {
  analysis <- an(ctx$cprd, "mm")
  name <- paste0("efi_interim_", deficit)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", deficit, "_medcodes")), analysis$cached2("index_dates"), c("patid", "index_date"),
             out = code_names(code_out$mm_efi, deficit)) %>%
    analysis$cached2(name, indexes=c("patid", "index_date"))
  invisible(name)
}

run_items(unname(efi_deficits_short), make_deficit, ctx = con, n_workers = n_workers, label = "eFI deficit")


# Boolean indicator (1 if there was ever an occurrence of this deficit on or before drug start date) for each deficit
## Tables are joined in groups to stay under the MySQL limit on joined tables

efi <- index_dates

for (g in seq_len(ceiling(length(efi_deficits_short) / 20))) {
  grp <- unname(efi_deficits_short)[((g - 1) * 20 + 1):min(g * 20, length(efi_deficits_short))]
  grp_table <- analysis$cached2(paste0("efi_interim_", grp[1]))
  for (deficit in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("efi_interim_", deficit)), by=c("patid", "index_date"))
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("efi_group_", g), indexes=c("patid", "index_date"))
  efi <- efi %>% left_join(grp_table, by=c("patid", "index_date"))
}

efi <- drug_start_stop %>%
  select(patid, dstartdate, drug_class, drug_substance, drug_instance) %>%
  left_join(efi, by=c("patid", "dstartdate"="index_date"))


# Drop all 'predrug_earliest_*' columns from the final 'efi' table for now
efi <- efi %>%
  select(-matches("^predrug_earliest_"))

# Set diabetes and polypharmacy to 1
efi <- efi_set_ones(efi, "predrug_") %>%
  analysis$cached2("efi_deficits", indexes=c("patid", "dstartdate", "drug_substance"))

#efi %>% count()
#6,244,052 (stored table from 2025-01-17 has 6,006,659: B6 stale)


# Sum deficits and calculate score

efi <- efi_score(efi, efi_deficits_short, "predrug_") %>%
  analysis$cached2("efi", indexes=c("patid", "dstartdate", "drug_substance"))

#efi %>% count()
#6,244,052
