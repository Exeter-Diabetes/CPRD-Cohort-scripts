# r_job_cat

CPRD JobCat lookup: job category of the staff member (CPRD Aurum Lookups Specification, JobCat.txt).

Read in the scripts as `cprd$tables$jobCat`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 264.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `jobcatid` | mediumint | NO | Identifier for the job category. | 0 | 264 |  | full |
| `description` | varchar(100) | YES | Description of the job category. | 0 | 264 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (jobcatid).
- No other indexes.
- `staff.jobcatid` = `jobcatid`; `description` becomes the usual GP job category.

## Conventions and quirks

- Some `staff.jobcatid` values are NULL, so the job category can be missing after the join.

## Differences from the public specification and the aurum package

- Server matches the aurum package definition.
