# BC Municipal Housing Indicators

[![Monthly build check](https://github.com/emmabranch/bc-housing-indicators/actions/workflows/monthly-check.yml/badge.svg)](https://github.com/emmabranch/bc-housing-indicators/actions/workflows/monthly-check.yml)

A documented housing indicator framework and performance scorecard for the 40 British Columbia municipalities with Housing Target Orders under the *Housing Supply Act*, with British Columbia as a benchmark. Built in R and Quarto from public data.

**Live dashboard:** https://emmabranch.github.io/bc-housing-indicators/ · **Example report card:** [Vancouver](https://emmabranch.github.io/bc-housing-indicators/reports/vancouver.html) · **More projects:** [github.com/emmabranch](https://github.com/emmabranch)

![Screenshot of the housing indicators dashboard](images/screenshot.png)

> **Independent portfolio project.** Not affiliated with, produced for, or endorsed by BC Housing or the Government of British Columbia. Red, amber, and green thresholds are illustrative choices documented in the indicator framework, not official standards.

## What it does

| Component | Where |
|---|---|
| Tidy indicator database (one row per geography, indicator, and year) | `data/indicators_long.csv` |
| Latest-value scorecard with red/amber/green status | `data/scorecard_latest.csv` |
| Indicator framework: definition, source, frequency, comparator, status rule, and limitations for each indicator | `data/indicator_framework.csv` |
| Data dictionary for every output file | `data/data_dictionary.csv` |
| Housing Supply Act five-year and Year 1 targets | `data/housing_targets.csv` |
| Housing target results by reporting year, with per-row source and verification status | `data/housing_targets_progress.csv` |
| Data quality log | `qa/data_quality_log.md` |
| Robustness checks: tenure inequality (rate difference and rate ratio, renters vs owners), a funnel plot of statistical significance against the BC rate, and a sensitivity analysis of the status cut-offs | `R/08_robustness.R`, `data/robust_*.csv` |
| Quarto dashboard (overview, scorecard, map, robustness, framework, about) | `index.qmd`, rendered to `docs/` |
| Parameterized municipality report card (1 to 2 printable pages), rendered for all 40 municipalities | `reports/report_card.qmd`, rendered to `docs/reports/` |

## Indicators

**Headline KPIs (rated red, amber, or green)**

| ID | Indicator | Comparator |
|---|---|---|
| HTO | Housing target progress: cumulative net new units as % of cumulative target, latest reported year | Target: 100% |
| COMPL_RATE | Housing completions per 1,000 households (3-year average) | Benchmark: BC rate |
| CHN_ALL | Households in core housing need | Benchmark: BC rate |
| CHN_RENT | Renter households in core housing need | Benchmark: BC rate |
| UNAFF_RENT | Renter households spending 30% or more of income on shelter | Benchmark: BC rate |
| VAC | Rental vacancy rate | Reference: 3% |

**Supporting indicators (shown, not rated):** average rent, average rent change (same units), and housing completions.

Full definitions, status rules, and limitations are in `data/indicator_framework.csv` and on the dashboard's *Indicator framework* page.

## Data and licences

- **Statistics Canada**, Census of Population 2016 and 2021, Table 98-10-0259-01, *Housing indicators by tenure*, via the `cansim` R package. Statistics Canada Open Licence.
- **CMHC Housing Market Information Portal**: Rental Market Survey and Starts and Completions Survey, via the `cmhc` R package. *Adapted from Canada Mortgage and Housing Corporation, Housing Market Information Portal, accessed November 2026. This information is reproduced and distributed on an "as is" basis with the permission of CMHC.*
- **Housing Supply Act targets and results**: municipal progress reports and news releases, the BC Government's copies of progress reports, BC Government news releases (primary), news coverage of progress reports, and the Storeys housing targets tracker (secondary). No machine-readable source exists, so the values were compiled by hand (Year 1 in November 2026; Year 2, and Group 4 Year 1, in December 2026).
- **Boundaries**: Statistics Canada, 2021 Census cartographic boundary files (census subdivisions). Basemap: Esri World Gray Canvas.

Code: MIT licence (see [`LICENSE`](LICENSE)). Data keep their original licences, listed above.

## Data quality and validation

The full log is in `qa/data_quality_log.md`. Main points:

- **Geography codes verified, not assumed.** All joins use Statistics Canada census subdivision codes, because names are not unique (for example, the City and Township of Langley). An automated name check caught 6 of 40 initially incorrect codes; all 40 were then verified against census names, household counts, and boundary-file municipality types.
- **Output validated against published figures.** The pipeline reproduces Statistics Canada's published BC core housing need rates exactly: 14.9% (2016) and 13.4% (2021) for all households; 29.9% and 24.7% for renters.
- **Suppressed and missing values are shown, not imputed.** Census cells marked "x" and CMHC values suppressed for reliability are left missing. Where a municipality's latest CMHC value is older than the most recent survey year, the scorecard flags it (†). Average rent change is too often suppressed to rate, so it is a supporting indicator only.
- **Housing target values are traceable.** Each row of `data/housing_targets_progress.csv` records its source URL, source type, whether it comes from a primary source, and any note on how it was derived.
- **Benchmarks are labelled honestly.** The 3% vacancy rate is an industry rule of thumb that CMHC's 2026 mid-year rental market update says does not hold across all markets; it is used as a reference, not a target.

## How to reproduce

Requires R (4.1 or later) and Quarto. Packages: `tidyverse`, `here`, `cansim`, `cmhc`, `sf`, `leaflet`, `reactable`, `htmltools`, `quarto`.

```r
source("R/00_run_all.R")   # downloads data, rebuilds data/, renders docs/
```

Or run the scripts in order:

1. `R/01_municipalities.R`: municipality lookup
2. `R/02_get_census.R`: Statistics Canada census data and code verification
3. `R/03_get_cmhc.R`: CMHC rental and completions data
4. `R/04_housing_targets.R`: hand-compiled Housing Supply Act targets and results
5. `R/05_build_indicators.R`: indicator database, scorecard, framework, data dictionary
6. `R/06_boundaries.R`: municipal boundaries
7. `R/07_render_report_cards.R`: renders the report card for each municipality into `docs/reports/`
8. `R/08_robustness.R`: tenure inequality, funnel plot, and threshold sensitivity data for the Robustness page
9. `quarto render`: builds the dashboard into `docs/`

To render a single report card, run in a terminal from the project root: `quarto render reports/report_card.qmd -P geo_uid:5915022` (any census subdivision code from `data/municipalities.csv`).

Raw downloads are cached in `data-raw/`, which is not committed.

## Limitations

- Census indicators are from 2021, the latest available. Incomes in 2020 included temporary pandemic benefits, which likely lowered measured need.
- Census subdivision values should not be compared with published census metropolitan area (CMA) figures.
- Housing target reporting years differ by group. The latest result is Year 3 for four Group 1 municipalities, Year 2 for most others, and Year 1 for Group 4. Group 1 Year 3 reports were still being received in December 2026, and some newer reports were not found; out-of-date results are flagged.
- CMHC completions are gross; Housing Supply Act net new units subtract demolitions, so the two do not match.
- CMHC rental data cover purpose-built rentals only.

## About me

I am new to housing data; this project was a way to learn the main public sources and indicators and to show how I approach indicator definition, data quality, and performance reporting. Corrections are welcome via GitHub issues.

I'm Emma Branch, an epidemiologist and data analyst in British Columbia, and a PhD candidate in Population and Public Health at the University of British Columbia. I've spent about 10 years working with health research data, including registry analytics, REDCap database design, data governance, and performance measurement. I mostly work in R, SAS, and SQL, and build reports and tools with Quarto, Shiny, leaflet, and Power BI. Lately I've been applying the same habits to environmental and ocean data, mostly because I like maps and fish.

[More projects](https://github.com/emmabranch) · [LinkedIn](https://www.linkedin.com/in/embranch/) · emma.branch@gmail.com
