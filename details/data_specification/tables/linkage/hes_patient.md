# hes_patient

HES APC patient file: one row per patient with linked HES data (HES APC Data Dictionary, Patient).

Read in the scripts as `cprd$tables$hesPatient`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Hospital Episode Statistics (HES) Admitted Patient Care (APC) Data Dictionary, version 2.8 (18 November 2024)
- Hospital Episode Statistics (HES) Admitted Patient Care and CPRD primary care data Documentation (November 2024), version 2.9 (21 November 2024)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 1959410.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier in CPRD Aurum. | 0 | 1959410 |  | full |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 1491 |  | full |
| `cprd_mpsid` | bigint unsigned | YES | Encrypted key given to a patient when linked to CPRD (CPRD MPS id). Printed as `cprd-mpsid` in the dictionary. | 0 | 1792161 |  | full |
| `gen_ethnicity` | tinyint | YES | Ethnicity derived from HES data: the most frequent value across HES APC, outpatient and A&E records, ignoring Unknown where possible. Stored as a number, see below. | 79546 | 11 | 1 to 11 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid).
- Other indexes: (cprd_mpsid); (gen_ethnicity); (pracid).
- Joined on `patid`; used for HES ethnicity when GP ethnicity is missing.

## Conventions and quirks

- Several `patid` can share one `cprd_mpsid` (1,959,410 rows, 1,792,161 distinct `cprd_mpsid`), e.g. a patient registered at more than one practice; the scripts do not de-duplicate on it.
- `gen_ethnicity` is delivered as text categories and recoded to numbers when loaded: White 1, Bl_Carib 2, Bl_Afric 3, Bl_Other 4, Indian 5, Pakistani 6, Bangladesi 7, Oth_Asian 8, Chinese 9, Mixed 10, Other 11, Unknown NULL (aurum package).

## Differences from the public specification and the aurum package

- Dictionary types `patid` as CHAR and `gen_ethnicity` as CHAR; the server uses BIGINT and TINYINT (recoded).
- Server matches the aurum package definition.
