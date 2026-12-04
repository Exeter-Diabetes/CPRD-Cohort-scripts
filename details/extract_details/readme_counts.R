# Numbers (n) shown in the READMEs: one exact count per number, all filled from this script
# check (default): runs the counts on the server, writes readme_counts.csv and readme_counts_check.csv
#   (the number now in the README next to the new number); no README is changed
# fill: writes the values in readme_counts.csv into the READMEs at their markers (no server needed)
# Run from this folder: Rscript readme_counts.R check|fill
# Markers: <!-- n:name --> straight after a number in text; in a mermaid block a line '%% n:name1,name2'
# below a node line marks the numbers on the line above, in order (each n=... and each number with thousands separators)

library(tidyverse)
library(aurum)

rm(list=ls())

args <- commandArgs(trailingOnly=TRUE)
mode <- if (length(args)) args[1] else "check"
stopifnot(mode %in% c("check", "fill"))

source("../../shared/00_config.R")     # stage: "c_" while the rebuilt tables carry the c_ prefix, "" after the switch
source("../../shared/00_functions.R")

define_log <- "jun24dm_Define_log.txt"
out_file <- "readme_counts.csv"
check_file <- "readme_counts_check.csv"
run_date <- as.character(Sys.Date())

readmes <- c("../../README.md",
             "../../01-At-diagnosis/README.md",
             "../../02-Prevalent/README.md",
             "../../03-Treatment-response-(MASTERMIND)/README.md",
             "../../04-Non-diabetes control group/README.md",
             "../../05-3year-post-diagnosis/README.md")


############################################################################################

# README read / replace functions

fmt_n <- function(x) formatC(x, format="f", digits=0, big.mark=",")

inline_re <- "([0-9][0-9,]*)?<!-- n:([a-z0-9_]+) -->"
mmd_re <- "^\\s*%% n:([a-z0-9_,]+)\\s*$"
slot_re <- "\\bn=\\s?[0-9,]*|[0-9]{1,3}(,[0-9]{3})+"

split_lines <- function(file) str_split(read_file(file), "\n")[[1]]

# Value shown at each marker of a README (NA if the number is blank)
readme_markers <- function(file) {
  x <- split_lines(file)
  out <- tibble(file=character(), line=integer(), name=character(), readme_value=numeric())
  for (i in seq_along(x)) {
    m <- str_match_all(x[i], inline_re)[[1]]
    if (nrow(m)) out <- bind_rows(out, tibble(file=file, line=i, name=m[, 3], readme_value=as.numeric(str_remove_all(m[, 2], ","))))
    if (i > 1 && str_detect(x[i], mmd_re)) {
      nm <- str_split(str_match(x[i], mmd_re)[, 2], ",")[[1]]
      s <- str_extract_all(x[i - 1], slot_re)[[1]]
      stopifnot(length(s) == length(nm))
      out <- bind_rows(out, tibble(file=file, line=i - 1, name=nm, readme_value=as.numeric(str_remove_all(str_remove(s, "^n=\\s?"), ","))))
    }
  }
  out
}

# Replace the number at each marker with values[name] (named numeric; NA or missing name leaves the text as it is)
fill_file <- function(file, values) {
  text <- read_file(file)
  x <- str_split(text, "\n")[[1]]
  new_text <- function(nm, old) if (is.na(values[nm])) old else fmt_n(values[nm])
  for (i in seq_along(x)) {
    x[i] <- str_replace_all(x[i], inline_re, function(m) vapply(m, function(m1) {
      p <- str_match(m1, inline_re)
      paste0(new_text(p[, 3], replace_na(p[, 2], "")), "<!-- n:", p[, 3], " -->")
    }, "", USE.NAMES=FALSE))
    if (i > 1 && str_detect(x[i], mmd_re)) {
      nm <- str_split(str_match(x[i], mmd_re)[, 2], ",")[[1]]
      k <- 0
      x[i - 1] <- str_replace_all(x[i - 1], slot_re, function(m) vapply(m, function(m1) {
        k <<- k + 1
        if (!str_starts(m1, "n=")) return(new_text(nm[k], m1))
        p <- str_match(m1, "^n=(\\s?)([0-9,]*)$")
        if (p[, 3] == "") paste0("n=", new_text(nm[k], ""), p[, 2]) else paste0("n=", p[, 2], new_text(nm[k], p[, 3]))
      }, "", USE.NAMES=FALSE))
    }
  }
  new <- paste(x, collapse="\n")
  if (!identical(new, text)) write_file(new, file)
  invisible(NULL)
}


############################################################################################

# Define log reader: value on the first line that starts with the label (e.g. "Total patients meeting all criteria: 2,727,999")

log_value <- function(file, label) {
  x <- str_subset(read_lines(file), fixed(label))
  x <- x[str_starts(x, fixed(label))]
  stopifnot(length(x) == 1)
  as.numeric(str_remove_all(str_extract(x, "[0-9][0-9,]*$"), ","))
}


############################################################################################

# Counts: one entry per number
# src / semi / anti: "<analysis prefix>/<table>" (analysis prefix as in an(cprd, prefix), "raw" = CPRD raw table); <date> = latest dated table
# filter: R condition on src, applied on the server; distinct: column counted with COUNT(DISTINCT), else COUNT(*)
# semi / anti: keep / drop patids found in these tables

cnt <- function(name, src, filter=NA, distinct=NA, semi=NULL, anti=NULL) list(name=name, src=src, filter=filter, distinct=distinct, semi=semi, anti=anti)
from_log <- function(name, label) list(name=name, log=label)
no_source <- function(name, note) list(name=name, note=note)

pc <- "diabetes_cohort/practice_exclusion_ids"
gx <- "diabetes_cohort/gender_exclusion_ids"

specs <- list(
  # Flow diagram (root README)
  from_log("extract_patients", "Total patients meeting all criteria:"),
  cnt("practice_excl", pc),
  cnt("gender_excl", gx),
  cnt("after_exclusions", "raw/patient", anti=c(pc, gx)),
  cnt("qof_valid", "diabetes_cohort/qof_ids", anti=c(pc, gx)),
  cnt("insipidus", "diabetes_cohort/insipidus_ids", semi="diabetes_cohort/qof_ids", anti=c(pc, gx)),
  cnt("gestational", "diabetes_cohort/gestational_ids", semi="diabetes_cohort/qof_ids", anti=c(pc, gx)),
  cnt("diabetes_ids", "diabetes_cohort/ids"),
  cnt("type_inconsistent", "diabetes_cohort/ids", anti="all/diabetes_cohort"),
  cnt("diabetes_cohort", "all/diabetes_cohort"),
  cnt("at_diag_cohort", "at_diag/final_<date>"),
  cnt("prevalent_cohort", "prev/final_merge"),
  cnt("mm_patients", "mm/<date>_t2d_1stinstance", distinct="patid"),
  cnt("mm_drug_periods", "mm/<date>_t2d_1stinstance"),

  # At-diagnosis README
  cnt("at_diag_excl_reg_window", "all/diabetes_cohort", filter="is.na(dm_diag_date_all)"),
  cnt("at_diag_excl_before_reg", "all/diabetes_cohort", filter="!is.na(dm_diag_date_all) & dm_diag_date_all < regstartdate"),

  # 3-year README
  cnt("at_diag_with_diag_date", "at_diag/index_dates"),
  cnt("y3_cohort", "3yr/final_<date>"),
  cnt("y3_died", "all/diabetes_cohort", filter="!is.na(index_date_3yr) & !is.na(death_date) & death_date <= index_date_3yr"),
  no_source("y3_deregistered", "deregistered before 3 years: the 3yr scripts do not filter on deregistration, definition to be set"),

  # Non-diabetes control group README (denominator files and other releases, no table built by these scripts)
  no_source("control_acceptable_ids", "IDs with acceptable data quality in the June 2024 release: denominator file"),
  no_source("control_not_in_extract", "IDs not in the diabetes extract: denominator file"),
  no_source("control_in_sep24", "of these, IDs also in the September 2024 release: denominator files"),
  no_source("control_in_mar24_only", "IDs only in the March 2024 release: denominator files")
)


############################################################################################

# Server counts (check mode)

get_table <- function(ref) {
  p <- str_split(ref, "/")[[1]]
  if (p[1] == "raw") return(list(tbl=cprd$tables[[p[2]]], full=p[2], db=NA_character_))
  a <- an(cprd, p[1])
  nm <- p[2]
  if (str_detect(nm, fixed("<date>"))) {
    rx <- paste0("^", a$name, "_", str_replace(nm, fixed("<date>"), "[0-9]{8}"), "$")
    x <- DBI::dbGetQuery(a$.con, paste0("SELECT TABLE_NAME AS table_name FROM information_schema.TABLES WHERE TABLE_SCHEMA = '",
                                        a$.analysisDb, "' AND TABLE_NAME LIKE '", a$name, "_%'"))$table_name
    nm <- str_remove(max(str_subset(x, rx)), paste0("^", a$name, "_"))
  }
  list(tbl=a$cached2(nm), full=paste0(a$name, "_", nm), db=a$.analysisDb, con=a$.con)
}

run_spec <- function(s) {
  row <- function(value, source_table, filter, create_time=NA_character_)
    tibble(name=s$name, value=value, source_table=source_table, filter=filter, table_create_time=create_time, run_date=run_date)
  if (!is.null(s$log)) return(row(log_value(define_log, s$log), define_log, s$log))
  if (!is.null(s$note)) return(row(NA_real_, NA_character_, paste0("no source: ", s$note)))

  main <- get_table(s$src)
  t <- main$tbl
  used <- list(main)
  if (!is.na(s$filter)) t <- t %>% filter(!!parse_expr(s$filter))
  for (r in s$semi) { x <- get_table(r); t <- t %>% semi_join(x$tbl, by="patid"); used <- c(used, list(x)) }
  for (r in s$anti) { x <- get_table(r); t <- t %>% anti_join(x$tbl, by="patid"); used <- c(used, list(x)) }
  if (is.na(s$distinct)) t <- t %>% summarise(n=n()) else t <- t %>% summarise(n=n_distinct(!!sym(s$distinct)))
  n <- as.numeric(pull(t, n))

  # CREATE_TIME of the newest analysis table used
  tabs <- Filter(function(u) !is.na(u$db), used)
  ct <- NA_character_
  if (length(tabs)) {
    ct <- as.character(DBI::dbGetQuery(tabs[[1]]$con, paste0("SELECT MAX(CREATE_TIME) AS ct FROM information_schema.TABLES WHERE TABLE_SCHEMA = '",
                                       tabs[[1]]$db, "' AND TABLE_NAME IN (", paste0("'", map_chr(tabs, "full"), "'", collapse=", "), ")"))$ct)
  }
  flt <- c(if (!is.na(s$filter)) s$filter,
           if (length(s$semi)) paste0("semi_join ", paste(map_chr(s$semi, ~ get_table(.x)$full), collapse=", "), " on patid"),
           if (length(s$anti)) paste0("anti_join ", paste(map_chr(s$anti, ~ get_table(.x)$full), collapse=", "), " on patid"),
           if (!is.na(s$distinct)) paste0("COUNT(DISTINCT ", s$distinct, ")"))
  row(n, main$full, if (length(flt)) paste(flt, collapse="; ") else "COUNT(*)", ct)
}

if (mode == "check") {
  cprd <- aurum::CPRDData$new(cprdEnv=cprd_env, cprdConf=cprd_conf)

  counts <- map_dfr(specs, run_spec)
  write_csv(counts, out_file)

  check <- map_dfr(readmes, readme_markers) %>%
    select(name, file, readme_value) %>%
    full_join(select(counts, name, new_value=value), by="name") %>%
    mutate(same=readme_value == new_value) %>%
    select(name, file, readme_value, new_value, same)
  write_csv(check, check_file)
  print(check, n=Inf)
}


############################################################################################

# Fill the READMEs from readme_counts.csv

if (mode == "fill") {
  counts <- read_csv(out_file, show_col_types=FALSE)
  values <- setNames(counts$value, counts$name)
  for (f in readmes) {
    before <- readme_markers(f)
    fill_file(f, values)
    after <- readme_markers(f)
    message(f, ": ", sum(before$readme_value != after$readme_value | is.na(before$readme_value) != is.na(after$readme_value)), " of ", nrow(before), " numbers changed")
  }
}
