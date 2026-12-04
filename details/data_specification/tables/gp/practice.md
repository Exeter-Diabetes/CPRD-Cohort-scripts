# practice

CPRD Aurum Practice file: practice identifier, region and last collection date (CPRD Aurum Data Specification, Practice).

Read in the scripts as `cprd$tables$practice`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 1784.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `pracid` | mediumint | NO | Encrypted unique practice identifier. | 0 | 1784 |  | full |
| `lcd` | date | YES | Date of the most recent CPRD data collection for the practice. | 0 | 123 | 2018-02-22 to 2024-03-19 | full |
| `uts` | date | YES | Up-to-standard date. Marked "Not currently populated" in the specification. | 1784 | 0 |  | full |
| `region` | mediumint | YES | Where in the UK the practice is based. Lookup Region.txt. | 0 | 10 | 1 to 12 | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (pracid).
- Other indexes: (lcd); (region).
- Joined to `patient` on `pracid`; the cohort script takes `lcd` and `region`.

## Conventions and quirks

- `uts` is NULL in every row, as the specification says.
- `lcd` is one of the limits used for the valid end of GP records (see `r_valid_date_lookup`).

## Differences from the public specification and the aurum package

- The specification says `region` is the ONS region for English practices; the lookups specification (Region.txt) says Strategic Health Authority. The two public documents disagree. The Region lookup file supplied with this release lists ONS regions (0 None, 1 North East to 9 South West, 10 Wales, 11 Scotland, 12 Northern Ireland), matching the Data Specification. The aurum package loads it as `r_region` (`data-raw/lookup-tables.yaml`).
- Server matches the aurum package definition.
