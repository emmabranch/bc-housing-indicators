# R/08_robustness.R
# Three checks on the scorecard, for the "Robustness" page of the dashboard:
#   1. Tenure inequality: core housing need for renters compared with owners,
#      as a rate difference and a rate ratio, 2016 and 2021.
#   2. Statistical significance: a funnel plot with 95% and 99.8% control limits
#      showing which municipalities' rates differ significantly from BC's (2021).
#   3. Sensitivity analysis: which red, amber, and green ratings change when the
#      illustrative cut-offs are made a little stricter or looser.
#
# Inputs:  data-raw/census_98100259_bc.rds, data/municipalities.csv,
#          data/scorecard_latest.csv
# Outputs: data/robust_tenure_gap.csv, data/robust_funnel.csv,
#          data/robust_thresholds.csv
#
# Sampling error: core housing need comes from the long-form census, which was
# sent to about 1 in 4 households (verify for 2021). Statistics Canada does not
# publish standard errors for these municipal estimates, so the intervals here
# are approximate: simple random sampling with a 25% sampling fraction and a
# finite population correction. Real census sampling and weighting will differ,
# so treat them as a rough guide to how much small-place values can move.

library(tidyverse)
library(here)

munis     <- read_csv(here("data", "municipalities.csv"), col_types = cols(.default = "c"))
scorecard <- read_csv(here("data", "scorecard_latest.csv"),
                      col_types = cols(geo_uid = "c", .default = col_guess()))
census    <- readRDS(here("data-raw", "census_98100259_bc.rds"))

f_samp <- 0.25   # long-form sampling fraction (approximate)

# ---- Core housing need counts and rates by tenure ------------------------------
chn <- census |>
  mutate(across(everything(), ~ if (is.factor(.x)) as.character(.x) else .x)) |>
  transmute(
    geo_uid   = as.character(GeoUID),
    year      = as.integer(`Census year (2)`),
    indicator = `Housing indicators (9)`,
    tenure    = `Tenure (4)`,
    value     = as.numeric(VALUE),
    symbol    = as.character(Symbol)
  ) |>
  filter(geo_uid %in% c("59", munis$geo_uid),
         tenure %in% c("Total - Tenure", "Owner", "Renter"),
         indicator %in% c("Core housing need: in core housing need",
                          "Percent of households in core housing need"),
         !symbol %in% c("x", "...")) |>
  mutate(indicator = if_else(str_detect(indicator, "^Percent"), "pct", "n_chn")) |>
  select(-symbol) |>
  pivot_wider(names_from = indicator, values_from = value) |>
  # The table gives the count and the percentage but not the number of households
  # assessed for core housing need (some households are excluded), so back-calculate it.
  # Percentages are rounded to one decimal, so this is approximate.
  mutate(households_assessed = n_chn / (pct / 100),
         se = sqrt((pct / 100) * (1 - pct / 100) * (1 - f_samp) /
                     (f_samp * households_assessed)) * 100) |>
  left_join(bind_rows(tibble(geo_uid = "59", municipality = "British Columbia"),
                      munis |> select(geo_uid, municipality)), by = "geo_uid")

# ---- 1. Tenure inequality ------------------------------------------------------
tenure_gap <- chn |>
  filter(tenure %in% c("Owner", "Renter")) |>
  select(geo_uid, municipality, year, tenure, pct, se, households_assessed) |>
  pivot_wider(names_from = tenure, values_from = c(pct, se, households_assessed)) |>
  mutate(
    rate_diff    = pct_Renter - pct_Owner,
    rate_diff_lo = rate_diff - 1.96 * sqrt(se_Renter^2 + se_Owner^2),
    rate_diff_hi = rate_diff + 1.96 * sqrt(se_Renter^2 + se_Owner^2),
    rate_ratio   = pct_Renter / pct_Owner,
    log_se       = sqrt((se_Renter / pct_Renter)^2 + (se_Owner / pct_Owner)^2),
    rate_ratio_lo = rate_ratio * exp(-1.96 * log_se),
    rate_ratio_hi = rate_ratio * exp( 1.96 * log_se)
  ) |>
  select(-log_se) |>
  arrange(year, desc(rate_ratio))

write_csv(tenure_gap, here("data", "robust_tenure_gap.csv"))

# ---- 2. Statistical significance (funnel plot) -------------------------------------------------------
status_lookup <- scorecard |>
  filter(geo_level == "Municipality", indicator_id %in% c("CHN_ALL", "CHN_RENT")) |>
  select(geo_uid, indicator_id, status)

funnel <- chn |>
  filter(year == 2021, tenure %in% c("Total - Tenure", "Renter")) |>
  mutate(indicator_id = if_else(tenure == "Renter", "CHN_RENT", "CHN_ALL")) |>
  group_by(indicator_id) |>
  mutate(bc_pct = pct[geo_uid == "59"]) |>
  ungroup() |>
  filter(geo_uid != "59") |>
  mutate(
    se_bc = sqrt((bc_pct / 100) * (1 - bc_pct / 100) * (1 - f_samp) /
                   (f_samp * households_assessed)) * 100,
    z     = (pct - bc_pct) / se_bc,
    zone  = case_when(
      z >  3.09 ~ "Above (99.8% limit)",
      z >  1.96 ~ "Above (95% limit)",
      z < -3.09 ~ "Below (99.8% limit)",
      z < -1.96 ~ "Below (95% limit)",
      TRUE      ~ "Within 95% limits"
    )
  ) |>
  left_join(status_lookup, by = c("geo_uid", "indicator_id")) |>
  select(geo_uid, municipality, indicator_id, pct, households_assessed, bc_pct,
         se_bc, z, zone, status)

write_csv(funnel, here("data", "robust_funnel.csv"))

# ---- 3. Sensitivity analysis --------------------------------------------------
# Each cut-off is moved one step stricter and one step looser:
#   Housing target:      Green 90/100/110%, Amber 65/75/85%
#   Completions rate:    Green 90/100/110% of BC, Amber 65/75/85% of BC
#   Census need and affordability: Green up to BC -1/0/+1 points,
#                        Amber up to BC +1/+2/+3 points
#   Vacancy:             Green 2.5/3.0/3.5%, Amber 1.5/2.0/2.5%
rate_status <- function(id, v, comp, shift) {   # shift: -1 looser, 0 default, +1 stricter
  case_when(
    id == "HTO_Y1" & v >= 100 + 10 * shift ~ "Green",
    id == "HTO_Y1" & v >=  75 + 10 * shift ~ "Amber",
    id == "HTO_Y1"                         ~ "Red",
    id == "VAC" & v >= 3 + 0.5 * shift     ~ "Green",
    id == "VAC" & v >= 2 + 0.5 * shift     ~ "Amber",
    id == "VAC"                            ~ "Red",
    id == "COMPL_RATE" & v >= (1.00 + 0.1 * shift) * comp ~ "Green",
    id == "COMPL_RATE" & v >= (0.75 + 0.1 * shift) * comp ~ "Amber",
    id == "COMPL_RATE"                                    ~ "Red",
    v <= comp     - shift ~ "Green",
    v <= comp + 2 - shift ~ "Amber",
    TRUE                  ~ "Red"
  )
}

thresholds <- scorecard |>
  filter(geo_level == "Municipality", status %in% c("Green", "Amber", "Red")) |>
  mutate(
    status_stricter = rate_status(indicator_id, latest_value, comparator_value,  1),
    status_default  = rate_status(indicator_id, latest_value, comparator_value,  0),
    status_looser   = rate_status(indicator_id, latest_value, comparator_value, -1),
    stable = status_stricter == status_default & status_default == status_looser
  ) |>
  select(geo_uid, geo_name, indicator_id, latest_value, comparator_value, status,
         status_stricter, status_default, status_looser, stable)

# The default rule must reproduce the published scorecard exactly
stopifnot(all(thresholds$status_default == thresholds$status))

write_csv(thresholds, here("data", "robust_thresholds.csv"))

# ---- Console summary -----------------------------------------------------------
cat("\n==== Renters vs owners, 2021 (rate ratio) ====\n")
print(tenure_gap |> filter(year == 2021) |>
        select(municipality, pct_Owner, pct_Renter, rate_diff, rate_ratio), n = Inf)

cat("\n==== Funnel zones by scorecard status ====\n")
print(funnel |> count(indicator_id, status, zone) |>
        pivot_wider(names_from = zone, values_from = n, values_fill = 0))

cat("\n==== Ratings that stay the same under stricter and looser cut-offs ====\n")
print(thresholds |> group_by(indicator_id) |>
        summarise(stable = sum(stable), rated = n(), .groups = "drop"))
cat("Overall:", sum(thresholds$stable), "of", nrow(thresholds), "\n")
