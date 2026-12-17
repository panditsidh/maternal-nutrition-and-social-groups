********************************************************************************
* 061_multicountry_reweighting_specifications.do
*
* PURPOSE
*   For every listed DHS/NFHS survey:
*     1. Locate and open the IR file.
*     2. Restrict to women ages 15-49.
*     3. Apply the same pregnancy definition used in the India analysis:
*          - nonpregnant: v213==0
*          - pregnant target: v213==1 and gestational duration >=3 months
*          - women pregnant <3 months or with unknown duration are excluded
*     4. Construct BMI, underweight, agebin2, parity_bs, rural residence,
*        low education, union status, and wealth quintile.
*     5. Estimate prepregnancy underweight under five specifications.
*     6. Report the UNWEIGHTED percentage of pregnant women dropped because:
*          a. at least one matching variable is missing, or
*          b. their cell contains no nonpregnant women.
*
* FINAL SPECIFICATION
*   agebin2 + parity_bs + rural + less_edu + inunion
*
* OUTPUT
*   01_women_pp_underweight_results.csv
*
* NOTES
*   - Estimates use v005 unless a survey is separately rerun with a required
*     module-specific weight. South Africa remains provisional in this IR-file
*     run because its Adult Health analysis should ultimately use SWEIGHT.
*   - Senegal 2019/2023 and Zambia 2018 are expected to have no usable BMI.
*   - Confidence intervals are intentionally deferred.
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"
capture mkdir "$output_dir"

********************************************************************************
* 0. SURVEY MANIFEST
********************************************************************************

tempfile manifest
clear

input ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    str244 source_path

"AO2023"    "Angola"         2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/AOIR81DT - angola 2023 IR"
"BF2021"    "Burkina Faso"   2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BFIR81DT - burkina faso 2021 IR"
"BJ2018"    "Benin"          2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BJIR71DT - benin 2018 IR"
"BU2016"    "Burundi"        2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BUIR71DT - burundi 2016 IR"
"CD2023"    "DR Congo"       2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CDIR81DT - congo dr 2023"
"CI2021"    "Cote d'Ivoire"  2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CIIR81DT - cote divoire 2021"
"CM2018"    "Cameroon"       2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CMIR71DT - cameroon 2018"
"ET2024"    "Ethiopia"       2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ETIR8ADT - ethiopia 2024"
"GA2019"    "Gabon"          2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GAIR71DT - gabon 2019"
"GH2014"    "Ghana"          2014 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR72DT - ghana 2014"
"GH2022"    "Ghana"          2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR8CDT - ghana 2022"
"GM2019"    "Gambia"         2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GMIR81DT - gambia 2019"
"GN2018"    "Guinea"         2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GNIR71DT - guinea 2018"
"KE2014"    "Kenya"          2014 "/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR72DT - kenya 2014"
"KE2022"    "Kenya"          2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR8CDT - kenya 2022"
"LB2019"    "Liberia"        2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/LBIR7ADT - liberia 2019"
"LS2023"    "Lesotho"        2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/LSIR81DT - lesotho 2023"
"MD2021"    "Madagascar"     2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MDIR81DT - madagascar 2021"
"ML2023"    "Mali"           2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MLIR8ADT - mali 2023"
"MR2019"    "Mauritania"     2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MRIR71DT - mauritiania 2019"
"MW2024"    "Malawi"         2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MWIR81DT - malawi 2024"
"MZ2022"    "Mozambique"     2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MZIR81DT - mozambique 2022"
"NG2018"    "Nigeria"        2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/NGIR7BDT - nigeria 2018"
"NG2024"    "Nigeria"        2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/NGIR8BDT - nigeria 2024"
"RW2019"    "Rwanda"         2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/RWIR81DT - rwanda 2019"
"SL2019"    "Sierra Leone"   2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SLIR7ADT - sierra leone 2019"
"SN2019"    "Senegal"        2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SNIR8BDT - senegal 2019"
"SN2023"    "Senegal"        2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SNIR8SDT - senegal 2023"
"TZ2022"    "Tanzania"       2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/TZIR82DT - tanzania 2022"
"UG2016"    "Uganda"         2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/UGIR7BDT - uganda 2016 ir"
"ZA2016"    "South Africa"   2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ZAIR71DT - south africa 2016"
"ZM2018"    "Zambia"         2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ZMIR71DT - zambia 2018"
"BD2017_18" "Bangladesh"     2018 "/Users/sidhpandit/Desktop/data/asia individual recodes/BDIR7RDT - bangladesh 2017-18 ir"
"BD2022"    "Bangladesh"     2022 "/Users/sidhpandit/Desktop/data/asia individual recodes/BDIR81DT - bangladesh 2022 ir"
"NP2016"    "Nepal"          2016 "/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR7HDT - nepal 2016 ir"
"NP2022"    "Nepal"          2022 "/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR82DT - nepal 2022 ir"
"IA2019_21" "India"          2021 "/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA"
end

save `manifest', replace
local nsurveys = _N

********************************************************************************
* 1. OUTPUT POSTFILES
********************************************************************************

tempname summarypost specpost auditpost
tempfile summarydata specdata auditdata

postfile `summarypost' ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    str244 filepath ///
    str45 analysis_status ///
    long n_total_15_49 ///
    long n_nonpreg ///
    long n_preg_3plus ///
    long n_preg_under3_or_unknown ///
    long n_nonpreg_valid_bmi ///
    double raw_nonpreg_underweight ///
    long n_v447_measured ///
    long n_v447_notpresent ///
    long n_v447_refused ///
    long n_v447_other ///
    long n_v447_nomeasurement ///
    long n_v447_missingcode ///
    long n_v447_notapplicable ///
    double pct_v447_measured ///
    using `summarydata', replace

postfile `specpost' ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    byte specification ///
    str35 specification_name ///
    str100 matching_variables ///
    long n_preg_total ///
    long n_preg_complete ///
    long n_preg_missing_matchvars ///
    long n_preg_pregonly_cell ///
    long n_preg_dropped ///
    double pct_preg_dropped_unweighted ///
    long n_nonpreg_complete ///
    long n_nonpreg_bmi_used ///
    long n_supported_cells ///
    double pp_underweight ///
    double max_reweight ///
    double p99_reweight ///
    double effective_n ///
    using `specdata', replace

postfile `auditpost' ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    str20 variable ///
    byte present ///
    long n_nonmissing ///
    double pct_missing ///
    double min_value ///
    double max_value ///
    byte coding_ok ///
    str100 expected ///
    str244 observed_or_note ///
    using `auditdata', replace

********************************************************************************
* 2. VARIABLES TO LOAD AND AUDIT
********************************************************************************

local rawvars ///
    v000 v001 v005 v008 v012 v024 v025 v106 v190 ///
    v201 v202 v204 v213 v214 v215 v419 ///
    v437 v438 v445 v447 v501 b3_01

local essential_required v005 v012 v213 v445 v201 v008 b3_01

********************************************************************************
* 3. LOOP THROUGH SURVEYS
********************************************************************************

forvalues s = 1/`nsurveys' {

    quietly use `manifest', clear

    local survey_id   = survey_id[`s']
    local country     = country[`s']
    local survey_year = survey_year[`s']
    local source_path = source_path[`s']

    display _newline
    display as text "============================================================"
    display as result "`survey_id': `country' (`survey_year')"
    display as text "============================================================"

    ***************************************************************************
    * 3A. LOCATE THE IR FILE
    ***************************************************************************

    local filepath ""
    local source_lower = lower(`"`source_path'"')

    if substr(`"`source_lower'"',-4,4) == ".dta" {

        capture confirm file `"`source_path'"'

        if !_rc {
            local filepath `"`source_path'"'
        }
        else {
            display as error "Direct .dta file not found: `source_path'"
            continue
        }
    }
    else {

        local foundfiles : dir `"`source_path'"' files "*IR*FL.DTA"
        if `"`foundfiles'"' == "" {
            local foundfiles : dir `"`source_path'"' files "*IR*FL.dta"
        }

        local nfound : word count `foundfiles'

        if `nfound' == 1 {
            local datafile : word 1 of `foundfiles'
            local datafile = subinstr(`"`datafile'"',`"""',"",.)
            local filepath `"`source_path'/`datafile'"'
        }
        else {
            display as error ///
                "Expected one IR file in `source_path'; found `nfound'."
            continue
        }
    }

    capture confirm file `"`filepath'"'
    if _rc {
        display as error "Resolved file is not readable: `filepath'"
        continue
    }

    display as text `"Using data file: `filepath'"'

    ***************************************************************************
    * 3B. DETERMINE WHICH VARIABLES EXIST, THEN LOAD THEM
    ***************************************************************************

    local loadvars ""
    local missing_essential ""

    foreach var of local rawvars {

        capture quietly describe `var' using `"`filepath'"'

        if !_rc {
            local loadvars "`loadvars' `var'"
        }
        else {
            local required : list var in essential_required
            if `required' {
                local missing_essential "`missing_essential' `var'"
            }
        }
    }

    capture noisily use `loadvars' using `"`filepath'"', clear
    if _rc {
        display as error "Could not load selected variables."
        continue
    }

    * Ensure the analytic universe is comparable across surveys.
    keep if inrange(v012,15,49)
    local n_total = _N

    ***************************************************************************
    * 3C. VARIABLE AUDIT
    ***************************************************************************

    foreach var of local rawvars {

        capture confirm variable `var'

        if _rc {
            local expected ""
            if "`var'"=="v005"  local expected "positive women's sample weight"
            if "`var'"=="v012"  local expected "age 15-49"
            if "`var'"=="v025"  local expected "1 urban; 2 rural"
            if "`var'"=="v106"  local expected "0 none; 1 primary; 2 secondary; 3 higher"
            if "`var'"=="v190"  local expected "wealth quintile 1-5"
            if "`var'"=="v201"  local expected "total children ever born"
            if "`var'"=="v213"  local expected "0 not pregnant; 1 pregnant"
            if "`var'"=="v445"  local expected "BMI x100"
            if "`var'"=="v501"  local expected "marital/union status"
            if "`var'"=="b3_01" local expected "most recent birth date; structurally missing if no births"

            post `auditpost' ///
                ("`survey_id'") ("`country'") (`survey_year') ///
                ("`var'") (0) (0) (100) (.) (.) (0) ///
                ("`expected'") ("VARIABLE ABSENT")

            continue
        }

        quietly count if !missing(`var')
        local n_nonmissing = r(N)
        local pct_missing = 100*(`n_total'-`n_nonmissing')/`n_total'

        local min_value = .
        local max_value = .
        local coding_ok = 1
        local expected ""
        local note ""

        capture confirm numeric variable `var'
        if _rc {
            local note "present but not numeric"
            * v000 is expected to be a string.
            if "`var'" != "v000" local coding_ok = 0
        }
        else {
            quietly summarize `var' if !missing(`var')
            if r(N)>0 {
                local min_value = r(min)
                local max_value = r(max)
            }

            local categorical "v025 v106 v190 v213 v447 v501"
            local showlevels : list var in categorical
            if `showlevels' {
                capture quietly levelsof `var', local(levels) missing
                if !_rc local note "observed codes: `levels'"
            }
        }

        if "`var'"=="v005" {
            local expected "positive women's sample weight"
            quietly count if !missing(v005) & v005<0
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v012" {
            local expected "age 15-49"
            quietly count if !missing(v012) & !inrange(v012,15,49)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v025" {
            local expected "1 urban; 2 rural"
            quietly count if !missing(v025) & !inlist(v025,1,2)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v106" {
            local expected "0 none; 1 primary; 2 secondary; 3 higher; 9 missing"
            quietly count if !missing(v106) & !inlist(v106,0,1,2,3,9)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v190" {
            local expected "wealth quintile 1-5"
            quietly count if !missing(v190) & !inrange(v190,1,5)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v213" {
            local expected "0 not pregnant; 1 pregnant; 8/9 unknown"
            quietly count if !missing(v213) & !inlist(v213,0,1,8,9)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v501" {
            local expected "0 never; 1 married; 2 cohabiting; 3-6 formerly in union"
            quietly count if !missing(v501) & !inlist(v501,0,1,2,3,4,5,6,9)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v445" {
            local expected "BMI x100; 9998/9999 special missing"
            quietly count if !missing(v445) & ///
                !inrange(v445,1000,7000) & !inlist(v445,9998,9999)
            if r(N)>0 local coding_ok = 0
        }

        if "`var'"=="v201"  local expected "total children ever born; 0 means no births"
        if "`var'"=="b3_01" local expected "most recent birth CMC; structurally missing if no births"
        if "`var'"=="v447"  local expected "height/weight measurement-result code"
        if "`var'"=="v419"  local expected "height/weight roster entries"
        if "`var'"=="v000"  local expected "DHS survey identifier; string is acceptable"
        if "`var'"=="v001"  local expected "cluster identifier"
        if "`var'"=="v008"  local expected "interview date in century-month code"
        if "`var'"=="v202"  local expected "living sons at home"
        if "`var'"=="v204"  local expected "living sons elsewhere"
        if "`var'"=="v214"  local expected "self-reported months pregnant"
        if "`var'"=="v215"  local expected "time since last menstrual period"
        if "`var'"=="v437"  local expected "weight x10"
        if "`var'"=="v438"  local expected "height x10"

        if `n_nonmissing'==0 {
            local coding_ok = 0
            local note "`note'; PRESENT BUT ALL VALUES MISSING"
        }

        post `auditpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            ("`var'") (1) (`n_nonmissing') (`pct_missing') ///
            (`min_value') (`max_value') (`coding_ok') ///
            ("`expected'") (`"`note'"')
    }

    ***************************************************************************
    * 3D. STOP IF CORE CONSTRUCTION VARIABLES ARE ABSENT
    ***************************************************************************

    if trim("`missing_essential'") != "" {

        display as error "Missing essential variables: `missing_essential'"

        post `summarypost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (`"`filepath'"') ("missing essential variables") ///
            (`n_total') (.) (.) (.) (.) (.) ///
            (.) (.) (.) (.) (.) (.) (.) (.)

        continue
    }

    ***************************************************************************
    * 3E. INDIA-CONSISTENT PREGNANCY DEFINITION
    ***************************************************************************

    gen double moperiod = .

    capture confirm variable v215
    if !_rc {
        replace moperiod = 1 if inrange(v215,101,128)
        replace moperiod = 2 if inrange(v215,129,156)
        replace moperiod = 3 if inrange(v215,157,184)
        replace moperiod = 4 if inrange(v215,185,198)

        replace moperiod = 1 if inrange(v215,201,204)
        replace moperiod = 2 if inrange(v215,205,208)
        replace moperiod = 3 if inrange(v215,209,213)

        forvalues month=1/11 {
            replace moperiod = `month' if v215==300+`month'
        }
    }

    gen double gestdur = moperiod if v213==1

    capture confirm variable v214
    if !_rc {
        replace gestdur = v214 if v213==1 & missing(gestdur) ///
            & inrange(v214,1,11)
    }

    gen byte preg = .
    replace preg = 0 if v213==0
    replace preg = 1 if v213==1 & gestdur>=3 & !missing(gestdur)

    quietly count if preg==0
    local n_nonpreg = r(N)

    quietly count if preg==1
    local n_preg = r(N)

    quietly count if v213==1 & missing(preg)
    local n_early = r(N)

    ***************************************************************************
    * 3F. OUTCOME AND MATCHING VARIABLES
    ***************************************************************************

    gen double bmi = v445/100 ///
        if !missing(v445) & !inlist(v445,9998,9999)
    replace bmi = . if bmi<10 | bmi>70

    gen byte underweight = bmi<18.5 if !missing(bmi)

    quietly count if preg==0 & !missing(underweight)
    local n_nonpreg_bmi = r(N)

    local raw_uw = .
    quietly summarize underweight [aw=v005] ///
        if preg==0 & !missing(underweight)
    if r(N)>0 local raw_uw = r(mean)

    * One level coarser than agebin3.
    gen byte agebin2 = .
    replace agebin2 = 1 if inrange(v012,15,19)
    replace agebin2 = 2 if inrange(v012,20,24)
    replace agebin2 = 3 if inrange(v012,25,29)
    replace agebin2 = 4 if inrange(v012,30,34)
    replace agebin2 = 5 if inrange(v012,35,49)

    gen byte rural = .
    replace rural = 0 if v025==1
    replace rural = 1 if v025==2

    gen byte less_edu = .
    replace less_edu = 1 if inlist(v106,0,1)
    replace less_edu = 0 if inlist(v106,2,3)

    gen byte inunion = .
    replace inunion = 1 if inlist(v501,1,2)
    replace inunion = 0 if inlist(v501,0,3,4,5,6)

    gen byte wealth = v190 if inrange(v190,1,5)

    * Parity from total children ever born.
    gen byte parity = .
    replace parity = 1 if v201==0
    replace parity = 2 if v201==1
    replace parity = 3 if v201==2
    replace parity = 4 if v201>=3 & !missing(v201)

    * Birth spacing from the most recent birth.
    gen double birth_space = .
    replace birth_space = (v008-b3_01)+9 ///
        if preg==0 & !missing(v008,b3_01)
    replace birth_space = (v008-b3_01)+(9-gestdur) ///
        if preg==1 & !missing(v008,b3_01,gestdur)

    gen byte bs = .
    replace bs = 1 if birth_space<24 & !missing(birth_space)
    replace bs = 2 if inrange(birth_space,24,36)
    replace bs = 3 if birth_space>36 & !missing(birth_space)

    gen byte parity_bs = .
    replace parity_bs = 1 if parity==1

    local category = 2
    foreach p of numlist 2/4 {
        foreach b of numlist 1/3 {
            replace parity_bs = `category' if parity==`p' & bs==`b'
            local ++category
        }
    }

    ***************************************************************************
    * 3G. ANTHROPOMETRY SUMMARY
    ***************************************************************************

    foreach name in measured notpresent refused other nomeasurement ///
        missingcode notapplicable {
        local n_`name' = .
    }
    local pct_measured = .

    capture confirm variable v447
    if !_rc {
        quietly count if v447==0
        local n_measured = r(N)

        quietly count if v447==3
        local n_notpresent = r(N)

        quietly count if v447==4
        local n_refused = r(N)

        quietly count if v447==6
        local n_other = r(N)

        quietly count if v447==7
        local n_nomeasurement = r(N)

        quietly count if v447==9
        local n_missingcode = r(N)

        quietly count if missing(v447)
        local n_notapplicable = r(N)

        if `n_total'>0 {
            local pct_measured = 100*`n_measured'/`n_total'
        }
    }

    local status "success"
    if `n_preg'==0 local status "no eligible pregnant women"
    else if `n_nonpreg_bmi'==0 local status "no usable nonpregnant BMI"
    else if "`survey_id'"=="ZA2016" ///
        local status "provisional: rerun Adult Health with SWEIGHT"

    post `summarypost' ///
        ("`survey_id'") ("`country'") (`survey_year') ///
        (`"`filepath'"') ("`status'") ///
        (`n_total') (`n_nonpreg') (`n_preg') (`n_early') ///
        (`n_nonpreg_bmi') (`raw_uw') ///
        (`n_measured') (`n_notpresent') (`n_refused') ///
        (`n_other') (`n_nomeasurement') (`n_missingcode') ///
        (`n_notapplicable') (`pct_measured')

    ***************************************************************************
    * 3H. FINAL REWEIGHTING SPECIFICATION
    ***************************************************************************

    local binvars "agebin2 parity_bs rural less_edu inunion"
    local k : word count `binvars'

    foreach tmp in complete_spec bin_spec n_preg_bin n_nonpreg_bin ///
        preg_cell_weight nonpreg_cell_weight ///
        transfer_preg transfer_nonpreg ///
        reweightingfxn rw2 {
        capture drop `tmp'
    }

    egen byte complete_spec = rownonmiss(`binvars')
    replace complete_spec = complete_spec==`k'

    egen long bin_spec = group(`binvars') if complete_spec

    bysort bin_spec: egen long n_preg_bin = ///
        total(preg==1) if complete_spec

    bysort bin_spec: egen long n_nonpreg_bin = ///
        total(preg==0) if complete_spec

    quietly count if preg==1
    local n_preg_total = r(N)

    quietly count if preg==1 & complete_spec
    local n_preg_complete = r(N)

    quietly count if preg==1 & !complete_spec
    local n_preg_missing = r(N)

    quietly count if preg==1 & complete_spec & n_nonpreg_bin==0
    local n_preg_only = r(N)

    local n_preg_dropped = `n_preg_missing' + `n_preg_only'
    local pct_dropped = .
    if `n_preg_total'>0 {
        local pct_dropped = 100*`n_preg_dropped'/`n_preg_total'
    }

    quietly count if preg==0
    local n_nonpreg_total = r(N)

    quietly count if preg==0 & complete_spec ///
        & n_preg_bin>0 & n_nonpreg_bin>0 ///
        & !missing(underweight)
    local n_nonpreg_used = r(N)

    egen double preg_cell_weight = total(v005) ///
        if preg==1 & complete_spec, by(bin_spec)

    egen double nonpreg_cell_weight = total(v005) ///
        if preg==0 & complete_spec, by(bin_spec)

    egen double transfer_preg = mean(preg_cell_weight), by(bin_spec)
    egen double transfer_nonpreg = mean(nonpreg_cell_weight), by(bin_spec)

    gen double reweightingfxn = ///
        v005*transfer_preg/transfer_nonpreg ///
        if preg==0 & complete_spec ///
        & n_preg_bin>0 & n_nonpreg_bin>0

    local pp_uw = .
    quietly summarize underweight [aw=reweightingfxn] ///
        if preg==0 & !missing(underweight,reweightingfxn)
    if r(N)>0 local pp_uw = r(mean)

    local effn = .
    quietly summarize reweightingfxn ///
        if !missing(underweight,reweightingfxn)
    if r(N)>0 {
        local sumw = r(sum)
        gen double rw2 = reweightingfxn^2 ///
            if !missing(underweight,reweightingfxn)
        quietly summarize rw2 if !missing(rw2)
        local sumw2 = r(sum)
        if `sumw2'>0 local effn = (`sumw'^2)/`sumw2'
    }

    post `specpost' ///
        ("`survey_id'") ("`country'") (`survey_year') ///
        (3) ("Final specification") ("`binvars'") ///
        (`n_preg_total') (`n_preg_complete') ///
        (`n_preg_missing') (`n_preg_only') ///
        (`n_preg_dropped') (`pct_dropped') ///
        (`n_nonpreg_total') (`n_nonpreg_used') ///
        (.) (`pp_uw') (.) (.) (`effn')
}

********************************************************************************
* 4. EXPORT ONE CLEAN OUTPUT
********************************************************************************

postclose `summarypost'
postclose `specpost'
postclose `auditpost'

use `specdata', clear
keep survey_id country survey_year pp_underweight ///
    n_preg_total n_nonpreg_complete n_nonpreg_bmi_used ///
    pct_preg_dropped_unweighted effective_n

rename n_preg_total n_pregnant
rename n_nonpreg_complete n_nonpregnant
rename n_nonpreg_bmi_used n_nonpregnant_used

gen str80 notes = ""
replace notes = "No usable estimate" if missing(pp_underweight)
replace notes = "South Africa provisional: Adult Health/SWEIGHT needed" ///
    if survey_id=="ZA2016" & !missing(pp_underweight)

order survey_id country survey_year pp_underweight ///
    n_pregnant n_nonpregnant n_nonpregnant_used ///
    pct_preg_dropped_unweighted effective_n notes

sort country survey_year
format pp_underweight %9.4f
format pct_preg_dropped_unweighted %9.2f
format effective_n %12.1f

save "$output_dir/01_women_pp_underweight_results.dta", replace
export delimited using ///
    "$output_dir/01_women_pp_underweight_results.csv", replace

display as result ///
    "Created: $output_dir/01_women_pp_underweight_results.csv"
********************************************************************************
