# staff

CPRD Aurum Staff file: practice staff, including job category (CPRD Aurum Data Specification, Staff).

Read in the scripts as `cprd$tables$staff`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 1454207.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `staffid` | bigint | NO | Encrypted unique staff identifier. The last 5 digits are the practice identifier. | 0 | 1454207 |  | full |
| `pracid` | mediumint | YES | Encrypted practice identifier. Links to `practice`. | 0 | 1784 |  | full |
| `jobcatid` | mediumint | YES | Job category of the staff member. Lookup JobCat.txt (`r_job_cat`). | 223 | 262 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (staffid).
- Other indexes: (jobcatid); (pracid).
- `patient.usualgpstaffid` = `staffid`, then `jobcatid` to `r_job_cat` for the usual GP job category.

## Conventions and quirks

- `jobcatid` can be NULL.

## Differences from the public specification and the aurum package

- Specification types `staffid` as TEXT; the server uses BIGINT.
- Server matches the aurum package definition.
