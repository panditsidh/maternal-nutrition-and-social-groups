********************************************************************************
* 04_combine_underweight_outputs_v2.do
*
* Runs the three analysis files and combines their outputs.
*
* The first columns are:
*   pp_underweight
*   husband_underweight_direct
*   husband_underweight_reweighted
*   combined_notes
*
* Every country-year missing either husband estimate receives an explicit note.
********************************************************************************

clear all
set more off
version 17

global code_dir "/Users/sidhpandit/Documents/GitHub/maternal-nutrition-and-social-groups/epw dofiles"
global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"
capture mkdir "$output_dir"

do "$code_dir/01_women_pp_underweight_v2.do"
do "$code_dir/02_husbands_pregnant_direct_v2.do"
do "$code_dir/03_husbands_nonpregnant_reweighted_v3.do"

tempfile women direct reweighted

********************************************************************************
* 1. PREPARE WOMEN'S RESULTS
********************************************************************************

import delimited using ///
    "$output_dir/01_women_pp_underweight_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_women
rename n_nonpregnant n_nonpregnant_women
rename n_nonpregnant_used n_nonpregnant_used_women
rename effective_n effective_n_women
rename notes notes_women

save `women', replace

********************************************************************************
* 2. PREPARE DIRECT-HUSBAND RESULTS
********************************************************************************

import delimited using ///
    "$output_dir/02_husbands_pregnant_direct_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_direct
rename n_measurement_applicable n_measurement_applicable_direct
rename n_husband_measured n_husband_measured_direct
rename pct_measured pct_measured_direct
rename pct_not_present pct_not_present_direct
rename pct_refused pct_refused_direct
rename pct_other_not_measured pct_other_direct
rename notes notes_direct

save `direct', replace

********************************************************************************
* 3. PREPARE REWEIGHTED-HUSBAND RESULTS
********************************************************************************

import delimited using ///
    "$output_dir/03_husbands_nonpregnant_reweighted_results.csv", ///
    clear varnames(1)

rename n_pregnant n_pregnant_reweighted
rename n_nonpregnant n_nonpregnant_reweighted
rename n_measurement_applicable n_measure_app_rew
rename n_husband_measured n_husband_measured_rew
rename pct_measured pct_measured_rew
rename pct_not_present pct_not_present_rew
rename pct_refused pct_refused_rew
rename pct_other_not_measured pct_other_rew
rename effective_n effective_n_rew
rename notes notes_reweighted

save `reweighted', replace

********************************************************************************
* 4. COMBINE
********************************************************************************

use `women', clear

merge 1:1 survey_id country survey_year using `direct', nogen
merge 1:1 survey_id country survey_year using `reweighted', nogen

********************************************************************************
* 5. EXPLICIT HUSBAND-DATA NOTES
********************************************************************************

gen str300 husband_data_note = ""

* India is analyzed in a separate India-specific husband pipeline.
replace husband_data_note = ///
    "India husband estimates are handled separately and are not produced by this multicountry husband pipeline." ///
    if survey_id=="IA2019_21"

* Surveys for which corresponding husband-analysis file paths were not supplied
* in the final IR/PR/HR husband manifest.
replace husband_data_note = ///
    "No husband estimate: corresponding PR/HMR and HR paths were not supplied for this survey-year." ///
    if inlist(survey_id, ///
        "BD2017_18","GH2014","KE2014","NP2016")

* Cameroon folder supplied earlier contained the Men's Recode rather than the
* Household Member/PR file, and no corrected Cameroon PR/HR paths were supplied.
replace husband_data_note = ///
    "No husband estimate: the supplied Cameroon file was a Men's Recode, not the PR/HMR file containing household-member anthropometry; corrected Cameroon PR and HR paths are still needed." ///
    if survey_id=="CM2018"

* Adult male anthropometry was absent or structurally empty in the audited PR/HMR.
local no_male_anthro ///
    BJ2018 BF2021 BU2016 CI2021 ET2024 ///
    GM2019 GN2018 LB2019 MD2021 MW2024 ///
    ML2023 MR2019 MZ2022 NG2018 NG2024 ///
    RW2019 ZM2018

foreach sid of local no_male_anthro {
    replace husband_data_note = ///
        "No husband estimate: the audited PR/HMR file contains no usable adult male anthropometry (hb13/hb40 absent or entirely empty)." ///
        if survey_id=="`sid'"
}

* Bangladesh 2022 has files, but the wife record does not provide usable husband
* household line linkage under v034.
replace husband_data_note = ///
    "No husband estimate: Bangladesh 2022 has PR/HMR and HR files, but currently married pregnant wives have no usable positive v034 husband line number, so husbands cannot be linked with the standard IR-to-PR key." ///
    if survey_id=="BD2022"

* Nepal 2022 links husbands, but male BMI is not measured.
replace husband_data_note = ///
    "No husband estimate: Nepal 2022 husbands link successfully, but the PR/HMR contains no usable measured adult male BMI." ///
    if survey_id=="NP2022"

* Senegal did not produce a usable women's estimate in the current pipeline and
* no husband PR/HR paths were included.
replace husband_data_note = ///
    "No husband estimate: no corresponding husband PR/HMR and HR paths were included; the women's prepregnancy estimate is also unavailable in the current pipeline." ///
    if inlist(survey_id,"SN2019","SN2023")

* Safety fallback: no missing husband estimate may remain unexplained.
replace husband_data_note = ///
    "No husband estimate: this survey-year was not successfully included in the husband-analysis manifest; review PR/HMR and HR availability and male anthropometry variables." ///
    if husband_data_note=="" ///
    & (missing(husband_underweight_direct) | ///
       missing(husband_underweight_reweighted))

********************************************************************************
* 6. COMBINE ALL NOTES
********************************************************************************

foreach v in notes_women notes_direct notes_reweighted {
    capture confirm variable `v'
    if _rc gen str200 `v' = ""
    replace `v' = "" if missing(`v')
}

gen str800 combined_notes = ""

replace combined_notes = trim(notes_women) if notes_women!=""
replace combined_notes = trim(combined_notes + " " + notes_direct) ///
    if notes_direct!=""
replace combined_notes = trim(combined_notes + " " + notes_reweighted) ///
    if notes_reweighted!=""
replace combined_notes = trim(combined_notes + " " + husband_data_note) ///
    if husband_data_note!=""

* Final guardrail.
replace combined_notes = ///
    "Missing husband estimate; see husband-data diagnostics." ///
    if combined_notes=="" ///
    & (missing(husband_underweight_direct) | ///
       missing(husband_underweight_reweighted))

********************************************************************************
* 7. ORDER AND EXPORT
********************************************************************************

order survey_id country survey_year ///
    pp_underweight ///
    husband_underweight_direct ///
    husband_underweight_reweighted ///
    combined_notes ///
    husband_data_note ///
    n_pregnant_women n_nonpregnant_women ///
    n_nonpregnant_used_women effective_n_women ///
    pct_preg_dropped_unweighted ///
    n_pregnant_direct ///
    n_husband_line_reported n_husband_matched ///
    pct_husband_not_in_household pct_line_reported_matched ///
    n_measurement_applicable_direct n_husband_measured_direct ///
    pct_measured_direct pct_not_present_direct ///
    pct_refused_direct pct_other_direct ///
    n_pregnant_reweighted n_nonpregnant_reweighted ///
    n_nonpreg_husband_line_reported n_nonpreg_husband_matched ///
    pct_nonpreg_matched ///
    n_measure_app_rew n_husband_measured_rew ///
    pct_measured_rew pct_not_present_rew ///
    pct_refused_rew pct_other_rew ///
    n_husbands_used pct_pregnant_dropped effective_n_rew

sort country survey_year

format pp_underweight ///
    husband_underweight_direct ///
    husband_underweight_reweighted %9.4f

format pct_* %9.2f
format effective_n_women effective_n_rew %12.1f

save "$output_dir/04_combined_underweight_results.dta", replace
export delimited using ///
    "$output_dir/04_combined_underweight_results.csv", replace

display as result ///
    "Created: $output_dir/04_combined_underweight_results.csv"
********************************************************************************
