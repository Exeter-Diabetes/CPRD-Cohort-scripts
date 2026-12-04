# code_sets

Codelists used by the scripts, held in one table in the analysis database (not with the raw CPRD tables). The codelists themselves are public in the [CPRD-Codelists repository](https://github.com/Exeter-Diabetes/CPRD-Codelists): medcodes (for `observation`), prodcodes (for `drug_issue`), ICD-10 (for HES diagnoses) and OPCS-4 (for HES procedures). The table is filled and read by the [aurum package](https://github.com/Exeter-Diabetes/CPRD-analysis-package).

MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- aurum package code set definitions (`R/CPRDCodeSets.R`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)
- CPRD-Codelists repository readme (https://github.com/Exeter-Diabetes/CPRD-Codelists)

Profile basis: full table. Rows: 40849.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Basis |
|---|---|---|---|---|---|---|
| `codeid` | varchar(20) | NO | The code: a medcodeid, prodcodeid, ICD-10 or OPCS-4 code, depending on the codelist. Medcode and prodcode values longer than 6 characters have non-digits removed when loaded (aurum package `R/CPRDCodeSets.R`), which drops the `#` suffixes described in the CPRD-Codelists readme. | 0 | 36049 | full |
| `category` | varchar(256) | YES | Optional category column from the codelist file; NULL unless the codelist was loaded with a named category column (loading a whole folder with `loadAll` passes none). | 35792 | 61 | full |
| `setname` | varchar(256) | NO | Codelist name; the scripts use it as `codes$<setname>`. Codelists loaded by folder (`loadAll`) are named after their file, in lower case, without the `exeter_medcodelist_`, `exeter_prodcodelist_` or `exeter_` prefix (so `icd10_...`, `opcs4_...`). Codelists loaded one at a time are named by the loader, so one file can be stored under several names with different categories. | 0 | 336 | full |
| `version` | varchar(32) | NO | Codelist version, a date string: `01/06/2024` (codelists updated in 2024) or `31/10/2021` (see Versions). | 0 | 2 | full |
| `type` | varchar(32) | YES | Kind of code: `medcodeid`, `prodcodeid`, `icd10` or `opcs4`. | 0 | 4 | full |
| `hash` | char(32) | YES | MD5 hash of the digits of the codelist's codes (non-digits removed); the aurum package uses it to skip reloading an unchanged codelist. | 0 | 133 | full |

## Keys, indexes and joins

- Primary key: (`codeid`, `setname`, `version`).
- Other indexes: (`codeid`).

## Versions

The same codelist can be stored more than once under different `version` values. The scripts load one version for all codelists at the start:

```r
codesets = cprd$codesets()
codes = codesets$getAllCodeSetVersion(v = "01/06/2024")
```

`codes$<name>` is then a lazy filter on this table for that codelist and version, joined to the raw tables as described in [joining codelists](../../.github/copilot-instructions.md#joining-codelists). Production scripts use version `01/06/2024`.

- `01/06/2024` holds the codelists updated in 2024. `31/10/2021` also holds codelists that were not updated in 2024 and were reloaded unchanged, consistent with the list of updated codelists in the CPRD-Codelists readme. A codelist held only under `31/10/2021` is not seen by a script that loads `01/06/2024` ([CPRD Aurum release](../../.github/copilot-instructions.md#cprd-aurum-release)).
- Release note (CPRD-Codelists readme): papers published up to 2024 used the pre-2024 branch (based on the October 2020 extract). The main-branch codelists add codes from the June 2024 extract without removing October 2020 codes.

## Conventions and quirks

- `codeid` is text, while `observation.medcodeid` and `drug_issue.prodcodeid` are BIGINT, so MySQL converts types in those joins.
- ICD-10 codes are matched by prefix (`LIKE CONCAT(icd10,'%')`), so a short code matches all its longer codes. OPCS-4 matching is set per cohort in the scripts (`opcs_match` in `shared/00_config.R`): exact for at-diagnosis, 3-year and prevalent, prefix for MASTERMIND.
- The CPRD-Codelists readme says 3-character ICD-10 and OPCS-4 codes are meant to match the longer codes under them. Some 3-character codes were deliberately left out because a prefix would pull in other codes (CPRD-Codelists `ICD10/Readme.txt`).
- Code formats: ICD-10 files use the dotted form (`I11.0`); OPCS-4 files have no dot (`K401`).
- The collation is case-insensitive.
