
# Calculates electronic frailty index (https://pubmed.ncbi.nlm.nih.gov/26944937/) at index date (diagnosis date)
# Polypharmacy assumed to be 1
# Uses the clean deficit code tables (features/03_code_events.R)

############################################################################################

# Setup
source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd

analysis <- an(cprd, "at_diag")

index_dates <- analysis$cached2("index_dates")


############################################################################################

# Find if there has been any instance of pre-index date occurrence of deficit
## Deficit names shortened as in the table names (e.g. efi_mobility_transfer)

efi_deficits <- items_for("at_diag", "efi")
efi_deficits_short <- vapply(efi_deficits, short_of, "")

make_deficit <- function(deficit, ctx) {
  analysis <- an(ctx$cprd, "at_diag")
  name <- paste0("efi_interim_", deficit)
  code_dates(an(ctx$cprd, "all_patid")$cached2(paste0("clean_", deficit, "_medcodes")), analysis$cached2("index_dates"), "patid",
             out = code_names(code_out$ad_efi, deficit)) %>%
    analysis$cached2(name, unique_indexes="patid")
  invisible(name)
}

run_items(unname(efi_deficits_short), make_deficit, ctx = con, n_workers = n_workers, label = "eFI deficit")


# Boolean indicator (1 if there was ever an occurrence of this deficit on or before index date) for each deficit
## Tables are joined in groups to stay under the MySQL limit on joined tables

efi <- index_dates

for (g in seq_len(ceiling(length(efi_deficits_short) / 20))) {
  grp <- unname(efi_deficits_short)[((g - 1) * 20 + 1):min(g * 20, length(efi_deficits_short))]
  grp_table <- analysis$cached2(paste0("efi_interim_", grp[1]))
  for (deficit in grp[-1]) {
    grp_table <- grp_table %>% left_join(analysis$cached2(paste0("efi_interim_", deficit)), by="patid")
  }
  grp_table <- grp_table %>% analysis$cached2(paste0("efi_group_", g), unique_indexes="patid")
  efi <- efi %>% left_join(grp_table, by="patid")
}


# Drop all 'pre_index_date_earliest_*' columns from the final 'efi' table for now
efi <- efi %>%
  select(-matches("^pre_index_date_earliest_"))

# Set diabetes and polypharmacy to 1
efi <- efi_set_ones(efi, "pre_index_date_") %>%
  analysis$cached2("efi_deficits", unique_indexes = "patid")


# Sum deficits and calculate score

efi <- efi_score(efi, efi_deficits_short, "pre_index_date_") %>%
  analysis$cached2("efi", unique_indexes = "patid")
