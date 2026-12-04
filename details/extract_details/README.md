# Extract details

* `all_diabetes_jul24_collapsed.txt`: the 1,823 medcodes used to define the diabetes extract, on one comma-separated line with no header. They are the codes of the CPRD-Codelists file `Medcodes/Diabetes/exeter_medcodelist_all_diabetes.txt`.
* `jun24dm_Define_log.txt`: log from defining the patient list (June 2024 CPRD Aurum release). The extract was defined in CPRD Define (version 3.1.0, June 2024 Aurum release) as acceptable patients of any recorded gender (male, female, indeterminate) with at least one observation with a code from this list, dated within their registration period and between 01/01/2004 and 10/07/2024 (CPRD Define settings for this extract). The log gives the number of patients after each step.
* `readme_counts.R`: every number (n) in the READMEs is filled from this script. For each number it runs one exact count on the server (or reads the Define log for the extract steps) and writes `readme_counts.csv` (name, value, source table, filter, table creation time, run date).

Numbers in the READMEs are followed by a marker (`<!-- n:name -->`; in mermaid diagrams a `%% n:name` line below the node), which is how the script finds them.

Run from this folder, with an aurum connection (`~/.aurum.yaml`) to the server:

* `Rscript readme_counts.R check`: runs the counts, writes `readme_counts.csv` and `readme_counts_check.csv` (number now in the README next to the new number). No README is changed.
* `Rscript readme_counts.R fill`: writes the values in `readme_counts.csv` into the READMEs. No server needed.

Run after a rebuild of the tables: check first, fill after reviewing the check file.
