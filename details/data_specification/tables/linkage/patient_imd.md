# patient_imd

Patient-level Index of Multiple Deprivation from the patient's postcode (Small area level data documentation, composite IMD file).

Read in the scripts as `cprd$tables$patientImd`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Small area level data based on patient postcode Documentation and Data Dictionary (November 2024 Linked Data Refresh), version 3.4 (25 July 2024)
- Exeter Diabetes CPRD-Codelists repository readme, section "Townsend Deprivation Scores" (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 2148370.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 2148370 |  | full |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 1491 |  | full |
| `imd_decile` | tinyint | YES | English IMD 2019 decile, 1 = least deprived (documented as `e2019_imd_10`). | 1926 | 10 | 1 to 10 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid).
- No other indexes.
- Joined on `patid`; `imd_decile` goes into the cohort table and is mapped to a Townsend score: IMD 2019 deciles are converted to 2011 Townsend scores through the 2011 LSOA, using the median score of LSOAs with the same IMD decile (CPRD-Codelists readme).

## Conventions and quirks

- IMD is set to missing where a valid-format postcode cannot be linked to an English LSOA (2011).
- The postcode is the patient's last recorded address; there is no coverage period.

## Differences from the public specification and the aurum package

- Column name `imd_decile` differs from the documented `e2019_imd_10`.
- Documentation types `patid` as TEXT; the server uses BIGINT.
- The aurum package defines indexes on `pracid` and `imd_decile`; the server has neither (primary key only).
