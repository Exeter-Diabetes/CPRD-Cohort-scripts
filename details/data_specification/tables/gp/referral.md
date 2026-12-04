# referral

CPRD Aurum Referral file: referral details recorded on the GP system. Each row is linked to an observation (CPRD Aurum Data Specification, Referral).

Read in the scripts as `cprd$tables$referral`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: a random sample of 2000 patients (patids drawn from the patient table), not the full table. Rows for these patients: 19301. All NULL counts, distinct counts and ranges below are for this sample only.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | YES | Encrypted patient identifier. Links to `patient`. | 0 | 1796 |  | sample |
| `obsid` | bigint unsigned | NO | Observation identifier. Links to `observation`. | 0 | 19301 |  | sample |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 989 |  | sample |
| `refsourceorgid` | bigint | YES | Source organisation of the referral. Marked "Not currently populated". | 19301 | 0 |  | sample |
| `reftargetorgid` | bigint | YES | Target organisation of the referral. Marked "Not currently populated" (the specification repeats the source description here). | 6972 | 3782 |  | sample |
| `refurgencyid` | tinyint | YES | Urgency of the referral (e.g. routine, urgent). Lookup RefUrgency.txt (`r_ref_urgency`). | 0 | 5 |  | sample |
| `refservicetypeid` | tinyint | YES | Type of service the referral relates to (e.g. assessment, management). Lookup RefServiceType.txt. | 0 | 11 |  | sample |
| `refmodeid` | tinyint | YES | Mode of referral (e.g. telephone, written). Lookup RefMode.txt. | 0 | 4 |  | sample |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (obsid).
- Other indexes: (patid); (pracid); (refmodeid); (refservicetypeid); (refsourceorgid); (reftargetorgid); (refurgencyid).
- `refurgencyid` joins `r_ref_urgency`; (`patid`, `obsid`) joins `observation` to get the referral date (`obsdate`).

## Conventions and quirks

- The table has no date column; the date comes from the linked observation.
- `refsourceorgid` is NULL in every sampled row.

## Differences from the public specification and the aurum package

- The specification marks `reftargetorgid` as not populated, but it holds values in the sample.
- Specification types `patid` and `obsid` as TEXT; the server uses BIGINT.
- Server matches the aurum package definition.
