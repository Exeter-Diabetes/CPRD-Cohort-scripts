# hes_hospital

HES APC hospitalisations file: one row per hospitalisation (spell), with admission and discharge dates and duration (HES APC Data Dictionary, Hospitalisations).

Read in the scripts as `cprd$tables$hesHospital`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Hospital Episode Statistics (HES) Admitted Patient Care (APC) Data Dictionary, version 2.8 (18 November 2024)
- Hospital Episode Statistics (HES) Admitted Patient Care and CPRD primary care data Documentation (November 2024), version 2.9 (21 November 2024)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 22789540.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 1959410 |  | full |
| `spno` | bigint unsigned | NO | Spell number uniquely identifying a hospitalisation. | 0 | 20328567 |  | full |
| `admidate` | date | YES | Date of admission. | 975 | 10014 | 1944-10-21 to 2023-03-31 | full |
| `discharged` | date | YES | Date of discharge. | 7489 | 9503 | 1800-01-01 to 2023-03-31 | full |
| `admimeth` | char(2) | YES | Method of admission. | 0 | 22 |  | full |
| `admisorc` | tinyint | YES | Source of admission. | 0 | 25 | 19 to 99 | full |
| `disdest` | tinyint | YES | Destination on discharge. | 0 | 28 | 19 to 99 | full |
| `dismeth` | tinyint | YES | Method of discharge. | 0 | 6 | 1 to 9 | full |
| `duration` | mediumint | YES | Duration of hospitalisation spell in days. | 11133 | 6378 | -81173 to 25045 | full |
| `elecdate` | date | YES | Date of decision to admit the patient. | 9913174 | 10615 | 1900-01-01 to 2099-12-18 | full |
| `elecdur` | smallint | YES | Waiting time: days between `elecdate` and `admidate`. | 12511490 | 4910 | 1 to 8861 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid, spno).
- Other indexes: (admidate); (admimeth); (admisorc); (discharged); (disdest); (dismeth); (duration); (elecdate); (elecdur); (patid); (spno).
- Joined to `hes_episodes` on (`patid`, `spno`), then to `hes_diagnosis_epi` on (`patid`, `epikey`), for emergency admissions and their first diagnosis.

## Conventions and quirks

- HES dates are delivered as yyyy/mm/dd (yyyy-mm-dd in hes_hospital) and converted to DATE when loaded; empty values become NULL.
- Code lists for `admimeth`, `admisorc`, `disdest` and `dismeth` are in the CPRD HES lookup files, not in the documents listed above. The aurum package defines the HES lookup tables `rl_admimeth`, `rl_admisorc`, `rl_disdest`, `rl_dismeth`, `rl_classpat`, `rl_epitype`, `rl_firstreg`, `rl_intmanig`, `rl_mainspef` and `rl_tretspef` (`data-raw/lookup-tables.yaml`). The scripts treat `admimeth` 11, 12, 13 as elective and exclude them.
- `discharged` can be `1800-01-01`, `duration` can be negative, and `elecdate` ranges from `1900-01-01` to `2099-12-18`; the documentation lists other placeholder dates (15/10/1582, 01/01/1600) but not these.
- HES APC coverage for this linkage set is April 1997 to March 2023.

## Differences from the public specification and the aurum package

- Dictionary types `patid` as CHAR; the server uses BIGINT.
- Server matches the aurum package definition.
