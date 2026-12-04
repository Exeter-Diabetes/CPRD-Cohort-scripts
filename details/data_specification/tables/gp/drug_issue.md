# drug_issue

CPRD Aurum Drug Issue file: all prescriptions issued on the GP system (CPRD Aurum Data Specification, Drug Issue).

Read in the scripts as `cprd$tables$drugIssue`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- Exeter Diabetes CPRD-Codelists repository readme, section "General notes on implementation" (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: a random sample of 2000 patients (patids drawn from the patient table), not the full table. Rows for these patients: 1568664. All NULL counts, distinct counts and ranges below are for this sample only.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | YES | Encrypted patient identifier. Links to `patient`. | 0 | 1992 |  | sample |
| `issueid` | bigint unsigned | NO | Unique issue record identifier. | 0 | 1568664 |  | sample |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 1053 |  | sample |
| `probobsid` | bigint unsigned | YES | `obsid` of the problem under which the prescription was issued. | 1198765 | 16345 |  | sample |
| `drugrecid` | bigint unsigned | YES | Drug template record identifier (template not released); may group repeat prescriptions from the same template. | 0 | 270643 |  | sample |
| `issuedate` | date | YES | Date associated with the event. | 0 | 11580 | 1860-01-01 to 2024-12-29 | sample |
| `enterdate` | date | YES | Date the event was entered into EMIS Web. | 0 | 11097 | 1860-01-01 to 2024-03-16 | sample |
| `staffid` | bigint | YES | Staff member who issued the treatment. Links to `staff`. | 174648 | 20257 |  | sample |
| `prodcodeid` | bigint | YES | CPRD code for the treatment selected by the GP. Lookup: product dictionary. | 0 | 8060 |  | sample |
| `dosageid` | char(64) | YES | Identifier for dosage information. Lookup common_dosages.txt (`r_common_dose`). | 0 | 36949 |  | sample |
| `quantity` | decimal(9,3) | YES | Total quantity entered by the GP for the prescribed treatment. | 0 | 384 | -1.000 to 756665.000 | sample |
| `quantunitid` | tinyint | YES | Unit of the treatment (e.g. capsule, tablet). Lookup QuantUnit.txt. | 85416 | 84 |  | sample |
| `duration` | bigint | YES | Duration of the treatment in days. | 0 | 2921 | -40200 to 65535 | sample |
| `estnhscost` | decimal(10,4) | YES | Estimated cost of the treatment to the NHS. | 0 | 23133 | -6.4000 to 4620.0000 | sample |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (issueid).
- Other indexes: (dosageid); (duration); (issuedate); (patid); (pracid); (probobsid); (prodcodeid); (quantity); (quantunitid); (staffid).
- Codelists and `r_oha_lookup` join on `prodcodeid`; `r_common_dose` joins on `dosageid`.
- `issuedate` is the prescription date used throughout; it is checked against `r_valid_date_lookup`. It is used rather than `enterdate` because the codelists readme found `enterdate` earlier than `issuedate` in about 10% of non-insulin diabetes prescriptions, and `issuedate` is when the patient starts treatment (CPRD-Codelists readme, "General notes on implementation").

## Conventions and quirks

- `issuedate` ranges from `1860-01-01` to a date after the extract date in the sample; only valid dates are kept ([date filtering](../../../../.github/copilot-instructions.md#date-filtering)).
- `quantity`, `duration` and `estnhscost` include negative values in the sample; `duration` also reaches 65535. The adherence script uses `duration` only when above 0, otherwise `quantity` / `daily_dose`.
- Glucose-lowering drugs other than insulin (oral drugs, GLP-1 receptor agonists and tirzepatide) are classified through `r_oha_lookup`; insulin and other drugs through prodcode codelists ([diabetes medications](../../../../.github/copilot-instructions.md#diabetes-medications)).

## Differences from the public specification and the aurum package

- Specification types identifier columns as TEXT; the server uses BIGINT.
- Specification says `dosageid` was "Not included in first release"; it is populated in this extract.
- Server has two indexes not in the aurum package definition: `duration` and `quantity`.
