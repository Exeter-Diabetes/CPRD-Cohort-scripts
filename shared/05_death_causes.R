
# Makes binary variables for whether primary or any causes of death are:
## Cardiovascular
## Heart failure
## Kidney failure
## UKPDS and cancer causes: full list in death_causes (00_config.R)

# Most deaths <2001 are recorded as ICD9 codes so will not be identified by this script

# Final table is 1 row per patid, don't need 1 row per drug period as all drug periods are prior to death

source("shared/00_config.R")
source("shared/00_functions.R")

con <- connect()
cprd <- con$cprd
codes <- con$codes

analysis <- an(cprd, "all")

############################################################################################

# Primary and secondary causes in long form
## Do for all IDs as quicker
## No patid duplicates in the ONS death table; some people have >1 underlying cause so reshape long

primary_death_causes <- cprd$tables$onsDeath %>%
  select(patid, starts_with("underlying_cause")) %>%
  pivot_longer(cols=-patid, names_to="name", values_to="primary_cause") %>%
  select(-name) %>%
  analysis$cached2("primary_death_causes", indexes=c("patid", "primary_cause"))

secondary_death_causes <- cprd$tables$onsDeath %>%
  select(patid, starts_with("cause")) %>%
  pivot_longer(cols=-patid, names_to="name", values_to="secondary_cause") %>%
  select(-name) %>%
  analysis$cached2("secondary_death_causes", indexes=c("patid", "secondary_cause"))


############################################################################################

# Primary and secondary table per cause (cancer composites below)

one_cause <- function(cz, ctx) {
  an_all <- an(ctx$cprd, "all")
  pdc <- an_all$cached2("primary_death_causes")
  sdc <- an_all$cached2("secondary_death_causes")
  flag_p <- paste0(cz$flag, "_death_primary_cause")

  an_all$cached2(
    pdc %>%
      inner_join(code_variants(ctx$codes[[cz$codelist]], "icd10"), sql_on="primary_cause LIKE CONCAT(code_match,'%')") %>%
      distinct(patid) %>%
      mutate(!!flag_p := 1L),
    paste0("death_", cz$stub, "_primary"), unique_indexes="patid")

  if (is.null(cz$primary_only))
    an_all$cached2(
      sdc %>%
        inner_join(code_variants(ctx$codes[[cz$codelist]], "icd10"), sql_on="secondary_cause LIKE CONCAT(code_match,'%')") %>%
        distinct(patid),
      paste0("death_", cz$stub, "_secondary"), unique_indexes="patid")
  invisible(cz$stub)
}

run_items(death_causes, function(cz, ctx) one_cause(cz, ctx), ctx=con, n_workers=n_workers, label="death cause")


# Cancer composites (haem + solid)

haem_cancer_death_primary <- analysis$cached2("death_haem_cancer_primary")
solid_cancer_death_primary <- analysis$cached2("death_solid_cancer_primary")
haem_cancer_death_secondary <- analysis$cached2("death_haem_cancer_secondary")
solid_cancer_death_secondary <- analysis$cached2("death_solid_cancer_secondary")

any_cancer_death_primary <- haem_cancer_death_primary %>%
  select(patid) %>%
  union(solid_cancer_death_primary %>% select(patid)) %>%
  distinct(patid) %>%
  mutate(cancer_death_primary_cause = 1L) %>%
  analysis$cached2("death_any_cancer_primary", unique_indexes = "patid")

cancer_death_secondary <- haem_cancer_death_secondary %>%
  select(patid) %>%
  union(solid_cancer_death_secondary %>% select(patid)) %>%
  distinct(patid) %>%
  mutate(cancer_death_secondary_cause = 1L) %>%
  analysis$cached2("death_cancer_secondary", unique_indexes = "patid")


############################################################################################

# Any cause = primary or secondary

any_one <- function(cz, ctx) {
  an_all <- an(ctx$cprd, "all")
  prim <- an_all$cached2(paste0("death_", cz$stub, "_primary"))
  sec <- an_all$cached2(paste0("death_", cz$stub, "_secondary"))
  an_all$cached2(
    prim %>%
      select(patid) %>%
      union(sec %>% select(patid)) %>%
      distinct(patid) %>%
      mutate(!!paste0(cz$flag, "_death_any_cause") := 1L),
    paste0("death_", cz$stub, "_any"), unique_indexes="patid")
  invisible(cz$stub)
}

run_items(Filter(function(cz) is.null(cz$primary_only), death_causes), function(cz, ctx) any_one(cz, ctx), ctx=con, n_workers=n_workers, label="death any")

haem_cancer_death_any <- analysis$cached2("death_haem_cancer_any")
solid_cancer_death_any <- analysis$cached2("death_solid_cancer_any")

any_cancer_death_any <- haem_cancer_death_any %>%
  select(patid) %>%
  union(solid_cancer_death_any %>% select(patid)) %>%
  distinct(patid) %>%
  mutate(cancer_death_any_cause = 1L) %>%
  analysis$cached2("death_any_cancer_any", unique_indexes = "patid")


############################################################################################

## Join together and with all primary and secondary cause

death_causes_all <- cprd$tables$onsDeath %>%
  select(patid, contains("cause")) %>%
  select(-c(contains("icd9"))) %>%
  rename(primary_death_cause1=underlying_cause_1,
         primary_death_cause2=underlying_cause_2,
         primary_death_cause3=underlying_cause_3,
         secondary_death_cause1=cause_1,
         secondary_death_cause2=cause_2,
         secondary_death_cause3=cause_3,
         secondary_death_cause4=cause_4,
         secondary_death_cause5=cause_5,
         secondary_death_cause6=cause_6,
         secondary_death_cause7=cause_7,
         secondary_death_cause8=cause_8,
         secondary_death_cause9=cause_9,
         secondary_death_cause10=cause_10,
         secondary_death_cause11=cause_11,
         secondary_death_cause12=cause_12,
         secondary_death_cause13=cause_13,
         secondary_death_cause14=cause_14,
         secondary_death_cause15=cause_15,
         secondary_death_cause16=cause_16,
         secondary_death_cause17=cause_17) %>%
  relocate(primary_death_cause1, .before=secondary_death_cause1) %>%
  relocate(primary_death_cause2, .before=secondary_death_cause1) %>%
  relocate(primary_death_cause3, .before=secondary_death_cause1)

# Join order as the archived script (primary then any per cause; stroke and MI primary only, last)
join_order <- c("cv", "hf", "kf", "hyperglycaemia", "hypoglycaemia", "pvd", "sudden", "haem_cancer", "solid_cancer", "any_cancer", "pancreatic_cancer", "stroke", "mi")
for (st in join_order) {
  death_causes_all <- death_causes_all %>% left_join(analysis$cached2(paste0("death_", st, "_primary")), by="patid")
  if (!(st %in% c("stroke", "mi"))) death_causes_all <- death_causes_all %>% left_join(analysis$cached2(paste0("death_", st, "_any")), by="patid")
}

death_causes_all <- death_causes_all %>% analysis$cached2("death_causes", unique_indexes="patid")
