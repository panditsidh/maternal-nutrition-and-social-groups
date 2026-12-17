*******************************************************
* 040_ssa_reweighting.do
*
* Creates pregnancy-composition reweighting weights for
* nonpregnant women in each DHS country-survey.
*******************************************************

clear all
set more off

global ssa_root "/Users/sidhpandit/Desktop/data/ssa individual recodes"

use "$ssa_root/ssa_ir_assembled.dta", clear

capture drop bin counter dropbin zerobin ///
    bin_preg bin_women pregweight nonpregweight ///
    transferpreg transfernonpreg reweightingfxn

* Keep only women classified as pregnant (3+ months)
* or nonpregnant.
drop if missing(preg)

* Reweighting variables must all be observed.
drop if missing(agebin, rural, less_edu, noboy, inunion)

* Country-survey-specific cells.
* This prevents observations in one survey from being
* reweighted to the pregnant population of another survey.
egen long bin = group( ///
    survey_id ///
    agebin ///
    rural ///
    less_edu ///
    noboy ///
    inunion ///
)

gen byte counter = 1

*******************************************************
* Identify cells lacking one comparison group
*******************************************************

preserve

collapse ///
    (sum) bin_preg  = preg ///
    (sum) bin_women = counter, ///
    by(bin)

* Cell contains pregnant women only.
gen byte dropbin = bin_preg == bin_women & bin_women > 0

* Cell contains nonpregnant women only.
gen byte zerobin = bin_preg == 0 & bin_women > 0

tempfile bininfo
save `bininfo', replace

restore

merge m:1 bin using `bininfo', nogen assert(match)

*******************************************************
* Construct the reweighting function
*******************************************************

egen double pregweight = total(v005) if preg == 1, by(bin)
egen double nonpregweight = total(v005) if preg == 0, by(bin)

egen double transferpreg = mean(pregweight), by(bin)
egen double transfernonpreg = mean(nonpregweight), by(bin)

gen double reweightingfxn = ///
    v005 * transferpreg / transfernonpreg ///
    if preg == 0 & dropbin != 1 & zerobin != 1

label variable reweightingfxn ///
    "DHS weight reweighted to pregnant composition within survey"

compress
save "$ssa_root/ssa_ir_reweighted.dta", replace

*******************************************************
* Simple survey-level estimates
*******************************************************

preserve

keep if preg == 0
keep if !missing(underweight, reweightingfxn)

collapse ///
    (mean) pp_underweight = underweight ///
    [aw = reweightingfxn], ///
    by(country_code country survey_year survey_id latest_survey)

save "$ssa_root/ssa_reweighted_underweight_by_survey.dta", replace
export delimited using ///
    "$ssa_root/ssa_reweighted_underweight_by_survey.csv", replace

restore

display as result "Created:"
display as text "$ssa_root/ssa_ir_reweighted.dta"
display as text "$ssa_root/ssa_reweighted_underweight_by_survey.csv"
