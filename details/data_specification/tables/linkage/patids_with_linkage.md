# patids_with_linkage

Patients in this extract eligible for linkage, loaded from the CPRD linkage eligibility file. `hes_end_date` is added when the table is loaded.

Read in the scripts as `cprd$tables$patidsWithLinkage`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Linkage Source Data Documentation, version 1.3 (14 November 2024)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`) and load script (`data-raw/manually_populate_patids_with_linkage.sql`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 2148370.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 2148370 |  | full |
| `hes_end_date` | date | YES | End of HES APC coverage. Added to every row as the constant 2023-03-31 when the table is loaded, equal to the HES APC coverage end in the CPRD file `linkage_coverage_November_2024.txt`. | 0 | 1 | 2023-03-31 to 2023-03-31 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid).
- No other indexes.
- Left-joined on `patid`; a match sets `with_hes = 1` in the cohort table, and `hes_end_date` is carried across.

## Conventions and quirks

- Eligibility for linkage does not mean a patient has HES records: eligible patients without records have not been to hospital (Linkage Source Data Documentation). Every patid in `hes_patient`, `hes_diagnosis_epi` and `ons_death` is in this table; 188,960 patids here have no `hes_patient` row (`COUNT(*)` on the server, 2026-12-04).
- The scripts also hold the HES end date as a constant (`hes_end` in the shared config).

## Differences from the public specification and the aurum package

- `hes_end_date` is not in the aurum package definition (which loads `patid` only) nor in the eligibility file layout.
- The aurum package table definition (`data-raw/data-tables.yaml`) reads eligibility columns named `hes_e`, `death_e`, `lsoa_e`; the documentation names them `hes_apc_e`, `ons_death_e`, `lsoa_e`. The manual load script (`data-raw/manually_populate_patids_with_linkage.sql`) reads the documented names, keeps only `patid` and adds `hes_end_date`. The script in the package targets the non-diabetes database (`cprd_jun24nondm_data`); how the table in this extract was loaded is not described here.
