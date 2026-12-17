********************************************************************************
* 010_assemble_ssa_data_v3.do
*
* Purpose:
*   1. Load and stack the 28 DHS Individual Recode files.
*   2. Keep only variables needed for prepregnancy-underweight reweighting,
*      country identification, and survey design.
*   3. Construct harmonized analysis variables.
*
* Output:
*   /Users/sidhpandit/Desktop/data/ssa individual recodes/ssa_ir_assembled.dta
********************************************************************************

clear all
set more off
version 17

* Some DHS IR files contain more than 7,000 variables. Stata must be able to
* read the file header even when use specifies a small varlist. This raises the
* allowable header size; only the variables listed below are loaded into memory.
set maxvar 32767

* ------------------------------------------------------------------------------
* Paths
* ------------------------------------------------------------------------------

global ssa_root "/Users/sidhpandit/Desktop/data/ssa individual recodes"
global ssa_out  "$ssa_root"

* ------------------------------------------------------------------------------
* Survey manifest
* Keep both older rounds for Nigeria and Senegal for now. A later analysis file
* can designate the latest round for the primary regional cross-section.
* ------------------------------------------------------------------------------

tempfile manifest
clear
input str2 country_code str24 country int survey_year str45 folder str16 filename
"AO" "Angola"        2023 "AOIR81DT - angola 2023 IR"          "AOIR81FL.dta"
"BF" "Burkina Faso"  2021 "BFIR81DT - burkina faso 2021 IR"    "BFIR81FL.DTA"
"BJ" "Benin"         2018 "BJIR71DT - benin 2018 IR"           "BJIR71FL.DTA"
"BU" "Burundi"       2016 "BUIR71DT - burundi 2016 IR"         "BUIR71FL.DTA"
"CD" "DR Congo"      2023 "CDIR81DT - congo dr 2023"           "CDIR81FL.dta"
"CI" "Cote d'Ivoire" 2021 "CIIR81DT - cote divoire 2021"       "CIIR81FL.DTA"
"CM" "Cameroon"      2018 "CMIR71DT - cameroon 2018"           "CMIR71FL.DTA"
"ET" "Ethiopia"      2024 "ETIR8ADT - ethiopia 2024"           "ETIR8AFL.dta"
"GA" "Gabon"         2019 "GAIR71DT - gabon 2019"              "GAIR71FL.DTA"
"GH" "Ghana"         2022 "GHIR8CDT - ghana 2022"              "GHIR8CFL.DTA"
"GM" "Gambia"        2019 "GMIR81DT - gambia 2019"             "GMIR81FL.DTA"
"GN" "Guinea"        2018 "GNIR71DT - guinea 2018"             "GNIR71FL.DTA"
"KE" "Kenya"         2022 "KEIR8CDT - kenya 2022"              "KEIR8CFL.DTA"
"LB" "Liberia"       2019 "LBIR7ADT - liberia 2019"            "LBIR7AFL.DTA"
"LS" "Lesotho"       2023 "LSIR81DT - lesotho 2023"            "LSIR81FL.DTA"
"MD" "Madagascar"    2021 "MDIR81DT - madagascar 2021"         "MDIR81FL.DTA"
"ML" "Mali"          2023 "MLIR8ADT - mali 2023"               "MLIR8AFL.dta"
"MR" "Mauritania"    2019 "MRIR71DT - mauritiania 2019"        "MRIR71FL.DTA"
"MW" "Malawi"        2024 "MWIR81DT - malawi 2024"             "MWIR81FL.dta"
"MZ" "Mozambique"    2022 "MZIR81DT - mozambique 2022"         "MZIR81FL.DTA"
"NG" "Nigeria"       2018 "NGIR7BDT - nigeria 2018"            "NGIR7BFL.DTA"
"NG" "Nigeria"       2024 "NGIR8BDT - nigeria 2024"            "NGIR8BFL.dta"
"RW" "Rwanda"        2019 "RWIR81DT - rwanda 2019"             "RWIR81FL.DTA"
"SL" "Sierra Leone"  2019 "SLIR7ADT - sierra leone 2019"       "SLIR7AFL.DTA"
"SN" "Senegal"       2019 "SNIR8BDT - senegal 2019"            "SNIR8BFL.DTA"
"SN" "Senegal"       2023 "SNIR8SDT - senegal 2023"            "SNIR8SFL.DTA"
"TZ" "Tanzania"      2022 "TZIR82DT - tanzania 2022"           "TZIR82FL.DTA"
"ZM" "Zambia"        2018 "ZMIR71DT - zambia 2018"             "ZMIR71FL.DTA"
end

gen str8 survey_id = country_code + string(survey_year)
order survey_id country_code country survey_year folder filename
isid survey_id
save `manifest', replace

* ------------------------------------------------------------------------------
* Stack surveys
* ------------------------------------------------------------------------------

use `manifest', clear
local nsurveys = _N

tempfile combined
local first = 1

forvalues i = 1/`nsurveys' {

    * Reload the manifest before reading row i. The prior iteration replaced
    * memory with the DHS respondent file.
    quietly use `manifest', clear

    quietly {
        local ccode  = country_code[`i']
        local cname  = country[`i']
        local syear  = survey_year[`i']
        local sid    = survey_id[`i']
        local folder = folder[`i']
        local file   = filename[`i']
    }

    noisily display as text _newline(1) ///
        "Loading `sid': `cname' `syear'"

    local filepath "$ssa_root/`folder'/`file'"

    capture confirm file `"`filepath'"'
    if _rc {
        noisily display as error "FILE NOT FOUND: `filepath'"
        exit 601
    }

    * IMPORTANT: the varlist comes BEFORE using, so only these variables load.
    capture noisily use ///
        v000 v001 v002 v003 v005 ///
        v012 v025 v106 v202 v204 ///
        v213 v214 v215 v445 v501 ///
        v021 v022 v023 v024 ///
        using `"`filepath'"', clear
    if _rc {
        noisily display as error ///
            "Could not load the required variables from survey `sid'."
        noisily display as error ///
            "Check the filename and whether every variable in loadvars exists."
        exit _rc
    }

    * Survey identifiers created by us.
    gen str2  country_code = "`ccode'"
    gen str24 country      = "`cname'"
    gen int   survey_year  = `syear'
    gen str8  survey_id    = "`sid'"

    * DHS woman's sample weight. Keep the original integer and a scaled version.
    gen double wt = v005 / 1000000
    label variable wt "DHS woman sample weight (v005/1,000,000)"

    * Age groups used in the India reweighting.
    gen byte agebin = .
    replace agebin = 1 if inrange(v012,15,19)
    replace agebin = 2 if inrange(v012,20,24)
    replace agebin = 3 if inrange(v012,25,29)
    replace agebin = 4 if inrange(v012,30,49)
    label define agebin_lbl 1 "15-19" 2 "20-24" 3 "25-29" 4 "30-49", replace
    label values agebin agebin_lbl
    label variable agebin "Age category"

    * Residence: v025 = 1 urban, 2 rural.
    gen byte rural = .
    replace rural = 0 if v025 == 1
    replace rural = 1 if v025 == 2
    label define rural_lbl 0 "Urban" 1 "Rural", replace
    label values rural rural_lbl
    label variable rural "Rural residence"

    * Lower education: none or primary versus secondary or higher.
    gen byte less_edu = .
    replace less_edu = 1 if inlist(v106,0,1)
    replace less_edu = 0 if inlist(v106,2,3)
    label define less_edu_lbl 0 "Secondary or higher" 1 "None or primary", replace
    label values less_edu less_edu_lbl
    label variable less_edu "No education or primary education"

    * No living son: v202 sons at home; v204 sons elsewhere.
    gen byte hasboy = .
    replace hasboy = 0 if v202 == 0 & v204 == 0
    replace hasboy = 1 if ///
        (inrange(v202,1,90)) | (inrange(v204,1,90))

    gen byte noboy = 1 - hasboy if !missing(hasboy)
    label define noboy_lbl 0 "Has a living son" 1 "No living son", replace
    label values noboy noboy_lbl
    label variable noboy "Has no living son"

    * Current union status: v501 = 1 married, 2 living together.
    gen byte inunion = .
    replace inunion = 1 if inlist(v501,1,2)
    replace inunion = 0 if inlist(v501,0,3,4,5)
    label define inunion_lbl 0 "Not currently in union" 1 "Married or cohabiting", replace
    label values inunion inunion_lbl
    label variable inunion "Currently married or cohabiting"

    * Gestational duration. Follow the India approach: derive months since the
    * last menstrual period from v215, and use self-reported v214 when needed.
    gen byte moperiod = .
    replace moperiod = 1  if inrange(v215,101,128)
    replace moperiod = 2  if inrange(v215,129,156)
    replace moperiod = 3  if inrange(v215,157,184)
    replace moperiod = 4  if inrange(v215,185,198)
    replace moperiod = 1  if inrange(v215,201,204)
    replace moperiod = 2  if inrange(v215,205,208)
    replace moperiod = 3  if inrange(v215,209,213)
    replace moperiod = 1  if v215 == 301
    replace moperiod = 2  if v215 == 302
    replace moperiod = 3  if v215 == 303
    replace moperiod = 4  if v215 == 304
    replace moperiod = 5  if v215 == 305
    replace moperiod = 6  if v215 == 306
    replace moperiod = 7  if v215 == 307
    replace moperiod = 8  if v215 == 308
    replace moperiod = 9  if v215 == 309
    replace moperiod = 10 if v215 == 310
    replace moperiod = 11 if v215 == 311

    gen byte gestdur = moperiod if v213 == 1
    replace gestdur = v214 if v213 == 1 & missing(gestdur) & inrange(v214,1,11)
    label variable gestdur "Gestational duration in months"

    * Pregnant comparison group requires at least three months' gestation.
    * Women pregnant for <3 months or with unknown duration are excluded from
    * both sides of the reweighting comparison.
    gen byte preg = .
    replace preg = 0 if v213 == 0
    replace preg = 1 if v213 == 1 & gestdur >= 3 & !missing(gestdur)
    label define preg_lbl 0 "Not pregnant" 1 "Pregnant, 3+ months", replace
    label values preg preg_lbl
    label variable preg "Pregnancy group used for reweighting"

    * BMI: DHS v445 is BMI multiplied by 100. Codes 9998/9999 are nonvalid.
    gen double bmi = v445 / 100 if v445 < 9998 & !missing(v445)
    replace bmi = . if bmi < 10 | bmi > 70
    label variable bmi "Body mass index (kg/m^2)"

    gen byte underweight = bmi < 18.5 if !missing(bmi)
    label define underweight_lbl 0 "BMI 18.5 or above" 1 "BMI below 18.5", replace
    label values underweight underweight_lbl
    label variable underweight "Underweight (BMI <18.5)"

    * Identify latest country survey for the primary contemporary cross-section.
    gen byte latest_survey = 1
    replace latest_survey = 0 if survey_id == "NG2018"
    replace latest_survey = 0 if survey_id == "SN2019"
    label variable latest_survey "Latest included survey for each country"

    * Create globally unique design identifiers after stacking.
    capture confirm variable v021
    if !_rc egen long psu_id = group(survey_id v021)
    else {
        capture confirm variable v001
        if !_rc egen long psu_id = group(survey_id v001)
    }

    capture confirm variable v023
    if !_rc egen long strata_id = group(survey_id v023)
    else {
        capture confirm variable v022
        if !_rc egen long strata_id = group(survey_id v022)
        else {
            capture confirm variable v024
            if !_rc egen long strata_id = group(survey_id v024 v025)
        }
    }

    order survey_id country_code country survey_year latest_survey ///
        wt v005 v012 agebin v025 rural v106 less_edu ///
        v202 v204 hasboy noboy v501 inunion ///
        v213 v214 v215 moperiod gestdur preg ///
        v445 bmi underweight

    compress

    if `first' {
        save `combined', replace
        local first = 0
    }
    else {
        append using `combined'
        save `combined', replace
    }
}

* ------------------------------------------------------------------------------
* Final checks and output
* ------------------------------------------------------------------------------

use `combined', clear
sort survey_id

isid survey_id v001 v002 v003, sort

assert inlist(preg,0,1,.)
assert inlist(rural,0,1,.)
assert inlist(less_edu,0,1,.)
assert inlist(noboy,0,1,.)
assert inlist(inunion,0,1,.)
assert inlist(underweight,0,1,.)

label data "Stacked SSA DHS IR data for prepregnancy-underweight analysis"
notes: Created by 010_assemble_ssa_data_v3.do
notes: Pregnant women with gestation below 3 months or unknown duration have preg missing.
notes: Main regional cross-section should use latest_survey==1.

save "$ssa_out/ssa_ir_assembled.dta", replace

* Compact assembly diagnostics.
preserve
gen byte flag_nonpreg = preg == 0
gen byte flag_preg3plus = preg == 1
gen byte flag_valid_bmi = !missing(bmi)
gen byte flag_nonpreg_valid_bmi = preg == 0 & !missing(bmi)

collapse ///
    (count) n_records = v005 ///
    (sum) n_nonpreg = flag_nonpreg ///
          n_preg3plus = flag_preg3plus ///
          n_valid_bmi = flag_valid_bmi ///
          n_nonpreg_valid_bmi = flag_nonpreg_valid_bmi, ///
    by(survey_id country country_code survey_year latest_survey)

sort country survey_year
save "$ssa_out/ssa_ir_assembly_diagnostics.dta", replace
export delimited using "$ssa_out/ssa_ir_assembly_diagnostics.csv", replace
list, noobs abbreviate(20)
restore

display as result _newline(1) "Assembly complete."
display as result "Saved: $ssa_out/ssa_ir_assembled.dta"
display as result "Saved: $ssa_out/ssa_ir_assembly_diagnostics.csv"
********************************************************************************
