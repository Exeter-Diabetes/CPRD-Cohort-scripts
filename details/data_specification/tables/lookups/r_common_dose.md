# r_common_dose

CPRD common dosages lookup (common_dosages.txt): dosage information for drug issues, keyed by `dosageid` (CPRD Aurum Lookups Specification).

Read in the scripts as `cprd$tables$commonDose`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 139672.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `dosageid` | char(64) | NO | Identifier for the dosage text of a drug issue. | 0 | 139672 |  | full |
| `dosage_text` | varchar(999) | YES | Anonymised dosage text. | 0 | 130980 |  | full |
| `daily_dose` | decimal(15,9) | YES | Numerical daily dose extracted from the dosage text. | 0 | 471 | 0.000000000 to 999999.999999999 | full |
| `dose_number` | decimal(14,7) | YES | Amount in each dose. | 33 | 675 | 0.0000000 to 7654321.0000000 | full |
| `dose_unit` | varchar(20) | YES | Unit of each dose. | 89118 | 25 |  | full |
| `dose_frequency` | decimal(9,6) | YES | How often a dose is taken in a day. | 0 | 151 | 0.000000 to 500.500000 | full |
| `dose_interval` | decimal(11,8) | YES | Time span in days the dose is over (e.g. 1 every 2 weeks = 14, 4 a day = 0.250). | 0 | 71 | 0.00000000 to 365.00000000 | full |
| `choice_of_dose` | tinyint | YES | Whether the user can choose how much to take. | 0 | 3 | 0 to 2 | full |
| `dose_max_average` | tinyint | YES | 2 if the dose was averaged, 1 if the maximum was taken, otherwise 0. | 0 | 3 | 0 to 2 | full |
| `change_dose` | tinyint | YES | If there was an option between 2 parts of the dose, the part used. | 0 | 3 | 0 to 2 | full |
| `dose_duration` | decimal(4,1) | YES | Number of days the prescription is for, if specified. | 2 | 61 | 0.0 to 360.0 | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (dosageid).
- No other indexes.
- `drug_issue.dosageid` = `dosageid`; the adherence script uses `daily_dose` when `duration` is not above 0.

## Conventions and quirks

- Loading sets `dose_number` above 9999999 and empty `dose_unit` to NULL (aurum package).
- `daily_dose` reaches 999999.999999999 and can be 0; the adherence script uses it only when above 0.

## Differences from the public specification and the aurum package

- Lookups specification gives NUMERIC 15.3 for the numeric columns and up to 7 characters for `dose_unit`; the server uses other DECIMAL precisions and VARCHAR(20).
- Server matches the aurum package definition.
