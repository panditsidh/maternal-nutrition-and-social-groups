********************************************************************************
* india_nfhs5_pregnant_womens_husbands_underweight.do
*
* PURPOSE
*   Estimate underweight prevalence among husbands of currently pregnant women
*   in India NFHS-5, with a design-based 95% confidence interval.
*
* LINKAGE
*   IR wife:     v000 v001 v002 v034
*   PR/HMR man:  hv000 hv001 hv002 hvidx
*
* OUTCOME
*   Husband underweight: BMI < 18.5
*   BMI is taken from hb40 and divided by 100.
*
* SURVEY DESIGN
*   PSU:      hv021
*   Strata:   hv022
*   Weight:   shmweight
*
* IMPORTANT
*   The full male HMR sample is retained for variance estimation. Husbands of
*   currently pregnant women with valid BMI and a positive male-subsample
*   weight are marked as the analysis subpopulation.
*
* OUTPUT
*   india_nfhs5_pregnant_husbands_underweight.csv
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 1. FILE PATHS
********************************************************************************
//
// * Edit these if your globals are not already defined.
// * global nfhs5ir  "/path/to/IAIR7EFL.DTA"
// * global nfhs5hmr "/path/to/IAPR7EFL.DTA"
// * global out      "/path/to/output"
//
// capture confirm global nfhs5ir
// if _rc {
//     display as error "Global nfhs5ir is not defined."
//     exit 198
// }
//
// capture confirm global nfhs5hmr
// if _rc {
//     display as error "Global nfhs5hmr is not defined."
//     exit 198
// }
//
// capture confirm global out
// if _rc {
//     global out "."
// }
//
// capture mkdir "$out"

********************************************************************************
* 2. BUILD UNIQUE HUSBAND KEYS FROM CURRENTLY PREGNANT WOMEN
********************************************************************************

use "$nfhs5ir", clear

foreach required in v000 v001 v002 v034 v213 {
    capture confirm variable `required'
    if _rc {
        display as error "Required IR variable `required' not found."
        exit 111
    }
}

quietly count if v213==1
local n_pregnant_all = r(N)

keep if v213==1

quietly count if v034>0 & v034<.
local n_pregnant_with_husband_line = r(N)

keep if v034>0 & v034<.

keep v000 v001 v002 v034

* One husband may theoretically link to more than one pregnant wife.
* Keep one key per unique husband for prevalence estimation.
duplicates tag v000 v001 v002 v034, gen(n_other_preg_wives)
gen byte multiple_pregnant_wives = n_other_preg_wives>0

bysort v000 v001 v002 v034: keep if _n==1
gen byte husband_of_pregnant_woman = 1

tempfile husband_keys
save `husband_keys', replace

********************************************************************************
* 3. PREPARE FULL MALE HMR SAMPLE
********************************************************************************

use "$nfhs5hmr", clear

foreach required in hv000 hv001 hv002 hvidx hv104 ///
                    hb40 hv021 hv022 shmweight {
    capture confirm variable `required'
    if _rc {
        display as error "Required HMR variable `required' not found."
        exit 111
    }
}

keep if hv104==1

* Clean husband's BMI.
gen double husband_bmi = hb40/100 ///
    if !inlist(hb40, 9996, 9997, 9998, 9999) ///
    & hb40<.

replace husband_bmi=. if husband_bmi<10 | husband_bmi>70

gen byte husband_underweight = ///
    husband_bmi<18.5 if !missing(husband_bmi)

* Male-subsample household weight.
gen double husband_sample_weight = shmweight/1000000 ///
    if shmweight>0 & shmweight<.

* Rename identifiers to match the IR husband keys.
rename hv000 v000
rename hv001 v001
rename hv002 v002
rename hvidx v034

isid v000 v001 v002 v034

merge 1:1 v000 v001 v002 v034 using `husband_keys', ///
    gen(_merge_husband_key)

replace husband_of_pregnant_woman=0 ///
    if missing(husband_of_pregnant_woman)

********************************************************************************
* 4. DEFINE ANALYSIS SUBPOPULATION
********************************************************************************

gen byte husband_analysis = ///
    husband_of_pregnant_woman==1 ///
    & !missing(husband_underweight) ///
    & husband_sample_weight>0 & husband_sample_weight<. ///
    & !missing(hv021,hv022)

quietly count if husband_of_pregnant_woman==1
local n_unique_husbands_matched = r(N)

quietly count if husband_analysis==1
local n_husbands_valid_bmi = r(N)

egen byte tag_psu = tag(hv021) if husband_analysis==1
quietly count if tag_psu==1
local n_analysis_psus = r(N)

egen byte tag_stratum = tag(hv022) if husband_analysis==1
quietly count if tag_stratum==1
local n_analysis_strata = r(N)

********************************************************************************
* 5. SURVEY-WEIGHTED MEAN AND 95% CONFIDENCE INTERVAL
********************************************************************************

svyset hv021 [pw=husband_sample_weight], ///
    strata(hv022) ///
    vce(linearized) ///
    singleunit(centered)

svy, subpop(husband_analysis): mean husband_underweight

matrix T = r(table)

local mean = 100*T[1,1]
local se   = 100*T[2,1]
local ll   = 100*T[5,1]
local ul   = 100*T[6,1]
local df   =     T[7,1]

********************************************************************************
* 6. DISPLAY RESULTS
********************************************************************************

display _newline
display as result "India NFHS-5: husbands of currently pregnant women"
display as text "Currently pregnant women: `n_pregnant_all'"
display as text "Pregnant women with positive husband line: `n_pregnant_with_husband_line'"
display as text "Unique husbands matched in HMR: `n_unique_husbands_matched'"
display as text "Matched husbands with valid BMI and weight: `n_husbands_valid_bmi'"
display as text "Analysis PSUs: `n_analysis_psus'"
display as text "Analysis strata: `n_analysis_strata'"
display as result "Underweight prevalence (%): `mean'"
display as result "Standard error (percentage points): `se'"
display as result "95% confidence interval: [`ll', `ul']"
display as text "Design degrees of freedom: `df'"

********************************************************************************
* 7. EXPORT ONE-ROW CSV
********************************************************************************

clear
set obs 1

gen str20 survey_id = "India_NFHS5"
gen str20 country = "India"
gen str20 population = "Pregnant women's husbands"

gen long n_pregnant_all = `n_pregnant_all'
gen long n_preg_husb_line = `n_pregnant_with_husband_line'
gen long n_unique_husb_match = `n_unique_husbands_matched'
gen long n_husb_valid_bmi = `n_husbands_valid_bmi'
gen long n_analysis_psus = `n_analysis_psus'
gen long n_analysis_strata = `n_analysis_strata'

gen double husband_underweight_percent = `mean'
gen double husband_underweight_se = `se'
gen double husband_underweight_ci_low = `ll'
gen double husband_underweight_ci_high = `ul'
gen double design_df = `df'

gen str20 weight_variable = "shmweight"
gen str20 psu_variable = "hv021"
gen str20 strata_variable = "hv022"

format husband_underweight_percent %9.2f
format husband_underweight_se %9.2f
format husband_underweight_ci_low %9.2f
format husband_underweight_ci_high %9.2f
format design_df %12.0f

export delimited using ///
    "$out/india_nfhs5_pregnant_husbands_underweight.csv", replace

save ///
    "$out/india_nfhs5_pregnant_husbands_underweight.dta", replace

display _newline
display as result "Saved:"
display as text "$out/india_nfhs5_pregnant_husbands_underweight.csv"
********************************************************************************
