
# Shared functions (source after 00_config.R)
# Expressions are copied from the archived scripts (ifelse stays ifelse, pmin(..., na.rm=TRUE) with the same NA replacements)
# because the SQL translation of NULLs differs. All functions return lazy tables; scripts cache them with analysis$cached2()

library(tidyverse)
library(rlang)

`%||%` <- function(x, y) if (is.null(x)) y else x


############################################################################################

# Names, connection, loops

# Analysis for an analysis prefix: stage prefix added unless raw = TRUE (raw tables keep their name; with fresh_raw they get the stage prefix too)
an <- function(cprd, prefix, raw = FALSE) cprd$analysis(if (raw && !fresh_raw) prefix else paste0(stage, prefix))

# Short name used in table names
short_of <- function(x) ifelse(x %in% names(short_map), short_map[x], x)

# New connection and codelists (each parallel worker calls this)
connect <- function() {
  cprd <- aurum::CPRDData$new(cprdEnv = cprd_env, cprdConf = cprd_conf)
  codes <- cprd$codesets()$getAllCodeSetVersion(v = codelist_version)
  hes_end <- as.Date(cprd$tables$patidsWithLinkage %>% summarise(d = max(hes_end_date, na.rm = TRUE)) %>% pull(d))
  list(cprd = cprd, codes = codes, hes_end = hes_end)
}

# Items of one kind for a cohort: the archived script's list if use_archived_lists, the master list otherwise
items_for <- function(cohort, kind) if (use_archived_lists) parity[[cohort]][[kind]] else master[[kind]]

# Biomarkers in the closest-value loop for a cohort (order as the archived scripts; HbA1c last; no height)
closest_biomarkers <- function(cohort) {
  b <- items_for(cohort, "biomarkers")
  if (cohort %in% c("prev", "mm")) b <- c("acr_from_separate", setdiff(c("egfr", b), c("albumin_urine", "creatinine_urine")))
  else b <- c("egfr", b)
  c(setdiff(b, "height"), "hba1c")
}

# Run fun(item, ctx) over items; n_workers = 1 runs in this session with ctx, more start workers that open their own connection
# One progress line per item
run_items <- function(items, fun, ctx = NULL, n_workers = 1, label = "item", ctx_fun = connect) {
  if (!length(items)) return(invisible(list()))
  nm <- function(it) if (is.list(it)) c(it$name, it$stub, "")[1] else as.character(it)
  progressr::with_progress({
    p <- progressr::progressor(along = items)
    if (n_workers <= 1) {
      res <- lapply(items, function(it) { p(message = paste0(label, " ", nm(it))); fun(it, ctx) })
    } else {
      future::plan(future::multisession, workers = n_workers)
      on.exit(future::plan(future::sequential), add = TRUE)
      res <- future.apply::future_lapply(items, function(it) {
        p(message = paste0(label, " ", nm(it)))
        # connection kept per worker in an attached environment (future clears the global environment after each item)
        if (!"cprd_ctx" %in% search()) attach(new.env(), name = "cprd_ctx")
        e <- as.environment("cprd_ctx")
        key <- paste0(".cprd_ctx_", label)
        if (is.null(get0(key, envir = e, inherits = FALSE))) assign(key, ctx_fun(), envir = e)
        r <- fun(it, get(key, envir = e))
        message(format(Sys.time(), "%H:%M:%S"), " ", label, " done: ", nm(it))
        r
      }, future.seed = NULL, future.chunk.size = 1)   # one item at a time: a free worker takes the next item
    }
  })
  invisible(setNames(res, vapply(items, nm, "")))
}

# Raw table handle (never builds): the re-pulled table under the stage prefix if there is one (flagged in 01_raw_pulls.R),
# else the raw table in handle mode
raw_handle <- function(cprd, name) {
  a <- an(cprd, "all_patid")
  if (a$tableExists(paste0(a$name, "_", name), a$.analysisDb)) a$cached2(name) else an(cprd, "all_patid", raw = TRUE)$cached2(name)
}

# Every table name the config can produce, with the stage prefix; stops if one is over 64 characters
check_names <- function(extra = NULL) {
  coms <- unique(unlist(c(master$comorbidities, names(derived_codes))))
  over <- list(biomarkers = master$biomarkers, biomarkers_clean = c("egfr", "hba1c", "acr_from_separate", master$biomarkers),
               comorbid_short = unique(short_of(coms)), efi_short = unique(short_of(master$efi)), meds = master$meds,
               response = master$response, death_stubs = c(vapply(death_causes, function(x) x$stub, ""), "any_cancer", "cancer"))
  out <- do.call(rbind, lapply(name_patterns, function(p) {
    x <- over[[p$over]]
    data.frame(table = paste0(stage, p$prefix, "_", vapply(x, function(xi) gsub("{x}", xi, p$pattern, fixed = TRUE), "")), stringsAsFactors = FALSE)
  }))
  out <- rbind(out, data.frame(table = extra, stringsAsFactors = FALSE))
  out$n_table <- nchar(out$table)
  if (any(out$n_table > 64)) stop("table name over 64 characters: ", paste(out$table[out$n_table > 64], collapse = ", "), call. = FALSE)
  out
}

# Code sources of an item from the codelists on the server: gp (medcode list), icd10 (not for no_icd10 items), opcs4
# Derived items take the source in derived_codes; no codelist of any type gives character(0)
sources_of <- function(i, codes) {
  if (i %in% names(derived_codes)) return(derived_codes[[i]]$source)
  as.character(c(if (i %in% names(codes)) "gp",
    if (paste0("icd10_", i) %in% names(codes) && !(i %in% no_icd10)) "icd10",
    if (paste0("opcs4_", i) %in% names(codes)) "opcs4"))
}

# Prints the sources found per comorbidity item used by any cohort and the cohorts using it, then the items with no codelist
# Every codelist the code reads is checked: comorbidities (sources_of), biomarker / med / eFI lists, fixed_codelists (config)
# A missing codelist gives a warning for the item (it cannot be made); never stops
report_sources <- function(codes) {
  users <- function(kind) {
    it <- unique(unlist(lapply(cohorts, items_for, kind)))
    data.frame(item = it, cohorts = unname(vapply(it, function(i) paste(cohorts[vapply(cohorts, function(co) i %in% items_for(co, kind), TRUE)], collapse = ","), "")),
               stringsAsFactors = FALSE)
  }
  out <- users("comorbidities")
  out$sources <- unname(vapply(out$item, function(i) paste(sources_of(i, codes), collapse = ","), ""))
  out <- out[, c("item", "sources", "cohorts")]
  cat("
Code sources per comorbidity item (codelists on the server):
"); print(out, row.names = FALSE)
  cat("
Items with no codelist of any type:", paste(out$item[out$sources == ""], collapse = ", "), "
")

  single <- rbind(data.frame(kind = "fixed list", item = fixed_codelists, cohorts = "all", stringsAsFactors = FALSE),
                  do.call(rbind, lapply(c(biomarker = "biomarkers", med = "meds", efi = "efi"), function(k) {
                    u <- users(k); u <- u[u$item != "acr_from_separate", ]
                    if (nrow(u)) cbind(kind = names(which(c(biomarker = "biomarkers", med = "meds", efi = "efi") == k)), u, stringsAsFactors = FALSE)
                  })))
  single <- single[!duplicated(single$item), ]
  single <- single[!(single$item %in% names(codes)), ]
  cat("
Single codelists (biomarkers, meds, eFI, fixed lists) not on the server:", paste(single$item, collapse = ", "), "
")

  no_src <- out[out$sources == "", ]
  miss <- rbind(data.frame(kind = rep("comorbidity", nrow(no_src)), item = no_src$item, cohorts = no_src$cohorts, stringsAsFactors = FALSE), single)
  for (r in seq_len(nrow(miss)))
    warning("no codelist on the server for ", miss$item[r], " (", miss$kind[r], "; used by ", miss$cohorts[r], "): this variable cannot be made", call. = FALSE)
  invisible(out)
}


############################################################################################

# Raw pulls and cleaning

# Codelist with a match column: the code in the data's format (ICD10 dotted after the 3rd character, OPCS4 undotted); join with LIKE CONCAT(code_match,'%')
# ICD10: dots removed, a trailing X (4th character) removed, then the dotted and the undotted form (E145 -> E14.5, E145; F88X -> F88). The list column is kept
code_variants <- function(lst, type) {
  if (type == "icd10") {
    base <- dbplyr::sql(sprintf("CASE WHEN LENGTH(UPPER(TRIM(REPLACE(%1$s,'.',''))))=4 AND RIGHT(UPPER(TRIM(REPLACE(%1$s,'.',''))),1)='X' THEN LEFT(UPPER(TRIM(REPLACE(%1$s,'.',''))),3) ELSE UPPER(TRIM(REPLACE(%1$s,'.',''))) END", type))
    v1 <- lst %>% mutate(code_match = !!base)
    v2 <- v1 %>% filter(dbplyr::sql("LENGTH(code_match)>3")) %>% mutate(code_match = dbplyr::sql("CONCAT(LEFT(code_match,3),'.',SUBSTR(code_match,4))"))
    union(v1, v2)
  } else lst %>% mutate(code_match = dbplyr::sql(sprintf("UPPER(TRIM(REPLACE(%s,'.','')))", type)))
}

# Raw code table: source gp / icd10 / opcs4 for a codelist name (hesDiagnosisEpi / hesProceduresEpi joined as the archived scripts)
pull_codes <- function(cprd, codes, name, source, opcs_match = "exact") {
  if (source == "gp") {
    cprd$tables$observation %>% inner_join(codes[[name]], by = "medcodeid")
  } else if (source == "icd10") {
    cprd$tables$hesDiagnosisEpi %>% inner_join(code_variants(codes[[paste0("icd10_", name)]], "icd10"), sql_on = "LHS.ICD LIKE CONCAT(code_match,'%')") %>% select(-code_match)
  } else if (opcs_match == "prefix") {
    cprd$tables$hesProceduresEpi %>% inner_join(code_variants(codes[[paste0("opcs4_", name)]], "opcs4"), sql_on = "LHS.OPCS LIKE CONCAT(code_match,'%')") %>% select(-code_match)
  } else {
    cprd$tables$hesProceduresEpi %>% inner_join(codes[[paste0("opcs4_", name)]], by = c("OPCS" = "opcs4"))
  }
}

# Items made from another item's raw table (config derived_codes): primary_*_icd10, frailty by severity, fh_diabetes positive / negative
derive_codes <- function(raw, spec) raw %>% filter(!!parse_expr(spec$filter))

# Raw code tables (named list gp / icd10 / opcs4, only those in sources) -> one clean table: patid, date, source, code
# Valid dates only: date >= min_dob, GP <= gp_end_date, HES <= hes_end
clean_codes <- function(raw, sources, valid, hes_end) {
  parts <- list()
  if ("gp" %in% sources) parts$gp <- raw$gp %>% select(patid, date = obsdate, code = medcodeid) %>% mutate(source = "gp")
  if ("icd10" %in% sources) parts$icd10 <- raw$icd10 %>% select(patid, date = epistart, code = ICD) %>% mutate(source = "hes")
  if ("opcs4" %in% sources) parts$opcs4 <- raw$opcs4 %>% select(patid, date = evdate, code = OPCS) %>% mutate(source = "hes")
  all_codes <- Reduce(union_all, parts)
  all_codes %>%
    inner_join(valid, by = "patid") %>%
    filter(date >= min_dob & ((source == "gp" & date <= gp_end_date) | (source == "hes" & date <= !!hes_end))) %>%
    select(patid, date, source, code)
}

# Dated events with valid dates only (eFI deficits: date + code; prescriptions: date only)
clean_events <- function(raw, valid, date_col = "obsdate", code_col = NULL) {
  d <- if (is.null(code_col)) raw %>% select(patid, date = !!sym(date_col)) else raw %>% select(patid, date = !!sym(date_col), code = !!sym(code_col))
  d %>%
    inner_join(valid, by = "patid") %>%
    filter(date >= min_dob & date <= gp_end_date) %>%
    select(patid, date, any_of("code"))
}

# Clean one biomarker (MM 02:87-146 rules; HbA1c as all_diabetes_cohort.R:161-172): value and unit limits, same-day mean, valid dates
clean_biomarker <- function(raw, b, valid, rules = biomarker_rules) {
  rule <- if (b %in% names(rules)) rules[[b]] else "standard"
  # Eosinophils only: remove values >20
  # Haematocrit only: convert all to proportion by dividing those >1 by 100
  # Haemoglobin only: convert all to g/L (some in g/dL) by multiplying values <30 by 10
  # HbA1c only: remove before 1990, and convert all values to mmol/mol (assume in % and convert if <=20: https://github.com/Exeter-Diabetes/CPRD-Codelists#hba1c)
  if (rule == "eosinophils") {
    raw_data <- raw %>% mutate(testvalue = ifelse(testvalue > 20, NA, testvalue)) %>% filter(!is.na(testvalue))
  } else if (rule == "haematocrit") {
    raw_data <- raw %>% mutate(testvalue = ifelse(testvalue > 1, testvalue/100, testvalue))
  } else if (rule == "haemoglobin") {
    raw_data <- raw %>% mutate(testvalue = ifelse(testvalue < 30, testvalue*10, testvalue))
  } else if (rule == "hba1c") {
    raw_data <- raw %>% filter(year(obsdate) >= 1990) %>% mutate(testvalue = ifelse(testvalue <= 20, ((testvalue - 2.152)/0.09148), testvalue))
  } else {
    raw_data <- raw
  }

  # Urine albumin and creatinine: can't determine acceptable value limits as huge range in urine depending on how concentrated it is
  # Similarly, can't keep those with missing unit codes as might be mg/g (albumin) or mmol/umol (creatinine) and can't tell from value
  # Urine albumin: 66% of readings have unit code 183=mg/L; keep these. Remainder are missing or <1%
  # Urine creatinine: 85% of readings have unit codes 218=mmol/L and 8% 285=umol/L; keep these and convert umol/L to mmol/L. Rest are missing or <1%
  # Combine to get ACR and then clean values (clean_acr_separate)
  if (rule == "eosinophils") {
    data <- raw_data
  } else if (rule == "albumin_urine") {
    data <- raw_data %>% filter(numunitid == 183)
  } else if (rule == "creatinine_urine") {
    data <- raw_data %>% filter(numunitid == 218 | numunitid == 285) %>% mutate(testvalue = ifelse(numunitid == 285, testvalue/1000, testvalue))
  } else {
    data <- raw_data %>% EHRBiomarkr::clean_biomarker_values(testvalue, b) %>% EHRBiomarkr::clean_biomarker_units(numunitid, b)
  }

  data %>%
    group_by(patid, obsdate) %>%
    summarise(testvalue = mean(testvalue, na.rm = TRUE)) %>%
    ungroup() %>%
    inner_join(valid, by = "patid") %>%
    filter(obsdate >= min_dob & obsdate <= gp_end_date) %>%
    select(patid, date = obsdate, testvalue)
}

# ACR from separate urine albumin and creatinine measured on the same day (MM 02:205-211)
clean_acr_separate <- function(albumin, creatinine) {
  albumin %>%
    inner_join((creatinine %>% select(patid, creat_date = date, creat_value = testvalue)), by = "patid") %>%
    filter(date == creat_date) %>%
    mutate(new_testvalue = testvalue/creat_value) %>%
    select(patid, date, testvalue = new_testvalue) %>%
    EHRBiomarkr::clean_biomarker_values(testvalue, "acr")
}


############################################################################################

# Closest value: one function, one config entry per variant (cv_entries in 00_config.R)

# MySQL date_add with a column interval
sql_date_add <- function(date_col, n) dbplyr::sql(sprintf("date_add(%s, interval %s day)", date_col, n))

cv_names <- function(e, b) {
  o <- if (!is.null(b) && !is.null(e$out_for[[b]])) e$out_for[[b]] else e$out
  if (!is.null(b)) o <- gsub("{b}", b, o, fixed = TRUE)
  as.list(o)
}

# clean = patid, date, testvalue; idx = table with patid, the entry's keys and index column (or one Date for all patients)
# entry = one cv_entries element; b = biomarker name for the output names; extra = table some entries join (see config)
closest_value <- function(clean, idx, entry, b = NULL, extra = NULL) {
  e <- entry
  if (identical(e$form, "bmi_fill")) return(bmi_fill_pick(clean, idx))
  keys <- e$keys; ix <- e$index_col; dn <- e$diff
  nm <- cv_names(e, b)

  if (inherits(idx, "Date")) {
    d <- clean %>% mutate(!!dn := datediff(date, !!idx))
  } else {
    d <- clean %>% inner_join(idx, by = "patid") %>% mutate(!!dn := datediff(date, !!sym(ix)))
  }
  if (!is.null(e$prepare)) d <- e$prepare(d, extra)

  if (e$window == "fixed") {
    d <- d %>% filter(!!sym(dn) <= !!e$upper & !!sym(dn) >= !!e$lower)
  } else {
    mn <- paste0("minvaliddate", e$tag); xn <- paste0("maxtime", e$tag); ln <- paste0("lastvaliddate", e$tag)
    terms <- c(sprintf("ifelse(is.na(timetoaddrem_class), %s, timetoaddrem_class)", e$cap),
               sprintf("ifelse(is.na(timetochange_class), %s, timetochange_class+91)", e$cap),
               gsub("CAP", e$cap, e$extra_terms, fixed = TRUE), as.character(e$cap))
    # pmin gets translated to SQL LEAST which doesn't like missing values (missing times are replaced by the cap above)
    maxtime <- parse_expr(sprintf("pmin(%s, na.rm=TRUE)", paste(terms, collapse = ", ")))
    d <- d %>%
      mutate(!!mn := !!sql_date_add(ix, e$min_days),
             !!xn := !!maxtime,
             !!ln := if_else(!!sym(xn) < !!e$cut, NA, !!sql_date_add(ix, xn))) %>%
      filter(date >= !!sym(mn) & date <= !!sym(ln))
  }

  if (e$target == 0) {
    d <- d %>% mutate(absdiff = abs(!!sym(dn)), na_value = is.na(testvalue))
  } else {
    d <- d %>% mutate(absdiff = abs(!!e$target - !!sym(dn)), na_value = is.na(testvalue))
  }

  # Closest value: if several values are equally close, the first when ordered by value (highest for eGFR) then the date difference (tie_diff)
  # Rows with missing values are ordered after those with values, but rows with missing values still count for the closest time (no value if all rows at that time are missing)
  ord <- c("absdiff", "na_value", if (!is.null(b) && b %in% e$desc_for) "desc(testvalue)" else "testvalue", if (e$tie_diff) dn)
  d <- d %>% group_by(!!!syms(keys)) %>% dbplyr::window_order(!!!parse_exprs(ord)) %>% filter(row_number() == 1)
  if (e$drop_null) d <- d %>% filter(!is.na(testvalue))
  d <- d %>%
    ungroup() %>%
    rename(!!nm$value := testvalue, !!nm$date := date, !!nm$diff := !!sym(dn))

  if (!is.null(e$mid)) d <- e$mid(d, extra)
  if (!is.null(e$derive)) d <- e$derive(d)
  sel <- if (is.null(e$select)) c(keys, unname(unlist(nm[c("value", "date", "diff")]))) else e$select(nm)
  d <- d %>% select(all_of(sel))
  if (!is.null(e$tail)) d <- e$tail(d, extra)
  d
}

# BMI fallback (ad_bmi_fill, 3y_bmi_fill; at_diag_baseline_biomarkers.R:456-478): 1 year after index first, else up to 5 years before
# Same priority and distance means the same date, and clean_biomarker() averages same-day readings, so there are no ties
bmi_fill_pick <- function(clean, idx) {
  clean %>%
    inner_join(idx, by = "patid") %>%
    mutate(
      date_diff = datediff(date, index_date),
      priority = case_when(
        date_diff >= 0   & date_diff <= !!win$bmi_fill_after     ~ 1L,  # within 1 year after index
        date_diff <  0   & date_diff >= !!(-win$bmi_fill_before) ~ 2L,  # within 5 years before index
        TRUE                                                     ~ 3L
      ),
      abs_date_diff = abs(date_diff)
    ) %>%
    # keep only within 1y post or 5y pre
    filter(priority < 3L) %>%
    group_by(patid) %>%
    slice_min(order_by = priority, with_ties = TRUE) %>%
    slice_min(order_by = abs_date_diff, n = 1, with_ties = FALSE) %>%
    ungroup() %>%
    rename(
      bmi_best      = testvalue,
      bmi_best_date = date
    ) %>%
    select(patid, bmi_best, bmi_best_date)
}

# prebmi filled from bmi_fill only where it is NULL (at_diag_baseline_biomarkers.R:480-484)
fill_prebmi <- function(baseline, fill) {
  baseline %>%
    left_join(fill, by = "patid") %>%
    mutate(prebmi = if_else(is.na(prebmi), bmi_best, prebmi))
}

# Height: mean of all values at or after the index date (at_diag_baseline_biomarkers.R:414-418, MM 02:363-371)
mean_after <- function(clean, idx, keys = "patid", index_col = "index_date", after = 0, diff = "datediff") {
  d <- if (inherits(idx, "Date")) clean %>% mutate(!!diff := datediff(date, !!idx))
       else clean %>% inner_join(idx, by = "patid") %>% mutate(!!diff := datediff(date, !!sym(index_col)))
  d %>%
    filter(!!sym(diff) >= !!after) %>%
    group_by(!!!syms(keys)) %>%
    summarise(height = mean(testvalue, na.rm = TRUE)) %>%
    ungroup()
}


############################################################################################

# Code events relative to the index date

# Events joined with the index table; keeps date <= index + upper (default win$pre_index = 0: date <= index) and, if given, datediff >= lower
# idx = table with patid, keys and the index column, or one Date for all patients
pre_index <- function(ev, idx, keys = "patid", lower = NULL, upper = win$pre_index, index_col = "index_date") {
  d <- join_index(ev, idx, keys, index_col)
  ixs <- if (inherits(idx, "Date")) sym("index_date") else sym(index_col)
  d <- if (upper == 0) d %>% filter(date <= !!ixs) else d %>% filter(datediff(date, !!ixs) <= !!upper)
  if (!is.null(lower)) d <- d %>% filter(datediff(date, !!ixs) >= !!lower)
  d
}

# Events after the index date: after = 0 date > index; after = n datediff > n; NULL no filter (at_diag / 3yr medications: earliest ever)
post_index <- function(ev, idx, keys = "patid", after = 0, index_col = "index_date") {
  d <- join_index(ev, idx, keys, index_col)
  ixs <- if (inherits(idx, "Date")) sym("index_date") else sym(index_col)
  if (is.null(after)) d else if (after == 0) d %>% filter(date > !!ixs) else d %>% filter(datediff(date, !!ixs) > !!after)
}

join_index <- function(ev, idx, keys, index_col) {
  if (inherits(idx, "Date")) return(ev %>% mutate(index_date = !!idx))
  ev %>% inner_join(idx %>% select(all_of(unique(c("patid", keys, index_col)))), by = "patid")
}

# Earliest and latest pre-index date, flag, first post-index date per key (code_dates(...) = one item, narrow output)
# out = named vector of output column names (earliest, latest, flag, post; any can be left out), from code_out with {i} filled
# post_after: see post_index
code_dates <- function(ev, idx, keys = "patid", out, index_col = "index_date", post_after = 0) {
  o <- function(k) if (k %in% names(out)) out[[k]] else NULL
  base <- if (inherits(idx, "Date")) stop("code_dates needs an index table", call. = FALSE) else idx %>% select(all_of(keys))
  res <- base
  if (!is.null(o("earliest")) | !is.null(o("latest"))) {
    pre <- pre_index(ev, idx, keys, index_col = index_col) %>% group_by(!!!syms(keys))
    pre <- if (!is.null(o("latest"))) {
      pre %>% summarise(!!o("earliest") := min(date, na.rm = TRUE), !!o("latest") := max(date, na.rm = TRUE)) %>% ungroup()
    } else {
      pre %>% summarise(!!o("earliest") := min(date, na.rm = TRUE), .groups = "drop") %>% ungroup()
    }
    res <- res %>% left_join(pre, by = keys)
    if (!is.null(o("flag"))) res <- res %>% mutate(!!o("flag") := !is.na(!!sym(o("earliest"))))
  }
  if (!is.null(o("post"))) {
    post <- post_index(ev, idx, keys, after = post_after, index_col = index_col) %>%
      group_by(!!!syms(keys)) %>%
      summarise(!!o("post") := min(date, na.rm = TRUE)) %>%
      ungroup()
    res <- res %>% left_join(post, by = keys)
  }
  res
}

# Fill {i} in a code_out template
code_names <- function(template, i) vapply(template, function(x) gsub("{i}", i, x, fixed = TRUE), "")

# Rows on the latest date (rank 1) or the next latest date (rank 2) per key; cols = columns kept with the date
latest_rows <- function(ev, keys = "patid", rank = 1, cols = NULL) {
  d <- ev %>% distinct(!!!syms(keys), date, !!!syms(cols)) %>% group_by(!!!syms(keys))
  if (rank == 2) d <- d %>% filter(date != max(date, na.rm = TRUE))
  d %>% filter(date == max(date, na.rm = TRUE)) %>% ungroup()
}


############################################################################################

# Smoking, alcohol, CKD stage at index, eFI score (base table and columns per cohort)

# cache = NULL or function(x, name) that caches an interim table (names: merge, interim_1 ... interim_5, as the archived scripts)
smoking_status <- function(clean, idx, base, keys = "patid", out_keys = keys, index_col = "index_date",
                           leeway = win$leeway, qrisk2_days = win$qrisk2_smoking, cache = NULL) {
  ca <- function(x, nm) if (is.null(cache)) x else cache(x, nm)
  ix <- sym(index_col)

  pre <- pre_index(clean, idx, keys, upper = leeway, index_col = index_col) %>% ca("merge")

  # Find if ever previously an active smoker
  # summarise, not distinct + mutate: MySQL 8 folds a constant column from a merged subquery and loses the NULLs of the outer join
  smoker_ever <- pre %>%
    filter(smoking_cat == "Active smoker") %>%
    group_by(!!!syms(keys)) %>%
    summarise(smoked_ever_flag = 1L, .groups = "drop")

  # Find most recent code (ignore testvalue)
  # If both non- and ex-smoker, use ex-smoker
  # If conflicting categories (non- and active- / ex- and active-), treat as missing
  # Next recorded code (rank 2): to use for those with conflicting categories on most recent date
  recent <- function(rank, name) {
    pre %>%
      latest_rows(keys, rank, "smoking_cat") %>%
      select(-date) %>%
      mutate(fill = TRUE) %>%
      pivot_wider(id_cols = all_of(keys), names_from = smoking_cat, values_from = fill, values_fill = list(fill = FALSE)) %>%
      mutate(smoking_cat = ifelse(`Active smoker` == 1 & `Non-smoker` == 0 & `Ex-smoker` == 0, "Active smoker",
                                  ifelse(`Active smoker` == 0 & `Ex-smoker` == 1, "Ex-smoker",
                                         ifelse(`Active smoker` == 0 & `Ex-smoker` == 0 & `Non-smoker` == 1, "Non-smoker", NA)))) %>%
      select(all_of(keys), !!name := smoking_cat)
  }
  most_recent_code <- recent(1, "most_recent_code") %>% ca("interim_1")
  next_most_recent_code <- recent(2, "next_most_recent_code") %>% ca("interim_2")

  # Pull together
  smoking_cat <- base %>%
    select(all_of(keys)) %>%
    left_join(smoker_ever, by = keys) %>%
    left_join(most_recent_code, by = keys) %>%
    left_join(next_most_recent_code, by = keys) %>%
    mutate(most_recent_code = coalesce(most_recent_code, next_most_recent_code),
           smoking_cat = ifelse(most_recent_code == "Non-smoker" & !is.na(smoked_ever_flag) & smoked_ever_flag == 1, "Ex-smoker", most_recent_code)) %>%
    select(-c(most_recent_code, next_most_recent_code, smoked_ever_flag)) %>%
    ca("interim_3")

  # QRISK2: codes within 5 years on the most recent date; testvalue used only with a valid unit
  # Only keep codes within 5 years, keep those on most recent date, and convert to QRISK2 categories using testvalues (only use testvalues if valid numunitid)
  qrisk2 <- pre %>%
    filter(datediff(!!ix, date) <= !!qrisk2_days) %>%
    group_by(!!!syms(keys)) %>%
    filter(date == max(date, na.rm = TRUE)) %>%
    ungroup() %>%
    mutate(qrisk2_smoking = ifelse(is.na(testvalue) | qrisk2_smoking_cat == 1 | medcodeid == 1780396011 | (!is.na(numunitid) & numunitid != 39 & numunitid != 118 & numunitid != 247 & numunitid != 98 & numunitid != 120 & numunitid != 237 & numunitid != 478 & numunitid != 1496 & numunitid != 1394 & numunitid != 1202 & numunitid != 38), qrisk2_smoking_cat,
                                   ifelse(testvalue < 10, 2L,
                                          ifelse(testvalue < 20, 3L, 4L)))) %>%
    ca("interim_4")

  # If both non- and ex-smoker, use ex-smoker
  # If conflicting categories (non- and active- / ex- and active-), use minimum
  qrisk2_smoking_cat <- qrisk2 %>%
    mutate(fill = TRUE, qrisk2_smoking_cat = paste0("cat_", qrisk2_smoking)) %>%
    distinct(!!!syms(keys), qrisk2_smoking_cat, fill) %>%
    pivot_wider(id_cols = all_of(keys), names_from = qrisk2_smoking_cat, values_from = fill, values_fill = list(fill = FALSE)) %>%
    mutate(qrisk2_smoking_cat = ifelse(cat_1 == 1, 1L,
                                       ifelse(cat_0 == 1 & cat_1 == 0, 0L,
                                              ifelse(cat_0 == 0 & cat_1 == 0 & cat_2 == 1, 2L,
                                                     ifelse(cat_0 == 0 & cat_1 == 0 & cat_2 == 0 & cat_3 == 1, 3L,
                                                            ifelse(cat_0 == 0 & cat_1 == 0 & cat_2 == 0 & cat_3 == 0 & cat_4 == 1, 4L, NA)))))) %>%
    select(all_of(keys), qrisk2_smoking_cat) %>%
    ca("interim_5")

  # Join results of our algorithm and QRISK2 algorithm and add uncoded version of QRISK2 category
  base %>%
    select(all_of(out_keys)) %>%
    left_join(smoking_cat, by = keys) %>%
    left_join(qrisk2_smoking_cat, by = keys) %>%
    mutate(qrisk2_smoking_cat_uncoded = case_when(qrisk2_smoking_cat == 0 ~ "Non-smoker",
                                                  qrisk2_smoking_cat == 1 ~ "Ex-smoker",
                                                  qrisk2_smoking_cat == 2 ~ "Light smoker",
                                                  qrisk2_smoking_cat == 3 ~ "Moderate smoker",
                                                  qrisk2_smoking_cat == 4 ~ "Heavy smoker"))
}

alcohol_status <- function(clean, idx, base, keys = "patid", out_keys = keys, index_col = "index_date", leeway = win$leeway, cache = NULL) {
  ca <- function(x, nm) if (is.null(cache)) x else cache(x, nm)

  pre <- pre_index(clean, idx, keys, upper = leeway, index_col = index_col) %>% ca("merge")

  # Find if ever previously a 'harmful' drinker (category 3)
  harmful_drinker_ever <- pre %>%
    filter(alcohol_cat == "AlcoholConsumptionLevel3") %>%
    group_by(!!!syms(keys)) %>%
    summarise(harmful_drinker_ever = 1L, .groups = "drop")

  # Find most recent code
  # If different categories on same day, use highest
  most_recent_code <- pre %>%
    distinct(!!!syms(keys), date, alcohol_cat) %>%
    mutate(alcohol_cat_numeric = ifelse(alcohol_cat == "AlcoholConsumptionLevel0", 0L,
                                        ifelse(alcohol_cat == "AlcoholConsumptionLevel1", 1L,
                                               ifelse(alcohol_cat == "AlcoholConsumptionLevel2", 2L,
                                                      ifelse(alcohol_cat == "AlcoholConsumptionLevel3", 3L, NA))))) %>%
    group_by(!!!syms(keys)) %>%
    filter(date == max(date, na.rm = TRUE)) %>%
    filter(alcohol_cat_numeric == max(alcohol_cat_numeric, na.rm = TRUE)) %>%
    ungroup() %>%
    select(-date) %>%
    ca("interim_1")

  # Pull together
  base %>%
    distinct(!!!syms(out_keys)) %>%
    left_join(harmful_drinker_ever, by = keys) %>%
    left_join(most_recent_code, by = keys) %>%
    mutate(alcohol_cat_numeric = ifelse(!is.na(harmful_drinker_ever) & harmful_drinker_ever == 1, 3L, alcohol_cat_numeric),
           alcohol_cat = case_when(
             alcohol_cat_numeric == 0 ~ "None",
             alcohol_cat_numeric == 1 ~ "Within limits",
             alcohol_cat_numeric == 2 ~ "Excess",
             alcohol_cat_numeric == 3 ~ "Harmful"
           )) %>%
    select(all_of(out_keys), alcohol_cat)
}

# CKD stage at the index date from the wide stage-start table (1 row per patid; stage_1 ... stage_5)
# base = table with the output keys and the index column (or constant index Date in `index` for Prevalent)
# style: "ad" (at_diag, 3yr), "mm", "pv" (Prevalent); columns as in the cohort tables
# leeway: stages up to this many days after the index count as pre-index, later ones as post-index (win$leeway)
ckd_stage_at_index <- function(stages, base, index = "index_date", style = "ad", out_keys = "patid", leeway = win$leeway) {
  ix <- if (inherits(index, "Date")) index else sym(index)
  d <- base %>% left_join(stages, by = "patid")

  if (style == "ad") {
    d %>%
      mutate(preckdstage = ifelse(!is.na(stage_5) & datediff(stage_5, !!ix) <= !!leeway, "stage_5",
                                  ifelse(!is.na(stage_4) & datediff(stage_4, !!ix) <= !!leeway, "stage_4",
                                         ifelse(!is.na(stage_3b) & datediff(stage_3b, !!ix) <= !!leeway, "stage_3b",
                                                ifelse(!is.na(stage_3a) & datediff(stage_3a, !!ix) <= !!leeway, "stage_3a",
                                                       ifelse(!is.na(stage_2) & datediff(stage_2, !!ix) <= !!leeway, "stage_2",
                                                              ifelse(!is.na(stage_1) & datediff(stage_1, !!ix) <= !!leeway, "stage_1", NA)))))),

             preckdstagedate = ifelse(preckdstage == "stage_5", stage_5,
                                      ifelse(preckdstage == "stage_4", stage_4,
                                             ifelse(preckdstage == "stage_3b", stage_3b,
                                                    ifelse(preckdstage == "stage_3a", stage_3a,
                                                           ifelse(preckdstage == "stage_2", stage_2,
                                                                  ifelse(preckdstage == "stage_1", stage_1, NA_character_)))))),

             preckdstagedatediff = datediff(preckdstagedate, !!ix),

             # post stages are more than leeway days after the index; each stage has its own date and flag
             postckdstage3a_date = if_else(!is.na(stage_3a) & datediff(stage_3a, !!ix) > !!leeway, stage_3a, as.Date(NA)),
             postckdstage3b_date = if_else(!is.na(stage_3b) & datediff(stage_3b, !!ix) > !!leeway, stage_3b, as.Date(NA)),
             postckdstage4_date  = if_else(!is.na(stage_4)  & datediff(stage_4,  !!ix) > !!leeway, stage_4,  as.Date(NA)),
             postckdstage5_date  = if_else(!is.na(stage_5)  & datediff(stage_5,  !!ix) > !!leeway, stage_5,  as.Date(NA)),

             postckdstage3a = as.integer(!is.na(postckdstage3a_date)),
             postckdstage3b = as.integer(!is.na(postckdstage3b_date)),
             postckdstage4  = as.integer(!is.na(postckdstage4_date)),
             postckdstage5  = as.integer(!is.na(postckdstage5_date)),

             # earliest date of any stage >= 3 (3a/3b/4/5)
             postckdstage345_any_date = pmin(
               if_else(is.na(postckdstage3a_date), as.Date("2050-01-01"), postckdstage3a_date),
               if_else(is.na(postckdstage3b_date), as.Date("2050-01-01"), postckdstage3b_date),
               if_else(is.na(postckdstage4_date),  as.Date("2050-01-01"), postckdstage4_date),
               if_else(is.na(postckdstage5_date),  as.Date("2050-01-01"), postckdstage5_date),
               na.rm = TRUE
             ),
             postckdstage345_any_date = if_else(postckdstage345_any_date == as.Date("2050-01-01"), as.Date(NA), postckdstage345_any_date),
             postckdstage345_any = as.integer(!is.na(postckdstage345_any_date)),
      ) %>%
      select(
        patid,
        preckdstage, preckdstagedate, preckdstagedatediff,
        postckdstage3a, postckdstage3a_date,
        postckdstage3b, postckdstage3b_date,
        postckdstage4, postckdstage4_date,
        postckdstage5, postckdstage5_date,
        postckdstage345_any, postckdstage345_any_date
      )
  } else if (style == "mm") {
    d %>%
      mutate(preckdstage = ifelse(!is.na(stage_5) & datediff(stage_5, !!ix) <= !!leeway, "stage_5",
                                  ifelse(!is.na(stage_4) & datediff(stage_4, !!ix) <= !!leeway, "stage_4",
                                         ifelse(!is.na(stage_3b) & datediff(stage_3b, !!ix) <= !!leeway, "stage_3b",
                                                ifelse(!is.na(stage_3a) & datediff(stage_3a, !!ix) <= !!leeway, "stage_3a",
                                                       ifelse(!is.na(stage_2) & datediff(stage_2, !!ix) <= !!leeway, "stage_2",
                                                              ifelse(!is.na(stage_1) & datediff(stage_1, !!ix) <= !!leeway, "stage_1", NA)))))),

             preckdstagedate = ifelse(preckdstage == "stage_5", stage_5,
                                      ifelse(preckdstage == "stage_4", stage_4,
                                             ifelse(preckdstage == "stage_3b", stage_3b,
                                                    ifelse(preckdstage == "stage_3a", stage_3a,
                                                           ifelse(preckdstage == "stage_2", stage_2,
                                                                  ifelse(preckdstage == "stage_1", stage_1, NA)))))),

             preckdstagedrugdiff = datediff(preckdstagedate, !!ix),

             postckdstage345date =
               pmin(
                 ifelse(!is.na(stage_3a) & datediff(stage_3a, !!ix) > !!leeway, stage_3a, as.Date("2050-01-01")),
                 ifelse(!is.na(stage_3b) & datediff(stage_3b, !!ix) > !!leeway, stage_3b, as.Date("2050-01-01")),
                 ifelse(!is.na(stage_4) & datediff(stage_4, !!ix) > !!leeway, stage_4, as.Date("2050-01-01")),
                 ifelse(!is.na(stage_5) & datediff(stage_5, !!ix) > !!leeway, stage_5, as.Date("2050-01-01")), na.rm = TRUE
               ),

             postckdstage5date = ifelse(!is.na(stage_5) & datediff(stage_5, !!ix) > !!leeway, stage_5, NA)) %>%

      mutate(postckdstage345date = ifelse(postckdstage345date == as.Date("2050-01-01"), as.Date(NA), postckdstage345date)) %>%

      select(all_of(out_keys), preckdstagedate, preckdstagedrugdiff, preckdstage, postckdstage5date, postckdstage345date)
  } else {
    d %>%
      mutate(preckdstage = ifelse(!is.na(stage_5) & datediff(stage_5, !!ix) <= !!leeway, "stage_5",
                                  ifelse(!is.na(stage_4) & datediff(stage_4, !!ix) <= !!leeway, "stage_4",
                                         ifelse(!is.na(stage_3b) & datediff(stage_3b, !!ix) <= !!leeway, "stage_3b",
                                                ifelse(!is.na(stage_3a) & datediff(stage_3a, !!ix) <= !!leeway, "stage_3a",
                                                       ifelse(!is.na(stage_2) & datediff(stage_2, !!ix) <= !!leeway, "stage_2",
                                                              ifelse(!is.na(stage_1) & datediff(stage_1, !!ix) <= !!leeway, "stage_1", NA)))))),

             preckdstagedate = ifelse(preckdstage == "stage_5", stage_5,
                                      ifelse(preckdstage == "stage_4", stage_4,
                                             ifelse(preckdstage == "stage_3b", stage_3b,
                                                    ifelse(preckdstage == "stage_3a", stage_3a,
                                                           ifelse(preckdstage == "stage_2", stage_2,
                                                                  ifelse(preckdstage == "stage_1", stage_1, NA)))))),

             preckdstagedatediff = datediff(preckdstagedate, !!ix)) %>%

      select(patid, preckdstage, preckdstagedate, preckdstagedatediff)
  }
}

# eFI deficit flags: diabetes and polypharmacy set to 1 (at_diag_efi.R:182-185, MM 05:190-192); prefix "pre_index_date_" or "predrug_"
# Patients with no efi_diabetes code before the index date have diabetes medication records and QOF diabetes codes: fill all diabetes occurrences with 1
# Fill all polypharmacy with 1 (assume every patient is on 5 or more medications for now)
efi_set_ones <- function(flags, prefix) {
  flags %>% mutate(!!paste0(prefix, "efi_diabetes") := 1L, !!paste0(prefix, "efi_polypharmacy") := 1L)
}

# eFI score: sum of the deficit flags / n and category (at_diag_efi.R:194-209, MM 05:201-217)
# Categories: fit < 0.12, mild 0.12 to < 0.24, moderate 0.24 to < 0.36, severe >= 0.36
# vars = deficit short names (flag columns prefix + name)
efi_score <- function(flags, vars, prefix, n = win$efi_n) {
  sql_adding_expr <- paste(paste0(prefix, vars), collapse = " + ")
  sc <- sym(paste0(prefix, "efi_score"))
  flags %>%
    mutate(efi_n_deficits = dbplyr::sql(sql_adding_expr),
           !!sc := efi_n_deficits / !!n,
           !!paste0(prefix, "efi_cat") := case_when(
             !!sc < 0.12 ~ "fit",
             !!sc >= 0.12 & !!sc < 0.24 ~ "mild",
             !!sc >= 0.24 & !!sc < 0.36 ~ "moderate",
             !!sc >= 0.36 ~ "severe"))
}
