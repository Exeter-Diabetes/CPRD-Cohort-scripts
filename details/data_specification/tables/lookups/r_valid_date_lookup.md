# r_valid_date_lookup

Per-patient valid date range for GP records. Team-made lookup loaded with the aurum package, not a CPRD file. The public codelists readme defines a valid date as no earlier than the patient's minimum date of birth and no later than deregistration or the practice's last collection date; the aurum package builds it from the `patient` and `practice` tables (see Sources).

Read in the scripts as `cprd$tables$validDateLookup`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Exeter Diabetes CPRD-Codelists repository readme, section "General notes on implementation" (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`) and build script (`data-raw/manually_populate_r_valid_date_lookup.sql`, block "2024 diabetes download", https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 2727999.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 2727999 |  | full |
| `min_dob` | date | YES | Earliest possible date of birth. Aurum has no full date of birth, so this is the 1st of the month of birth when `mob` is recorded, otherwise 1 January of the year of birth (`yob`). | 0 | 354 | 1896-01-01 to 2024-02-01 | full |
| `gp_end_date` | date | YES | Latest valid date for GP records: the earlier of the patient's `regenddate` and the practice's last collection date (`lcd`). Each is replaced by 31/05/2024 when it is NULL. `cprd_ddate` and ONS death dates are not used. | 0 | 7368 | 2004-01-05 to 2024-03-19 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- No primary key.
- Other indexes: (gp_end_date); unique (patid).
- Joined on `patid` before every date filter: GP dates between `min_dob` and `gp_end_date`; HES dates between `min_dob` and the HES end date.

## Conventions and quirks

- One row per patient in the patient table (profile: same row count as `patient`).
- Built as `patient` left joined to `practice` on `pracid`.
- Lookups built for earlier extracts by the same script (`data-raw/manually_populate_r_valid_date_lookup.sql`, 2020 and 2021 blocks) also capped `gp_end_date` at `cprd_ddate`; the June 2024 block does not.
- `min_dob` is the earliest possible date for date checks, not the date of birth used for the cohort (see the codelists readme and `patient`).

## Differences from the public specification and the aurum package

- The aurum package defines `patid` as primary key; the server has a unique index on `patid` instead, plus an index on `gp_end_date`.
