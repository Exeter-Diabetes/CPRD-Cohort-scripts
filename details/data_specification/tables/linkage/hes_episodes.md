# hes_episodes

HES APC episodes file: one row per episode, the period a patient is under one consultant within a hospitalisation (HES APC Data Dictionary, Episodes).

Read in the scripts as `cprd$tables$hesEpisodes`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- Hospital Episode Statistics (HES) Admitted Patient Care (APC) Data Dictionary, version 2.8 (18 November 2024)
- Hospital Episode Statistics (HES) Admitted Patient Care and CPRD primary care data Documentation (November 2024), version 2.9 (21 November 2024)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: a random sample of 2000 patients (patids drawn from the patient table), not the full table. Rows for these patients: 19939. All NULL counts, distinct counts and ranges below are for this sample only.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted patient identifier. | 0 | 1433 |  | sample |
| `spno` | bigint unsigned | YES | Spell number uniquely identifying a hospitalisation. | 0 | 16561 |  | sample |
| `epikey` | bigint unsigned | NO | Episode key uniquely identifying an episode of care (re-encoded by CPRD in each linkage release). | 0 | 19939 |  | sample |
| `admidate` | date | YES | Date of admission. | <10 | 7168 | 1997-03-22 to 2023-03-31 | sample |
| `epistart` | date | YES | Date of start of episode. | 0 | 7409 | 1997-03-29 to 2023-03-31 | sample |
| `epiend` | date | YES | Date of end of episode. | 0 | 7411 | 1997-04-01 to 2023-03-31 | sample |
| `discharged` | date | YES | Date of discharge. | <10 | 7104 | 1800-01-01 to 2023-03-31 | sample |
| `eorder` | smallint | YES | Order of episode within spell. | 0 | 17 | 1 to 17 | sample |
| `epidur` | mediumint | YES | Duration of episode in days. | 0 | 112 | 0 to 1505 | sample |
| `epitype` | tinyint | YES | Type of episode (general, delivery, birth, psychiatric etc.). | 0 | 3 | 1 to 3 | sample |
| `admimeth` | char(2) | YES | Method of admission. | 0 | 18 |  | sample |
| `admisorc` | tinyint | YES | Source of admission. | 0 | 16 | 19 to 99 | sample |
| `disdest` | tinyint | YES | Destination on discharge. | 0 | 20 | 19 to 99 | sample |
| `dismeth` | tinyint | YES | Method of discharge. | 0 | 7 | 1 to 9 | sample |
| `mainspef` | char(3) | YES | Speciality under which the consultant is contracted. | 0 | 63 |  | sample |
| `tretspef` | char(3) | YES | Speciality under which the consultant is working in the period of care. | 0 | 91 |  | sample |
| `pconsult` | char(16) | YES | Consultant code (pseudonymised). | 125 | 8461 |  | sample |
| `intmanig` | tinyint | YES | Intended management. | 0 | 7 | 1 to 9 | sample |
| `classpat` | tinyint | YES | Patient classification (actual management): 1 ordinary admission, 2 day case, 3 regular day attendee, 4 regular night attendee, 5 mothers and babies using only delivery facilities, 8 not applicable. | 0 | 5 | 1 to 5 | sample |
| `firstreg` | tinyint | YES | First regular day or night admission. | 13361 | 5 | 0 to 9 | sample |
| `ethnos` | tinyint | YES | Patient ethnicity recorded with the episode. Stored as a number, as `hes_patient.gen_ethnicity`. | 2613 | 11 | 1 to 11 | sample |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid, epikey).
- Other indexes: (admidate); (admimeth); (admisorc); (classpat); (discharged); (disdest); (dismeth); (eorder); (epidur); (epiend); (epikey); (epistart); (epitype); (ethnos); (firstreg); (intmanig); (mainspef); (patid); (pconsult); (spno); (tretspef).
- Joined to `hes_hospital` on (`patid`, `spno`) and to `hes_diagnosis_epi` on (`patid`, `epikey`); the scripts keep `eorder == 1`.

## Conventions and quirks

- HES dates are delivered as yyyy/mm/dd (yyyy-mm-dd in hes_hospital) and converted to DATE when loaded; empty values become NULL.
- Loading sets `tretspef` '000' and `pconsult` '&' or '99' to NULL, and recodes `ethnos` as `hes_patient.gen_ethnicity` (aurum package).
- The discharge date is set to missing for spells with both finished and unfinished episodes in the same year (HES APC Data Dictionary).

## Differences from the public specification and the aurum package

- Dictionary types `patid` as CHAR; the server uses BIGINT.
- Dictionary types the date columns as INTEGER and `ethnos` as CHAR; the server uses DATE and TINYINT.
- Server matches the aurum package definition.
