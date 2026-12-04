# ons_death

ONS death registration data linked to CPRD: date and causes of death for linked patients. In this extract the table has one row per patient (profile: rows = distinct `patid`). The aurum package build script keeps one row per patient: a patient with several death dates keeps the date closest to `cprd_ddate`, else the earliest. The other columns hold the distinct values across all of that patient's records, as described below.

Read in the scripts as `cprd$tables$onsDeath`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- ONS death registration data and CPRD primary care data Documentation (November 2024), version 2.7 (11 November 2024)
- Linkage Source Data Documentation, version 1.3 (14 November 2024)
- Exeter Diabetes CPRD-Codelists repository readme, section "ONS death data from CPRD (2024 update)" (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`) and build script (`data-raw/death_data_processing.R` and `.sql`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 628745.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 628745 |  | full |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 1491 |  | full |
| `reg_date_of_death` | date | YES | Date of death. | 0 | 7427 | 1996-11-15 to 2024-04-03 | full |
| `pod_cod_1` | varchar(4) | YES | Place of death category (documented as a single field `pod_cod`), recoded to H, E or C (all communal establishment codes become C). The numbered columns hold the patient's distinct values across their records. | <10 | 3 |  | full |
| `pod_cod_2` | varchar(4) | YES | Second distinct `pod_cod` value, if the patient's records differ. | 628678 | 2 |  | full |
| `pod_establishment_type_1` | bigint | YES | Establishment type where death occurred (documented as a single field `pod_establishment_type`). First distinct value across the patient's records. | 140703 | 45 | 0 to 99 | full |
| `pod_establishment_type_2` | bigint | YES | Second distinct value, if the patient's records differ. | 628661 | 9 | 5 to 99 | full |
| `nhs_indicator_1` | bigint | YES | NHS establishment indicator for place of death: 0 elsewhere/at home, 1 NHS establishment, 2 non-NHS establishment (documented as a single field `pod_nhs_establishment`, formerly `nhs_indicator`). First distinct value across the patient's records. | 140703 | 3 | 0 to 2 | full |
| `nhs_indicator_2` | bigint | YES | Second distinct value, if the patient's records differ. | all but <10 | <10 |  | full |
| `cause_icd9_1` | varchar(5) | YES | Cause of death mention, ICD-9 (documented as `icd9_orig_mention_1-15`). Distinct ICD-9 codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `cause_icd9_2` | varchar(5) | YES | Cause of death mention, ICD-9 (documented as `icd9_orig_mention_1-15`). Distinct ICD-9 codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `cause_icd9_3` | varchar(5) | YES | Cause of death mention, ICD-9 (documented as `icd9_orig_mention_1-15`). Distinct ICD-9 codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `cause_icd9_4` | varchar(5) | YES | Cause of death mention, ICD-9 (documented as `icd9_orig_mention_1-15`). Distinct ICD-9 codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `cause_icd9_5` | varchar(5) | YES | Cause of death mention, ICD-9 (documented as `icd9_orig_mention_1-15`). Distinct ICD-9 codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `cause_1` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 322 | 1899 |  | full |
| `cause_2` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 97962 | 2446 |  | full |
| `cause_3` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 231845 | 2275 |  | full |
| `cause_4` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 373251 | 2001 |  | full |
| `cause_5` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 487572 | 1688 |  | full |
| `cause_6` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 559765 | 1411 |  | full |
| `cause_7` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 597343 | 1077 |  | full |
| `cause_8` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 615173 | 810 |  | full |
| `cause_9` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 622803 | 579 |  | full |
| `cause_10` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 626139 | 386 |  | full |
| `cause_11` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 627571 | 247 |  | full |
| `cause_12` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 628196 | 166 |  | full |
| `cause_13` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 628458 | 102 |  | full |
| `cause_14` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 628602 | 60 |  | full |
| `cause_15` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | 628683 | 34 |  | full |
| `cause_16` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | all but <10 | <10 |  | full |
| `cause_17` | varchar(5) | YES | Cause of death mention, ICD-10 (documented as `s_cod_code_1-15`, non-neonatal deaths only). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes (XXX.X). | all but <10 | <10 |  | full |
| `underlying_cause_icd9_1` | varchar(5) | YES | Underlying cause of death, ICD-9 (documented as `s_underlying_cod_icd9`). Distinct codes across the patient's records, in alphabetical order. | all but <10 | <10 |  | full |
| `underlying_cause_1` | varchar(5) | YES | Underlying cause of death, ICD-10 (documented as one field `s_underlying_cod_icd10`). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes. A patient with more than one death record can have up to 3; the numbering does not show which record each came from. | 322 | 2548 |  | full |
| `underlying_cause_2` | varchar(5) | YES | Underlying cause of death, ICD-10 (documented as one field `s_underlying_cod_icd10`). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes. A patient with more than one death record can have up to 3; the numbering does not show which record each came from. | 627110 | 171 |  | full |
| `underlying_cause_3` | varchar(5) | YES | Underlying cause of death, ICD-10 (documented as one field `s_underlying_cod_icd10`). Distinct codes across the patient's records, in alphabetical order, with a dot added to 4-character codes. A patient with more than one death record can have up to 3; the numbering does not show which record each came from. | all but <10 | <10 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- No primary key.
- Other indexes: (cause_1); (cause_10); (cause_11); (cause_12); (cause_13); (cause_14); (cause_15); (cause_16); (cause_17); (cause_2); (cause_3); (cause_4); (cause_5); (cause_6); (cause_7); (cause_8); (cause_9); (cause_icd9_1); (cause_icd9_2); (cause_icd9_3); (cause_icd9_4); (cause_icd9_5); (nhs_indicator_1); (nhs_indicator_2); (pod_cod_1); (pod_cod_2); (pod_establishment_type_1); (pod_establishment_type_2); (pracid); (reg_date_of_death); (underlying_cause_1); (underlying_cause_2); (underlying_cause_3); (underlying_cause_icd9_1).
- Joined on `patid` (left join for death date in the cohort table).
- Causes are reshaped long: columns starting with `underlying_cause` (which includes `underlying_cause_icd9_1`) as primary causes, columns starting with `cause` (which includes `cause_icd9_1` to `cause_icd9_5`) as secondary causes.

## Conventions and quirks

- The table has no primary key and no index on `patid`; joins on `patid` scan the table.
- ICD-10 replaced ICD-9 for deaths from January 2001 (ONS documentation). Selecting columns by prefix also picks up the ICD-9 columns: `starts_with("cause")` includes `cause_icd9_*`, and `starts_with("underlying_cause")` includes `underlying_cause_icd9_1`.
- Numbered columns (`cause_1` to `cause_17`, `underlying_cause_1` to `underlying_cause_3`, `pod_cod_*`, `pod_establishment_type_*`, `nhs_indicator_*`) are the patient's distinct values, numbered in alphabetical order for the cause columns. So `underlying_cause_1` is not necessarily the underlying cause, and `cause_1` is not the first mention on the death record.
- The team's studies do not use deaths before 2001, because most of those records carry ICD-9 codes (CPRD-Codelists readme).
- ICD-10 codes carry a dot when they have 4 characters (XXX.X), so codelists must use the same format for prefix matches.
- The documents disagree on when ONS death coverage starts: 7 January 1993 in the ONS documentation, 2 January 1998 in the CPRD coverage file (`linkage_coverage_November_2024.txt`). Neither matches the data: `reg_date_of_death` in this extract runs from 1996-11-15 to 2024-04-03. We take the dates in the data as the coverage of this extract.
- ONS death coverage for this linkage set ends 03/04/2024 (CPRD file `linkage_coverage_November_2024.txt`); the ONS documentation notes that the last year has lower capture.

## Differences from the public specification and the aurum package

- Server column names and counts match neither the ONS documentation (single `pod_cod`, `pod_establishment_type`, `pod_nhs_establishment`; `icd9_orig_mention_1-15`; `s_cod_code_1-15`; `s_underlying_cod_icd10`, `s_underlying_cod_icd9`; also `reg_date`) nor the aurum package definition (`dor`, `dod`, `cause`, `cause1-15`, `nhs_indicator`, `pod_category`, primary key on `patid`, and others).
- Server has 17 `cause_*` columns and 3 `underlying_cause_*` columns; the documentation has 15 cause mentions and 1 underlying cause.
- `reg_date` (date of registration of death) is in the documentation but not on the server.
- The neonatal flag (`neo_nate_flag`) in the CPRD ONS file is not in the table.
