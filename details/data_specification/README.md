# Data specification: raw tables read by the cohort scripts

This folder describes the raw CPRD Aurum and linked data tables that the cohort scripts read from the MySQL database: their columns and types, keys and indexes, how the scripts join them, and their known quirks. It holds no patient data.

## Contents

| File | Tables |
|---|---|
| `tables/gp/` | CPRD Aurum primary care: `patient`, `practice`, `staff`, `observation`, `drug_issue`, `referral` |
| `tables/linkage/` | Linked data: HES APC (`hes_patient`, `hes_hospital`, `hes_episodes`, `hes_diagnosis_epi`, `hes_primary_diag_hosp`, `hes_procedures_epi`), ONS death (`ons_death`), patient IMD (`patient_imd`), linkage eligibility (`patids_with_linkage`) |
| `tables/lookups/` | `r_valid_date_lookup`, `r_oha_lookup`, `r_common_dose`, `r_job_cat`, `r_ref_urgency` |
| `code_sets.md` | The codelist table |
| `raw_table_profile.R` | The script that produced the structure and numbers |

Each table file gives: what the table is, a column table (MySQL type, nullable, meaning, NULL count, distinct count, min to max, basis), keys and joins used by the scripts, conventions and quirks, and differences from the public specification and the aurum package definition. Coding rules for handling these quirks are in [`.github/copilot-instructions.md`](../../.github/copilot-instructions.md).

Other tables loaded by the aurum package but not read by the scripts are only defined in the [aurum package](https://github.com/Exeter-Diabetes/CPRD-analysis-package) (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`).

## Sources

Column meanings come from the published CPRD documentation for this extract and its linked data, and from the team's public repositories:

- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- Hospital Episode Statistics (HES) Admitted Patient Care (APC) Data Dictionary, version 2.8 (18 November 2024)
- Hospital Episode Statistics (HES) Admitted Patient Care and CPRD primary care data Documentation (November 2024), version 2.9 (21 November 2024)
- ONS death registration data and CPRD primary care data Documentation (November 2024), version 2.7 (11 November 2024)
- Small area level data based on patient postcode Documentation and Data Dictionary (November 2024 Linked Data Refresh), version 3.4 (25 July 2024)
- Linkage Source Data Documentation, version 1.3 (14 November 2024)
- [CPRD-Codelists readme](https://github.com/Exeter-Diabetes/CPRD-Codelists)
- [aurum package](https://github.com/Exeter-Diabetes/CPRD-analysis-package): table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`) and the build scripts in `data-raw/`

Team-made lookups (`r_valid_date_lookup`, `r_oha_lookup`) are not CPRD files; they are described from the aurum package definitions and build scripts and the CPRD-Codelists repository (`r_oha_lookup` is loaded from its OHA prodcode codelist). Where no public source describes a column, the table says "Not described in public documentation (flagged)"; no column has this flag at present.

## How the numbers were made

- Script: `raw_table_profile.R`, run on the server on 3 December 2026 against the June 2024 CPRD Aurum diabetes extract (linked data: November 2024 linkage set). It only reads the data tables, apart from one temporary in-memory table holding the 2000 sampled patids, created in the analysis database and removed by MySQL when the session ends.
- Part `schema`: columns, types, keys, indexes, engine and collation from `information_schema`.
- Part `profile`: per column, the number of NULLs, the number of distinct values, and the minimum and maximum for date and number columns (never for identifier columns: names ending in id, plus spno, epikey and primary_key). Nothing else is reported: no distributions. The only record-level values shown are the minimum and maximum of date and number columns.
- Small and medium tables are profiled in full. Six large tables (`observation`, `drug_issue`, `referral`, `hes_diagnosis_epi`, `hes_procedures_epi`, `hes_episodes`) are profiled on a random sample of 2000 patients drawn from the patient table. Their numbers describe that sample only and are labelled "sample".
- The script output holds exact counts. When the numbers are copied into these files, in patient-level tables NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`; for a column with fewer than 10 non-NULL values, Distinct is shown as `<10` and Min to max is left blank.

## How to rerun

With a working aurum connection (`~/.aurum.yaml`):

```
Rscript raw_table_profile.R schema   [cprdEnv] [output folder]
Rscript raw_table_profile.R profile  [cprdEnv] [output folder]
```

Defaults: `cprdEnv = diabetes-jun2024`, output folder = working directory. Run `schema` first. Outputs are three schema CSVs and `profile.csv`; the profile skips tables already in `profile.csv`, so delete it to start again. The sample is random, so sampled numbers change between runs. Review the outputs before copying any number into these files.

## What this is not

- Not a data dictionary of the cohort variables: those are in each cohort README.
- Not a copy of the CPRD documentation: see the documents above for full definitions and value lists.
- Not a description of data quality in general: the numbers describe this extract only, at the date above.
