********************************************************************************
* 04_combine_underweight_outputs.do
*
* Runs the three analysis files, then combines their three outputs.
* Estimate columns appear first and next to one another.
********************************************************************************
clear all
set more off
version 17

global code_dir "/Users/sidhpandit/Documents/GitHub/maternal-nutrition-and-social-groups/epw dofiles"
global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"
capture mkdir "$output_dir"

do "$code_dir/01_women_pp_underweight.do"
do "$code_dir/02_husbands_pregnant_direct.do"
do "$code_dir/03_husbands_nonpregnant_reweighted.do"

tempfile women direct reweighted

* Women's output: rename overlapping fields before merge.
import delimited using ///
    "$output_dir/01_women_pp_underweight_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_women
rename n_nonpregnant n_nonpregnant_women
rename notes notes_women
save `women', replace

* Direct husbands of pregnant women.
import delimited using ///
    "$output_dir/02_husbands_pregnant_direct_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_direct
rename notes notes_direct
save `direct', replace

* Reweighted husbands of nonpregnant women.
import delimited using ///
    "$output_dir/03_husbands_nonpregnant_reweighted_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_reweighted
rename n_nonpregnant n_nonpregnant_reweighted
rename notes notes_reweighted
save `reweighted', replace

use `reweighted', clear

merge 1:1 survey_id country survey_year using `direct', nogen
merge 1:1 survey_id country survey_year using `women', nogen

gen str500 combined_notes = ""
replace combined_notes = trim(notes_women) if notes_women!=""
replace combined_notes = trim(combined_notes + " " + notes_direct) ///
    if notes_direct!=""
replace combined_notes = trim(combined_notes + " " + notes_reweighted) ///
    if notes_reweighted!=""

order survey_id country survey_year ///
    pp_underweight ///
    husband_underweight_direct ///
    husband_underweight_reweighted ///
    combined_notes ///
    n_pregnant_women n_nonpregnant_women ///
    n_pregnant_direct ///
    n_pregnant_reweighted n_nonpregnant_reweighted

sort country survey_year
format pp_underweight husband_underweight_direct ///
    husband_underweight_reweighted %9.4f

save "$output_dir/04_combined_underweight_results.dta", replace
export delimited using ///
    "$output_dir/04_combined_underweight_results.csv", replace

display as result ///
    "Created: $output_dir/04_combined_underweight_results.csv"
********************************************************************************
