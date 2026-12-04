# patient

CPRD Aurum Patient file: basic demographics and registration details, one row per patient (CPRD Aurum Data Specification, Patient).

Read in the scripts as `cprd$tables$patient`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 2727999.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | NO | Encrypted unique patient identifier in CPRD Aurum. The last 5 digits are the practice identifier. | 0 | 2727999 |  | full |
| `pracid` | mediumint | YES | Encrypted practice identifier. Links to `practice`. | 0 | 1784 |  | full |
| `usualgpstaffid` | bigint | YES | The GP the patient is nominally registered with. Links to `staff`. | 0 | 12835 |  | full |
| `gender` | smallint | YES | Patient's gender. 1 = male, 2 = female, 3 = indeterminate, 4 = unknown (Gender lookup). | 0 | 3 | 1 to 3 | full |
| `yob` | smallint | YES | Year of birth. | 0 | 128 | 1896 to 2024 | full |
| `mob` | tinyint | YES | Month of birth (for those aged under 16). | 2711381 | 12 | 1 to 12 | full |
| `emis_ddate` | date | YES | Date of death as recorded in the EMIS software. The specification advises caution and suggests `cprd_ddate`. | 2172357 | 7455 | 1860-01-01 to 2024-03-15 | full |
| `regstartdate` | date | YES | Most recent date the patient registered at the practice. | 0 | 33639 | 1903-06-04 to 2024-03-15 | full |
| `patienttypeid` | mediumint | YES | Category the patient is assigned to (e.g. regular, temporary). Lookup PatientType.txt. | 0 | 1 |  | full |
| `regenddate` | date | YES | Date the registration ended (transfer out or death). | 1411528 | 7369 | 2004-01-05 to 9999-12-31 | full |
| `acceptable` | tinyint(1) | YES | Flag for meeting CPRD quality standards: 1 = acceptable, 0 = unacceptable. | 0 | 1 | 1 to 1 | full |
| `cprd_ddate` | date | YES | Estimated date of death, derived by a CPRD algorithm. | 2168953 | 7461 | 1860-01-01 to 2024-03-15 | full |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (patid).
- Other indexes: (acceptable); (cprd_ddate); (yob, mob); (emis_ddate); (gender); (patienttypeid); (pracid); (regenddate); (regstartdate); (usualgpstaffid).
- Scripts join on `patid` (to validDateLookup, cohort tables) and use `pracid` to join `practice`, `usualgpstaffid` to join `staff.staffid`.
- Used for: practice exclusions (`pracid` in the 44 practices CPRD advised excluding as possible mergers (list in the cohort scripts)), gender exclusion, date of birth (`yob`, `mob`, `regstartdate`), `regenddate`, usual GP job category.

## Conventions and quirks

- Dates are delivered as DD/MM/YYYY text and converted to DATE when loaded; empty values become NULL.
- The Gender lookup file supplied with this release has 1 M, 2 F, 3 I, 4 U. The extract included patients of any recorded gender, including Indeterminate.
- `gender` is stored as the numeric lookup id; the scripts drop `gender == 3` as indeterminate ([cohort exclusions](../../../../.github/copilot-instructions.md#cohort-exclusions-standard-applied-in-all_diabetes_cohortr)).
- `acceptable` and `patienttypeid` each hold a single value in this extract.
- `regenddate` can be `9999-12-31`, and both death dates can be `1860-01-01`; these values are not explained in the specification. Event dates are checked against `r_valid_date_lookup` ([date filtering](../../../../.github/copilot-instructions.md#date-filtering)).
- `mob` is mostly NULL, as the specification gives it only for patients aged under 16.
- Date of birth used by the scripts (CPRD-Codelists readme, "General notes on implementation"): the 15th of the birth month, or 30 June where only the year is known, moved earlier to the earliest observation or the registration start date if either is earlier (ignoring dates before the birth month or year). This differs from `r_valid_date_lookup.min_dob`.
- `regenddate` has a minimum in 2004 because the extract required a diabetes code during registration on or after 01/01/2004, so no registration ends before 2004.

## Differences from the public specification and the aurum package

- Specification types `patid` and `usualgpstaffid` as TEXT (and recommends storing long identifiers as text); the server uses BIGINT. `patid` arrives in R as integer64 ([dbplyr / MySQL quirks](../../../../.github/copilot-instructions.md#dbplyr--mysql-quirks)).
- Server matches the aurum package definition (columns, types, indexes).
