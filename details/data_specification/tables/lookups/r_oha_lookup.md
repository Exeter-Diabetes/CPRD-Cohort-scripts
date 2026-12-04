# r_oha_lookup

Maps product codes of all glucose-lowering drugs other than insulin to drug class and substance. The name dates from when the list held oral drugs only; it now also holds GLP-1 receptor agonists (injectable and oral) and tirzepatide (class GIPGLP1). Team-made lookup, not a CPRD file: it is the product code and the four class and substance columns of the OHA prodcode codelist in the CPRD-Codelists repository (`Prodcodes/Diabetes medications/exeter_prodcodelist_ohas.txt`), loaded with the aurum package. Combination products have a second class and substance.

Read in the scripts as `cprd$tables$ohaLookup`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD-Codelists repository, `Prodcodes/Diabetes medications/exeter_prodcodelist_ohas.txt` (https://github.com/Exeter-Diabetes/CPRD-Codelists)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 341.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `prodcodeid` | bigint unsigned | NO | CPRD product code (as `drug_issue.prodcodeid`). | 0 | 341 |  | full |
| `drug_class_1` | varchar(10) | YES | Drug class of the product, or of its first component for a combination product (codelist column `drug_class_1`). Class codes are listed in [diabetes medications](../../../../.github/copilot-instructions.md#diabetes-medications). | 0 | 9 |  | full |
| `drug_class_2` | varchar(10) | YES | Drug class of the second component of a combination product; NULL otherwise (codelist column `drug_class_2`). | 287 | 5 |  | full |
| `drug_substance_1` | varchar(30) | YES | Drug substance of the product, or of its first component (codelist column `drug_substance_1`). | 0 | 38 |  | full |
| `drug_substance_2` | varchar(30) | YES | Drug substance of the second component of a combination product; NULL otherwise (codelist column `drug_substance_2`). | 287 | 9 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (prodcodeid).
- No other indexes.
- `drug_issue` joins on `prodcodeid` to make the raw OHA prescription table.

## Conventions and quirks

- The codelist file has more columns (product name, formulation, route, substance strength, BNF chapter); only the product code and the four class and substance columns are loaded. Empty second class and substance are loaded as NULL.
- The scripts take insulin prescriptions from a separate prodcode codelist (`exeter_prodcodelist_insulin.txt`), not from this lookup.

## Differences from the public specification and the aurum package

- Server matches the aurum package definition and the codelist file (341 product codes; same number of distinct classes and substances).
