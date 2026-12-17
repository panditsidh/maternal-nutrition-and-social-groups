*******************************************************
* 050_population_weight_ssa_v5.do
*
* Builds female population ages 15–49 from UN WPP 2024,
* merges it to the latest usable survey-level reweighted
* underweight estimates, and calculates a population-
* weighted estimate across included countries.
*
* Note: this WPP file contains estimates through 2023 only.
* Therefore, DHS surveys from 2024 use 2023 population.
*******************************************************

clear all
set more off

global ssa_root "/Users/sidhpandit/Desktop/data/ssa individual recodes"
global wpp_file "/Users/sidhpandit/Desktop/data/WPP2024_POP_F01_3_POPULATION_SINGLE_AGE_FEMALE.csv"

*******************************************************
* 1. Prepare WPP female population ages 15–49
*******************************************************

import delimited "$wpp_file", varnames(18) clear stringcols(_all)

* Convert year to numeric and remove section-header rows.
destring year, replace force
drop if missing(year)

* This file contains historical estimates through 2023.
keep if variant == "Estimates"
keep if year <= 2023

* Keep actual countries/areas only.
drop if missing(iso3alphacode)

* v12 is age 0, so v27-v61 correspond to ages 15-49.
* Remove Unicode/nonstandard thousands separators.
forvalues j = 27/61 {
    replace v`j' = ustrregexra(v`j', "[^0-9]", "")
    destring v`j', replace
}

* Confirm conversion succeeded.
foreach x of varlist v27-v61 {
    assert !missing(`x')
}

* WPP values are in thousands.
egen double female1549_thousands = rowtotal(v27-v61)
gen double female1549 = female1549_thousands * 1000

keep iso3alphacode regionsubregioncountryorarea year ///
    female1549_thousands female1549

rename iso3alphacode iso3
rename regionsubregioncountryorarea wpp_country
rename year population_year

isid iso3 population_year

tempfile wpp1549
save `wpp1549', replace

*******************************************************
* 2. Load latest usable country-survey estimates
*******************************************************

use "$ssa_root/ssa_reweighted_underweight_by_survey.dta", clear

keep if latest_survey == 1

* Create ISO3 codes for DHS countries.
gen str3 iso3 = ""

replace iso3 = "AGO" if country == "Angola"
replace iso3 = "BFA" if country == "Burkina Faso"
replace iso3 = "BEN" if country == "Benin"
replace iso3 = "BDI" if country == "Burundi"
replace iso3 = "COD" if country == "DR Congo"
replace iso3 = "CIV" if country == "Cote d'Ivoire"
replace iso3 = "CMR" if country == "Cameroon"
replace iso3 = "ETH" if country == "Ethiopia"
replace iso3 = "GAB" if country == "Gabon"
replace iso3 = "GHA" if country == "Ghana"
replace iso3 = "GMB" if country == "Gambia"
replace iso3 = "GIN" if country == "Guinea"
replace iso3 = "KEN" if country == "Kenya"
replace iso3 = "LBR" if country == "Liberia"
replace iso3 = "LSO" if country == "Lesotho"
replace iso3 = "MDG" if country == "Madagascar"
replace iso3 = "MLI" if country == "Mali"
replace iso3 = "MRT" if country == "Mauritania"
replace iso3 = "MWI" if country == "Malawi"
replace iso3 = "MOZ" if country == "Mozambique"
replace iso3 = "NGA" if country == "Nigeria"
replace iso3 = "RWA" if country == "Rwanda"
replace iso3 = "SLE" if country == "Sierra Leone"
replace iso3 = "TZA" if country == "Tanzania"

assert iso3 != ""

* Use survey-year population when available.
* For 2024 DHS surveys, use the latest WPP estimate: 2023.
gen int population_year = survey_year
replace population_year = 2023 if survey_year > 2023

*******************************************************
* 3. Merge country population
*******************************************************

merge m:1 iso3 population_year using `wpp1549', ///
    keep(master match) gen(popmerge)

tab popmerge
list country survey_year population_year iso3 if popmerge != 3, noobs

assert popmerge == 3
drop popmerge

*******************************************************
* 4. Calculate population-weighted estimate
*******************************************************

egen double total_female1549 = total(female1549)

gen double population_share = ///
    female1549 / total_female1549

gen double weighted_contribution = ///
    population_share * pp_underweight

egen double ssa_pp_underweight = ///
    total(weighted_contribution)

format pp_underweight %9.4f
format female1549 %15.0fc
format population_share %9.5f
format weighted_contribution %9.5f
format ssa_pp_underweight %9.4f

sort country

order country country_code iso3 survey_year population_year survey_id ///
    pp_underweight female1549 population_share ///
    weighted_contribution ssa_pp_underweight

save "$ssa_root/ssa_population_weighted_underweight.dta", replace

export delimited using ///
    "$ssa_root/ssa_population_weighted_underweight.csv", replace

*******************************************************
* 5. Display final result
*******************************************************

quietly summarize ssa_pp_underweight

display _newline
display as result ///
    "Population-weighted prepregnancy underweight = " ///
    %6.2f (100 * r(mean)) "%"

quietly summarize population_share

display as text ///
    "Population shares sum to: " %9.6f r(sum)

display as text ///
    "Countries included: " _N

display as text ///
    "2024 DHS surveys use 2023 WPP population estimates."
