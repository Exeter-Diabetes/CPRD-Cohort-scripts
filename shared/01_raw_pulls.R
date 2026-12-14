
# Raw pulls: every all_patid_raw_* table the shared layer and the features read
# An existing table is opened (it has a build record) or adopted once (it has none); a missing table is built
# fresh_raw (00_config.R): every raw table is built under the stage prefix from the source tables; no stored table is opened or adopted
# Code sources per item come from the codelists on the server (sources_of()), never from which raw tables happen to exist
# A table is flagged when it holds codes that are not on the current codelist, or when codes were added to the list and
# the source table has rows for them. Flagged tables are re-pulled under the stage prefix: with stage "c_" as
# c_all_patid_raw_* (the existing table is left as it is); with stage "" the existing table is replaced

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd
codes <- con$codes

report_sources(codes)
chk <- check_names()


############################################################################################

# What exists on the server: tables, engines and indexes (information_schema)
an_raw <- an(cprd, "all_patid", raw = TRUE)
schema_db <- an_raw$.analysisDb
dbc <- an_raw$.con
raw_pre <- paste0(an_raw$name, "_")

tabs <- DBI::dbGetQuery(dbc, sprintf("SELECT TABLE_NAME AS tname, ENGINE AS eng FROM information_schema.TABLES WHERE TABLE_SCHEMA = '%s' AND TABLE_NAME LIKE '%s%%'", schema_db, raw_pre))
stats <- DBI::dbGetQuery(dbc, sprintf("SELECT TABLE_NAME AS tname, INDEX_NAME AS iname, SEQ_IN_INDEX AS seq, COLUMN_NAME AS cname FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = '%s' AND TABLE_NAME LIKE '%s%%'", schema_db, raw_pre))
existing <- tabs$tname
engine_of <- function(name) { e <- tabs$eng[tabs$tname == paste0(raw_pre, name)]; if (length(e) == 1 && !is.na(e)) e else "MyISAM" }
actual_indexes <- function(name) {
  st <- stats[stats$tname == paste0(raw_pre, name), ]
  if (!nrow(st)) return(list())
  st <- st[order(st$iname, st$seq), ]
  unname(lapply(split(st$cname, st$iname), as.character))
}
idx_key <- function(lst) sort(vapply(lst, paste, "", collapse = ","))


# Raw table specs. kind: gp (medcodeid), icd10, opcs4, prod (prodcodeid) or none (no code column to check)
spec <- function(name, make, indexes, kind = "none", list_tbl = NULL, opcs_rule = "exact", base = NULL)
  list(name = name, make = make, indexes = indexes, kind = kind, list_tbl = list_tbl, opcs_rule = opcs_rule, base = base)

specs <- list()

# Diabetes cohort, ethnicity, creatinine
specs <- c(specs, list(
  spec("raw_qof_diabetes_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$qof_diabetes, by = "medcodeid"),
       c("patid", "obsdate", "qof_diabetes_cat"), "gp", "qof_diabetes"),
  spec("raw_diabetes_insipidus_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$diabetes_insipidus, by = "medcodeid"),
       c("patid", "obsdate"), "gp", "diabetes_insipidus"),
  spec("raw_diabetes_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$all_diabetes, by = "medcodeid"),
       c("patid", "obsdate", "all_diabetes_cat"), "gp", "all_diabetes"),
  spec("raw_hba1c_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$hba1c, by = "medcodeid"),
       raw_indexes$hba1c, "gp", "hba1c"),
  spec("raw_oha_prodcodes", function(x) x$cprd$tables$drugIssue %>% inner_join(x$cprd$tables$ohaLookup, by = "prodcodeid"),
       c("patid", "issuedate")),
  spec("raw_insulin_prodcodes", function(x) x$cprd$tables$drugIssue %>% inner_join(x$codes$insulin, by = "prodcodeid"),
       c("patid", "issuedate"), "prod", "insulin"),
  spec("raw_gp_ethnicity", function(x) x$cprd$tables$observation %>% inner_join(x$codes$ethnicity_5cat, by = "medcodeid") %>% select(patid, obsdate, medcodeid),
       c("patid", "obsdate", "medcodeid"), "gp", "ethnicity_5cat"),
  spec("raw_creatinine_blood_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$creatinine_blood, by = "medcodeid"),
       raw_indexes$biomarker, "gp", "creatinine_blood")
))

# Biomarkers (acr_from_separate has no codelist of its own)
for (b in unique(unlist(lapply(cohorts, function(co) setdiff(items_for(co, "biomarkers"), c("acr_from_separate")))))) {
  local({
    bb <- b
    specs[[length(specs) + 1]] <<- spec(paste0("raw_", bb, "_medcodes"),
      function(x) x$cprd$tables$observation %>% inner_join(x$codes[[bb]], by = "medcodeid"),
      raw_indexes$biomarker, "gp", bb)
  })
}

# Smoking and alcohol codes
## Smoking: codes must be in both the smoking and qrisk2_smoking lists
#codes$smoking %>% count()          #198
#codes$qrisk2_smoking %>% count()   #198
#codes$smoking %>% inner_join(codes$qrisk2_smoking, by="medcodeid") %>% count()  #198
specs <- c(specs, list(
  spec("raw_smoking_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$smoking, by = "medcodeid") %>% inner_join(x$codes$qrisk2_smoking, by = "medcodeid"),
       raw_indexes$gp, "gp", "smoking"),
  spec("raw_alcohol_medcodes", function(x) x$cprd$tables$observation %>% inner_join(x$codes$alcohol, by = "medcodeid"),
       raw_indexes$gp, "gp", "alcohol")
))

# OPCS4 rule per item: the rule of the cohorts that use it (prefix LIKE code% for MM-only items, exact otherwise)
# An item used by cohorts with different rules is built with the exact rule and listed in opcs_mixed (one table name only)
comorb_src <- list(); opcs_users <- list()
for (co in cohorts) for (i in items_for(co, "comorbidities")) {
  comorb_src[[i]] <- union(comorb_src[[i]], sources_of(i, codes))
  if ("opcs4" %in% sources_of(i, codes)) opcs_users[[i]] <- union(opcs_users[[i]], opcs_match[[co]])
}
opcs_rule_of <- function(i) if (length(opcs_users[[i]]) == 1) opcs_users[[i]] else "exact"
opcs_mixed <- names(opcs_users)[vapply(opcs_users, length, 1L) > 1]

# Comorbidity code tables: one per item and source used by any cohort
base_items <- setdiff(names(comorb_src), names(derived_codes))
for (i in base_items) for (s in comorb_src[[i]]) {
  local({
    ii <- i; ss <- s; sh <- short_of(ii); rl <- opcs_rule_of(ii)
    specs[[length(specs) + 1]] <<- switch(ss,
      gp = spec(paste0("raw_", sh, "_medcodes"), function(x) pull_codes(x$cprd, x$codes, ii, "gp"),
                raw_indexes$gp, "gp", ii),
      icd10 = spec(paste0("raw_", sh, "_icd10"), function(x) pull_codes(x$cprd, x$codes, ii, "icd10"),
                   raw_indexes$icd10, "icd10", paste0("icd10_", ii)),
      opcs4 = spec(paste0("raw_", sh, "_opcs4"), function(x) pull_codes(x$cprd, x$codes, ii, "opcs4", rl),
                   raw_indexes$opcs4, "opcs4", paste0("opcs4_", ii), opcs_rule = rl))
  })
}

# eFI deficits (medcodes): codes come from the codelist with the long name, the table name is the short one
for (d in master$efi) {
  local({
    dl <- d; dd <- short_of(d)
    specs[[length(specs) + 1]] <<- spec(paste0("raw_", dd, "_medcodes"),
      function(x) x$cprd$tables$observation %>% inner_join(x$codes[[dl]], by = "medcodeid"),
      raw_indexes$gp, "gp", dl)
  })
}

# Medications (prodcodes; the table keeps only patid and date, so there is no code column to check)
for (m in unique(unlist(lapply(cohorts, function(co) items_for(co, "meds"))))) {
  local({
    mm <- m
    specs[[length(specs) + 1]] <<- spec(paste0("raw_", mm, "_prodcodes"),
      function(x) x$cprd$tables$drugIssue %>% inner_join(x$codes[[mm]], by = "prodcodeid") %>% select(patid, date = issuedate),
      raw_indexes$prodcodes)
  })
}

# CKD5 code tables used by the CKD stage algorithm: codelist ckd5_code (duplicates of the comorbidity loop are dropped below)
specs <- c(specs, list(
  spec("raw_ckd5_code_medcodes", function(x) pull_codes(x$cprd, x$codes, "ckd5_code", "gp"), raw_indexes$gp, "gp", "ckd5_code"),
  spec("raw_ckd5_code_icd10", function(x) pull_codes(x$cprd, x$codes, "ckd5_code", "icd10"), raw_indexes$icd10, "icd10", "icd10_ckd5_code"),
  spec("raw_ckd5_code_opcs4", function(x) pull_codes(x$cprd, x$codes, "ckd5_code", "opcs4", opcs_rule_of("ckd5_code")), raw_indexes$opcs4, "opcs4", "opcs4_ckd5_code",
       opcs_rule = opcs_rule_of("ckd5_code"))
))
specs <- specs[!duplicated(vapply(specs, function(s) s$name, ""))]

# Items made from another item's raw table (derived_codes); read the base in all_patid, or the c_ base when the base is flagged
derived_specs <- lapply(names(derived_codes), function(n) {
  local({
    nn <- n; dc <- derived_codes[[n]]
    suffix <- if (dc$source == "icd10") "_icd10" else "_medcodes"
    raw_in <- paste0("raw_", short_of(dc$from), suffix)
    spec(paste0("raw_", short_of(nn), suffix),
         function(x) derive_codes(if (raw_in %in% x$flagged) an(x$cprd, "all_patid")$cached2(raw_in) else an(x$cprd, "all_patid", raw = TRUE)$cached2(raw_in), dc),
         if (dc$source == "icd10") raw_indexes$icd10 else raw_indexes$gp, base = raw_in)
  })
})


############################################################################################

# Open / adopt / build one raw table, then check its distinct codes against the codelist
do_raw <- function(s, ctx) {
  an_r <- an(ctx$cprd, "all_patid", raw = TRUE)
  out <- data.frame(table = s$name, status = NA_character_, n_raw = NA_real_, n_list = NA_real_, raw_not_in_list = NA_real_,
                    list_not_in_raw = NA_real_, added_code_rows = NA_real_, index_differs = FALSE, opcs_rule_seen = NA_character_,
                    flagged = FALSE, stringsAsFactors = FALSE)
  bare <- s$name
  raw <- NULL
  if (paste0(raw_pre, bare) %in% existing) {
    raw <- tryCatch(an_r$cached2(bare), error = function(e) NULL)
    out$status <- "opened"
    if (is.null(raw) && fresh_raw) out$status <- "open-failed (fresh_raw: not adopted)"
    if (is.null(raw) && !fresh_raw) {
      act <- actual_indexes(bare)
      spec_idx <- as.list(s$indexes)
      out$index_differs <- length(act) > 0 && !identical(idx_key(act), idx_key(spec_idx))
      raw <- tryCatch({ out$status <- "adopted"
                        an_r$cached2(s$make(ctx), bare, indexes = if (length(act)) act else spec_idx, engine = engine_of(bare), adopt = TRUE) },
                      error = function(e) { out$status <<- paste("adopt-failed:", conditionMessage(e)); NULL })
    }
  } else {
    raw <- tryCatch({ out$status <- "built"; an_r$cached2(s$make(ctx), bare, indexes = as.list(s$indexes), engine = "MyISAM") },
                    error = function(e) { out$status <<- paste("build-failed:", conditionMessage(e)); NULL })
  }
  if (is.null(raw) || s$kind == "none" || !check_raw_codes) return(out)

  cols <- colnames(raw)
  raw_col <- switch(s$kind, gp = "medcodeid", prod = "prodcodeid", icd10 = "icd10", opcs4 = if ("opcs4" %in% cols) "opcs4" else "OPCS")
  list_col <- switch(s$kind, gp = "medcodeid", prod = "prodcodeid", icd10 = "icd10", opcs4 = "opcs4")
  if (s$kind == "opcs4") out$opcs_rule_seen <- if ("opcs4" %in% cols) "prefix" else "exact"
  lst <- ctx$codes[[s$list_tbl]]
  r <- raw %>% distinct(!!sym(raw_col))
  l <- lst %>% distinct(!!sym(list_col))
  out$n_raw <- r %>% count() %>% pull(n)
  out$n_list <- l %>% count() %>% pull(n)
  out$raw_not_in_list <- r %>% anti_join(l, by = setNames(list_col, raw_col)) %>% count() %>% pull(n)
  missing <- l %>% anti_join(r, by = setNames(raw_col, list_col))
  out$list_not_in_raw <- missing %>% count() %>% pull(n)

  # codes added to the list since the pull: count source rows that exist for them (0 for a table built in this run from the current list)
  if (out$list_not_in_raw > 0 && !grepl("^built", out$status)) {
    # gp / prod: the missing codes (codelist only) are read first and looked up through the code index of the source table
    in_codes <- function(col) {
      v <- missing %>% transmute(code = as.character(!!sym(col))) %>% pull(code)
      if (all(grepl("^[0-9]+$", v))) sql(paste0(col, " IN (", paste(v, collapse = ","), ")")) else NULL
    }
    src <- switch(s$kind,
      gp = { w <- in_codes("medcodeid"); if (is.null(w)) ctx$cprd$tables$observation %>% semi_join(missing, by = "medcodeid") else ctx$cprd$tables$observation %>% filter(!!w) },
      prod = { w <- in_codes("prodcodeid"); if (is.null(w)) ctx$cprd$tables$drugIssue %>% semi_join(missing, by = "prodcodeid") else ctx$cprd$tables$drugIssue %>% filter(!!w) },
      icd10 = NULL,
      opcs4 = if (s$opcs_rule == "prefix") NULL else ctx$cprd$tables$hesProceduresEpi %>% semi_join(missing, by = c("OPCS" = "opcs4")))
    # icd10 / opcs4 prefix: same count as joining on LIKE CONCAT(code_match,'%'), one indexed LIKE per pattern (each pattern counted as often as it occurs)
    if (is.null(src)) {
      tb <- if (s$kind == "icd10") ctx$cprd$tables$hesDiagnosisEpi else ctx$cprd$tables$hesProceduresEpi
      col <- if (s$kind == "icd10") "ICD" else "OPCS"
      pats <- code_variants(missing, s$kind) %>% pull(code_match)
      stopifnot(all(grepl("^[A-Z0-9.]+$", pats)))
      up <- unique(pats)
      n_per <- vapply(up, function(m) as.numeric(tb %>% filter(!!sql(paste0(col, " LIKE '", m, "%'"))) %>% count() %>% pull(n)), 0)
      out$added_code_rows <- sum(n_per[match(pats, up)])
    } else out$added_code_rows <- src %>% count() %>% pull(n)
  } else out$added_code_rows <- 0
  out$flagged <- out$raw_not_in_list > 0 || out$added_code_rows > 0 || (s$kind == "opcs4" && out$opcs_rule_seen != s$opcs_rule)
  if (out$flagged) out$status <- paste0(out$status, ", flagged")
  out
}

res <- run_items(specs, do_raw, ctx = con, n_workers = n_workers, label = "raw")
report <- do.call(rbind, res)
flagged_names <- report$table[report$flagged]

# Derived tables: a flagged base gives a re-pull from the c_ base; otherwise opened / adopted like the others
ctx2 <- c(con, list(flagged = flagged_names))
derived_flagged <- derived_specs[vapply(derived_specs, function(s) s$base %in% flagged_names, TRUE)]
derived_normal <- derived_specs[!vapply(derived_specs, function(s) s$base %in% flagged_names, TRUE)]
res_d <- run_items(derived_normal, do_raw, ctx = ctx2, n_workers = n_workers, label = "raw derived",
                   ctx_fun = function() c(connect(), list(flagged = flagged_names)))
report <- rbind(report, do.call(rbind, res_d))
if (length(derived_flagged)) report <- rbind(report, data.frame(table = vapply(derived_flagged, function(s) s$name, ""), status = "flagged (base flagged)",
                                                                  n_raw = NA, n_list = NA, raw_not_in_list = NA, list_not_in_raw = NA, added_code_rows = NA,
                                                                  index_differs = FALSE, opcs_rule_seen = NA, flagged = TRUE, stringsAsFactors = FALSE))
rownames(report) <- NULL

# Re-pull flagged tables under the stage prefix
repull <- function(s, ctx) {
  # stage "" or fresh_raw: the re-pull replaces the raw table itself, so force the rebuild
  an(ctx$cprd, "all_patid")$cached2(s$make(ctx), s$name, indexes = as.list(s$indexes), engine = "MyISAM", recompute = !nzchar(stage) || fresh_raw)
  invisible(s$name)
}
all_specs <- c(specs, derived_specs)
flag_all <- report$table[report$flagged]
flag_base <- all_specs[vapply(all_specs, function(s) s$name %in% flag_all && is.null(s$base), TRUE)]
if (length(flag_base)) run_items(flag_base, repull, ctx = ctx2, n_workers = n_workers, label = "re-pull")
flag_der <- all_specs[vapply(all_specs, function(s) s$name %in% flag_all && !is.null(s$base), TRUE)]
if (length(flag_der)) run_items(flag_der, repull, ctx = ctx2, n_workers = n_workers, label = "re-pull derived",
                                ctx_fun = function() c(connect(), list(flagged = flagged_names)))

# Lists to read: flagged, adopted with indexes that differ from the spec (not flagged), failures, OPCS4 rule per table
cat("\nFlagged (re-pulled under the stage prefix):\n"); print(report[report$flagged, c("table", "raw_not_in_list", "list_not_in_raw", "added_code_rows")], row.names = FALSE)
cat("\nAdopted with indexes that differ from the spec:\n"); print(report[report$index_differs, c("table", "status")], row.names = FALSE)
cat("\nFailures:\n"); print(report[grepl("failed", report$status), c("table", "status")], row.names = FALSE)
cat("\nOPCS4 tables (rule seen on the server vs rule in the config):\n")
opcs_tab <- data.frame(table = report$table[!is.na(report$opcs_rule_seen)], seen = report$opcs_rule_seen[!is.na(report$opcs_rule_seen)])
print(opcs_tab, row.names = FALSE)
cat("\nItems used by cohorts with different OPCS4 rules (one table name only):", paste(opcs_mixed, collapse = ", "), "\n")

# Existing comorbidity raw tables whose source is no longer in sources_of() for the item (listed only; kept, other analyses may read them)
stale <- do.call(rbind, lapply(setdiff(names(comorb_src), names(derived_codes)), function(i) {
  sh <- short_of(i)
  have <- c(gp = paste0(raw_pre, "raw_", sh, "_medcodes"), icd10 = paste0(raw_pre, "raw_", sh, "_icd10"), opcs4 = paste0(raw_pre, "raw_", sh, "_opcs4"))
  s <- setdiff(names(have)[have %in% existing], sources_of(i, codes))
  if (length(s)) data.frame(item = i, source = s, table = unname(have[s]), stringsAsFactors = FALSE)
}))
cat("\nExisting raw tables no longer read here (their source is no longer in the codelists; kept):\n"); print(stale, row.names = FALSE)
