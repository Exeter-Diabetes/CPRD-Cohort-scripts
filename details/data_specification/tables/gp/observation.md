# observation

CPRD Aurum Observation file: medical history entered on the GP system, including symptoms, measurements, test results and diagnoses (CPRD Aurum Data Specification, Observation).

Read in the scripts as `cprd$tables$observation`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Data Specification, version 3.4 (14 March 2024)
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- Exeter Diabetes CPRD-Codelists repository readme, section "General notes on implementation" (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: a random sample of 2000 patients (patids drawn from the patient table), not the full table. Rows for these patients: 3095841. All NULL counts, distinct counts and ranges below are for this sample only.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `patid` | bigint unsigned | YES | Encrypted patient identifier. Links to `patient`. | 0 | 2000 |  | sample |
| `consid` | bigint unsigned | YES | Linked consultation identifier; may be missing, as observations need not be entered in a consultation. | 1240802 | 595405 |  | sample |
| `pracid` | mediumint | YES | Encrypted practice identifier. | 0 | 1053 |  | sample |
| `obsid` | bigint unsigned | NO | Unique observation identifier. | 0 | 3095841 |  | sample |
| `obsdate` | date | YES | Date associated with the event. | 1665 | 15104 | 1860-01-01 to 9999-12-31 | sample |
| `enterdate` | date | YES | Date the event was entered into EMIS Web. | 0 | 13122 | 1860-01-01 to 9999-12-31 | sample |
| `staffid` | bigint | YES | Staff member who took the consultation. Links to `staff`. | 389226 | 77213 |  | sample |
| `parentsobsid` | bigint unsigned | YES | Parent observation (`obsid`), grouping related observations such as systolic and diastolic blood pressure. Called `parentobsid` in the specification. | 2246899 | 200768 |  | sample |
| `medcodeid` | bigint | YES | CPRD code for the medical term selected by the GP. Lookup: medical dictionary. | <10 | 26084 |  | sample |
| `testvalue` | decimal(19,3) | YES | Measurement or test value. Called `value` in the specification. | 1883471 | 11198 | -287.000 to 311000000.000 | sample |
| `numunitid` | bigint | YES | Unit of measurement. Lookup NumUnit.txt. | 1954490 | 918 |  | sample |
| `obstypeid` | mediumint | YES | Type of observation (e.g. allergy, family history, observation). Lookup ObsType.txt. | 0 | 10 |  | sample |
| `numrangelow` | decimal(19,3) | YES | Low boundary of the normal range for the measurement. | 2359186 | 629 | -3.200 to 61000.000 | sample |
| `numrangehigh` | decimal(19,3) | YES | High boundary of the normal range for the measurement. | 2337118 | 1021 | 0.000 to 1000000000.000 | sample |
| `probobsid` | bigint unsigned | YES | `obsid` of a problem the observation is associated with. | 2981144 | 21045 |  | sample |

Ranges are shown for date and number columns only, never for identifier columns.

NULL counts below 10, or within 10 of the row count, are shown as `<10` or `all but <10`.

## Keys, indexes and joins

- Primary key: (obsid).
- Other indexes: (medcodeid); (numunitid); (obsdate); (obstypeid); (parentsobsid); (patid); (pracid); (probobsid); (staffid).
- Codelists join on `medcodeid` (`inner_join(codes$<name>, by = "medcodeid")`, [joining codelists](../../../../.github/copilot-instructions.md#joining-codelists)).
- Joined to `r_valid_date_lookup` on `patid` to keep valid dates.
- `referral` rows take their date from here: `referral` joins on (`patid`, `obsid`).

## Conventions and quirks

- `obsdate` can be NULL, and `obsdate`/`enterdate` range from `1860-01-01` to `9999-12-31` even in the sample; the scripts keep only `obsdate` between `min_dob` and `gp_end_date` ([date filtering](../../../../.github/copilot-instructions.md#date-filtering)). The codelists readme explains why `obsdate`, not `enterdate`, is used, and treats `enterdate` values 1860-01-01, 1899-12-30 and 1899-12-31 as placeholders (CPRD-Codelists readme, "General notes on implementation").
- `testvalue` units vary within a code and `numunitid` is often NULL; values are cleaned per biomarker, including unit conversions such as HbA1c % to mmol/mol ([biomarkers](../../../../.github/copilot-instructions.md#biomarkers-ehrbiomarkr-package)). A value is kept when it is within the acceptable limits and `numunitid` is an accepted unit for that biomarker or missing (CPRD-Codelists `Medcodes/Biomarkers/biomarker_acceptable_limits.txt` and `biomarker_acceptable_units.txt`; EHRBiomarkr `clean_biomarker_values` and `clean_biomarker_units`).
- `testvalue` includes negative and very large values in the sample.

## Differences from the public specification and the aurum package

- Column names differ from the specification: `value` is `testvalue`, `parentobsid` is `parentsobsid` (its index is still named `x_observation_parentobsid`).
- Specification types identifier columns (`patid`, `consid`, `obsid`, `staffid`, `parentobsid`, `medcodeid`, `probobsid`) as TEXT; the server uses BIGINT.
- Server matches the aurum package definition.
