# hes_primary_diag_hosp

HES APC primary diagnoses across a hospitalisation. The dictionary footnote defines primary as the first diagnosis recorded during each episode of care in a spell, so a spell can have more than one row (HES APC Data Dictionary).

Read in the scripts as `cprd$tables$hesPrimaryDiagHosp`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Hospital Episode Statistics (HES) Admitted Patient Care (APC) Data Dictionary, version 2.8 (18 November 2024)
- Hospital Episode Statistics (HES) Admitted Patient Care and CPRD primary care data Documentation (November 2024), version 2.9 (21 November 2024)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)
- COUNT(*) by length and format on the server, 2026-12-04

Profile basis: full table. Rows: 23681759.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | YES | Encrypted patient identifier. | 0 | 1959397 |  | full |
| `spno` | bigint unsigned | YES | Spell number uniquely identifying a hospitalisation. | 0 | 20328310 |  | full |
| `admidate` | date | YES | Date of admission. | 748 | 10014 | 1944-10-21 to 2023-03-31 | full |
| `discharged` | date | YES | Date of discharge. | 7930 | 9503 | 1800-01-01 to 2023-03-31 | full |
| `ICD_PRIMARY` | char(5) | YES | Primary ICD-10 diagnosis code in XXX or XXX.X format. | 0 | 8309 |  | full |
| `ICDx` | char(2) | YES | 5th/6th characters of the ICD code, if available. | 16926343 | 134 |  | full |
| `primary_key` | int | NO | Row number added when the file is loaded (`INT PRIMARY KEY AUTO_INCREMENT` in the aurum package table definition); not in the CPRD file. | 0 | 23681759 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (primary_key).
- Other indexes: (ICD_PRIMARY); (ICDx); (admidate); (discharged); (patid); (spno).
- Joined on `patid`; the treatment-response scripts count admissions in the year before drug start by `admidate`.

## Conventions and quirks

- HES dates are delivered as yyyy/mm/dd (yyyy-mm-dd in hes_hospital) and converted to DATE when loaded; empty values become NULL.
- Format (full table): `ICD_PRIMARY` has 21,432,843 dotted five-character values (e.g. `E11.5`) and 2,248,916 three-character values.
- A count of rows is a count of primary diagnoses, not of hospitalisations: the table has more rows than `hes_hospital` (profile, full tables).

## Differences from the public specification and the aurum package

- Dictionary types `patid` as CHAR; the server uses BIGINT.
- Dictionary key is (`patid`, `spno`, `ICD_PRIMARY`); the server key is the added `primary_key` column.
- Dictionary types the date columns as INTEGER; the server uses DATE.
- The CPRD documents disagree on what `ICDx` holds: the Data Dictionary says the 5th/6th characters, the HES APC and CPRD primary care data Documentation says the characters after the first 4.
- Server matches the aurum package definition.
