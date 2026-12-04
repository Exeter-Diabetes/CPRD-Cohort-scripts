# Structure and profile of the raw tables read by the cohort scripts (read-only, aggregates only)
# part "schema":  columns, types, indexes, engine per table (information_schema, seconds)
# part "profile": per column NULL count, distinct count, min/max (dates and numbers; not identifier columns)
#   small tables in full; large tables on a server-side random sample of patids (temporary table, nothing kept)
# Usage: Rscript raw_table_profile.R <schema|profile> [cprdEnv] [output folder]
#   defaults: cprdEnv = diabetes-jun2024, output folder = working directory

library(tidyverse)
library(aurum)

args <- commandArgs(trailingOnly=TRUE)
part <- args[1]
stopifnot(part %in% c("schema", "profile"))
cprd_env <- if (length(args) >= 2) args[2] else "diabetes-jun2024"
out_dir <- if (length(args) >= 3) args[3] else getwd()

cprd = CPRDData$new(cprdEnv = cprd_env, cprdConf = "~/.aurum.yaml")
con <- cprd$.con

## Tables read by the cohort scripts (aurum aliases)
aliases <- c("patient", "practice", "staff", "observation", "drugIssue", "referral",
             "hesDiagnosisEpi", "hesHospital", "hesProceduresEpi", "hesEpisodes", "hesPrimaryDiagHosp", "hesPatient",
             "onsDeath", "patientImd", "patidsWithLinkage",
             "validDateLookup", "ohaLookup", "commonDose", "jobCat", "refUrgency")

## Large tables profiled on a random patid sample
big <- c("observation", "drugIssue", "referral", "hesDiagnosisEpi", "hesProceduresEpi", "hesEpisodes")
n_sample <- 2000

found <- intersect(aliases, names(cprd$tables))
if (length(setdiff(aliases, found)) > 0) print(paste("not in this environment:", paste(setdiff(aliases, found), collapse=", ")))

tab_map <- tibble(alias=found, schema=cprd$.dataDb, table_name=map_chr(found, ~cprd$.conventions[[.x]])) %>%
  bind_rows(tibble(alias="code_sets", schema=cprd$.analysisDb, table_name="code_sets"))


############################################################################################

# Schema

if (part == "schema") {

  where <- paste0("(", paste0("(TABLE_SCHEMA='", tab_map$schema, "' AND TABLE_NAME='", tab_map$table_name, "')", collapse=" OR "), ")")

  cols <- DBI::dbGetQuery(con, paste("SELECT TABLE_SCHEMA AS `schema`, TABLE_NAME AS table_name, ORDINAL_POSITION AS pos, COLUMN_NAME AS column_name,
    COLUMN_TYPE AS column_type, IS_NULLABLE AS nullable, COLUMN_DEFAULT AS column_default, COLUMN_KEY AS column_key
    FROM information_schema.COLUMNS WHERE", where, "ORDER BY TABLE_SCHEMA, TABLE_NAME, ORDINAL_POSITION"))
  idx <- DBI::dbGetQuery(con, paste("SELECT TABLE_SCHEMA AS `schema`, TABLE_NAME AS table_name, INDEX_NAME AS index_name, NON_UNIQUE AS non_unique,
    SEQ_IN_INDEX AS seq, COLUMN_NAME AS column_name
    FROM information_schema.STATISTICS WHERE", where, "ORDER BY TABLE_SCHEMA, TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX"))
  tabs <- DBI::dbGetQuery(con, paste("SELECT TABLE_SCHEMA AS `schema`, TABLE_NAME AS table_name, ENGINE AS engine, TABLE_COLLATION AS collation
    FROM information_schema.TABLES WHERE", where))

  write_csv(tab_map %>% left_join(tabs, by=c("schema", "table_name")), file.path(out_dir, "schema_tables.csv"))
  write_csv(cols, file.path(out_dir, "schema_columns.csv"))
  write_csv(idx, file.path(out_dir, "schema_indexes.csv"))
  print(paste(nrow(tab_map), "tables,", nrow(cols), "columns,", nrow(idx), "index rows"))
}


############################################################################################

# Profile (run schema first)

if (part == "profile") {

  ## Random patid sample kept on the server (temporary table, gone when the session ends)
  pat <- tab_map %>% filter(alias=="patient")
  DBI::dbExecute(con, sprintf("CREATE TEMPORARY TABLE %s.tmp_profile_patids (patid BIGINT PRIMARY KEY) ENGINE=MEMORY
    SELECT patid FROM %s.%s ORDER BY RAND() LIMIT %d", cprd$.analysisDb, pat$schema, pat$table_name, n_sample))

  cols <- read_csv(file.path(out_dir, "schema_columns.csv"), show_col_types=FALSE)
  out_file <- file.path(out_dir, "profile.csv")
  done <- if (file.exists(out_file)) unique(read_csv(out_file, show_col_types=FALSE)$table_name) else character(0)

  for (k in seq_len(nrow(tab_map))) {
    t <- tab_map[k, ]
    if (t$table_name %in% done) next
    tc <- cols %>% filter(schema==t$schema, table_name==t$table_name)
    sampled <- t$alias %in% big & "patid" %in% tc$column_name
    from <- if (sampled) sprintf("%s.tmp_profile_patids s STRAIGHT_JOIN %s.%s x ON x.patid=s.patid", cprd$.analysisDb, t$schema, t$table_name) else sprintf("%s.%s x", t$schema, t$table_name)

    ## min/max for dates and numbers only, never for identifier columns (names ending in id, spno, epikey, primary_key)
    is_range <- str_detect(tc$column_type, "^(date|datetime|timestamp|int|bigint|smallint|tinyint|mediumint|decimal|double|float)") &
      !str_detect(tolower(tc$column_name), "id$|^spno$|^epikey$|^primary_key$")
    exprs <- c("COUNT(*) AS n_rows",
               map_chr(seq_len(nrow(tc)), function(i) {
                 c0 <- paste0("x.`", tc$column_name[i], "`")
                 e <- sprintf("SUM(%1$s IS NULL) AS `null__%2$s`, COUNT(DISTINCT %1$s) AS `distinct__%2$s`", c0, i)
                 if (is_range[i]) e <- paste0(e, sprintf(", CAST(MIN(%1$s) AS CHAR) AS `min__%2$s`, CAST(MAX(%1$s) AS CHAR) AS `max__%2$s`", c0, i))
                 e
               }))
    if (sampled) print(DBI::dbGetQuery(con, paste("EXPLAIN SELECT COUNT(*) FROM", from))[, c("table", "type", "key", "rows")])
    t0 <- Sys.time()
    r <- DBI::dbGetQuery(con, paste("SELECT", paste(exprs, collapse=", "), "FROM", from))
    secs <- round(as.numeric(difftime(Sys.time(), t0, units="secs")), 1)
    g <- function(p, i) { v <- r[[paste0(p, "__", i)]]; if (is.null(v)) NA_character_ else as.character(v) }
    row <- tibble(alias=t$alias, schema=t$schema, table_name=t$table_name, column_name=tc$column_name, column_type=tc$column_type,
                  basis=ifelse(sampled, paste0("sample of ", n_sample, " random patids"), "full table"), n_rows=as.numeric(r$n_rows),
                  n_null=map_dbl(seq_len(nrow(tc)), ~as.numeric(g("null", .x))),
                  n_distinct=map_dbl(seq_len(nrow(tc)), ~as.numeric(g("distinct", .x))),
                  min=map_chr(seq_len(nrow(tc)), ~g("min", .x)), max=map_chr(seq_len(nrow(tc)), ~g("max", .x)),
                  profiled_at=format(Sys.time(), tz="UTC"), seconds=secs)
    write_csv(row, out_file, append=file.exists(out_file))
    print(paste(t$alias, row$basis[1], row$n_rows[1], "rows,", secs, "s"))
  }
}
