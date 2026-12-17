********************************************************************************
* 062_multicountry_pp_underweight_bootstrap.do
*
* PURPOSE
*   For every survey in the manifest:
*     1. Locate and clean the women's IR file once.
*     2. Reproduce the FINAL prepregnancy-underweight reweighting specification:
*          agebin2 + parity_bs + rural + less_edu + inunion
*     3. Calculate the ORIGINAL-SAMPLE point estimate and sample counts.
*     4. Run 1,000 PSU-within-stratum bootstrap replications.
*     5. Recompute the reweighting from scratch inside every bootstrap sample.
*     6. Save bootstrap estimates in 10 chunks of 100 replications.
*     7. Append the 10 chunks to one country-level bootstrap file.
*     8. Form a percentile 95% bootstrap CI from the 2.5th and 97.5th
*        percentiles of successful bootstrap estimates.
*     9. Export one clean multicountry table.
*
* FINAL CLEAN OUTPUT
*   country
*   survey_year
*   prepregnancy_underweight_percent
*   prepregnancy_underweight_ci_low
*   prepregnancy_underweight_ci_high
*   n_pregnant_women
*   n_nonpregnant_women
*   percent_pregnant_women_dropped
*
* ADDITIONAL DIAGNOSTIC OUTPUT
*   Adds survey_id, n_boot_success, and analysis_status.
*
* IMPORTANT
*   - The original-sample estimate is the reported point estimate.
*     The bootstrap mean is NOT substituted for the point estimate.
*   - Every bootstrap draw re-estimates the matching-cell weights.
*   - Bootstrap resampling follows the attached 050 bootstrap.do design:
*       bsample, strata(strata) cluster(psu)
*   - Seeds are iteration-specific, so completed chunks can safely be skipped
*     and later runs remain reproducible.
*   - South Africa remains provisional here because the existing multicountry
*     IR workflow uses v005; the earlier audit indicated its Adult Health
*     analysis ultimately requires the appropriate module-specific weight.
*   - Surveys with no usable BMI / no eligible pregnant women remain in the
*     diagnostic output with missing estimates and are not bootstrapped.
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 0. USER SETTINGS
********************************************************************************

global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"

local B           = 1000
local chunk_size  = 100
local base_seed   = 1231231

* 1 = if a chunk file already exists, keep it and move on.
* 0 = overwrite every chunk and rerun everything.
local skip_existing_chunks = 1

capture mkdir "$output_dir"
capture mkdir "$output_dir/bootstrap_chunks"
capture mkdir "$output_dir/bootstrap_country"

********************************************************************************
* 1. SURVEY MANIFEST
*
* This is copied from the final multicountry prepregnancy-underweight file so
* the country list and source paths stay aligned with the existing estimates.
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
* 2. HELPER PROGRAM: LOCATE ONE IR FILE

* WE DON'T NEED THIS BC WE ARE PASSING THE DIRECT PATH FOR EVERY COUNTRY YEAR
********************************************************************************

capture program drop locate_ir
program define locate_ir, rclass
    syntax, Source(string)

    local filepath ""
    local source_lower = lower(`"`source'"')

    if substr(`"`source_lower'"',-4,4)==".dta" {
        capture confirm file `"`source'"'
        if !_rc {
            return scalar found = 1
            return local filepath `"`source'"'
        }
        else {
            return scalar found = 0
            return local filepath ""
        }
        exit
    }

    local foundfiles : dir `"`source'"' files "*IR*FL.DTA"
    if `"`foundfiles'"'=="" {
        local foundfiles : dir `"`source'"' files "*IR*FL.dta"
    }

    local nfound : word count `foundfiles'

    if `nfound'==1 {
        local datafile : word 1 of `foundfiles'
        local datafile = subinstr(`"`datafile'"',`"""',"",.)
        return scalar found = 1
        return local filepath `"`source'/`datafile'"'
    }
    else {
        return scalar found = 0
        return local filepath ""
    }
end

********************************************************************************
* 3. HELPER PROGRAM: FINAL PREPREGNANCY REWEIGHTING
*
* Assumes the cleaned analytic file is in memory and contains:
*   preg underweight v005 agebin2 parity_bs rural less_edu inunion
*
* Returns:
*   r(pp_underweight)  proportion underweight
*   r(n_preg)          all eligible pregnant women
*   r(n_nonpreg)       all eligible nonpregnant women
*   r(n_preg_dropped)  pregnant women missing match vars or unsupported
*   r(pct_dropped)     unweighted percent pregnant women dropped
*   r(n_nonpreg_used)  nonpregnant women with BMI in supported cells
********************************************************************************

capture program drop pp_reweight
program define pp_reweight, rclass

    local binvars "agebin2 parity_bs rural less_edu inunion"
    local k : word count `binvars'

    foreach x in complete_spec bin_spec n_preg_bin n_nonpreg_bin ///
        preg_cell_weight nonpreg_cell_weight ///
        transfer_preg transfer_nonpreg reweightingfxn {
        capture drop `x'
    }

    egen byte complete_spec = rownonmiss(`binvars')
    replace complete_spec = (complete_spec==`k')

    egen long bin_spec = group(`binvars') if complete_spec

    bysort bin_spec: egen long n_preg_bin = ///
        total(preg==1) if complete_spec

    bysort bin_spec: egen long n_nonpreg_bin = ///
        total(preg==0) if complete_spec

    quietly count if preg==1
    local n_preg = r(N)

    quietly count if preg==0
    local n_nonpreg = r(N)

    quietly count if preg==1 & !complete_spec
    local n_missing = r(N)

    quietly count if preg==1 & complete_spec & n_nonpreg_bin==0
    local n_unsupported = r(N)

    local n_dropped = `n_missing' + `n_unsupported'
    local pct_dropped = .
    if `n_preg'>0 {
        local pct_dropped = 100*`n_dropped'/`n_preg'
    }

    egen double preg_cell_weight = total(v005) ///
        if preg==1 & complete_spec, by(bin_spec)

    egen double nonpreg_cell_weight = total(v005) ///
        if preg==0 & complete_spec, by(bin_spec)

    egen double transfer_preg = mean(preg_cell_weight), by(bin_spec)
    egen double transfer_nonpreg = mean(nonpreg_cell_weight), by(bin_spec)

    gen double reweightingfxn = ///
        v005*transfer_preg/transfer_nonpreg ///
        if preg==0 & complete_spec ///
        & n_preg_bin>0 & n_nonpreg_bin>0 ///
        & transfer_nonpreg>0 & !missing(transfer_nonpreg)

    quietly count if preg==0 ///
        & !missing(underweight,reweightingfxn) ///
        & reweightingfxn>0
    local n_nonpreg_used = r(N)

    local pp_uw = .
    quietly summarize underweight [aw=reweightingfxn] ///
        if preg==0 ///
        & !missing(underweight,reweightingfxn) ///
        & reweightingfxn>0

    if r(N)>0 {
        local pp_uw = r(mean)
    }

    return scalar pp_underweight = `pp_uw'
    return scalar n_preg = `n_preg'
    return scalar n_nonpreg = `n_nonpreg'
    return scalar n_preg_dropped = `n_dropped'
    return scalar pct_dropped = `pct_dropped'
    return scalar n_nonpreg_used = `n_nonpreg_used'
end

********************************************************************************
* 4. FINAL COUNTRY-LEVEL POSTFILES
********************************************************************************

tempname finalpost diagpost
tempfile finaldata diagdata

postfile `finalpost' ///
    str30 country ///
    int survey_year ///
    double prepregnancy_underweight_percent ///
    double prepregnancy_underweight_ci_low ///
    double prepregnancy_underweight_ci_high ///
    long n_pregnant_women ///
    long n_nonpregnant_women ///
    double percent_pregnant_women_dropped ///
    using `finaldata', replace

postfile `diagpost' ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    double prepregnancy_underweight_percent ///
    double prepregnancy_underweight_ci_low ///
    double prepregnancy_underweight_ci_high ///
    long n_pregnant_women ///
    long n_nonpregnant_women ///
    double percent_pregnant_women_dropped ///
    int n_boot_requested ///
    int n_boot_success ///
    str100 analysis_status ///
    using `diagdata', replace

********************************************************************************
* 5. OUTER LOOP: ONE SURVEY AT A TIME
********************************************************************************

forvalues s=1/`nsurveys' {

    quietly use `manifest', clear

    local survey_id   = survey_id[`s']
    local country     = country[`s']
    local survey_year = survey_year[`s']
    local source_path = source_path[`s']

    display _newline
    display as result "============================================================"
    display as result "`survey_id': `country' (`survey_year')"
    display as result "============================================================"

    ****************************************************************************
    * 5A. LOCATE FILE
    ****************************************************************************

    quietly locate_ir, source(`"`source_path'"')
    local found = r(found)
    local filepath `"`r(filepath)'"'

    if !`found' {
        display as error "Could not resolve exactly one IR file."

        post `finalpost' ///
            ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.)

        post `diagpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) ///
            (`B') (0) ("IR file not found or ambiguous")

        continue
    }

    display as text `"Using: `filepath'"'

    ****************************************************************************
    * 5B. DETERMINE AVAILABLE VARIABLES AND LOAD ONCE
    ****************************************************************************

    local candidate_vars ///
        v000 v001 v005 v008 v012 v021 v022 v023 ///
        v025 v106 v190 v201 v202 v204 ///
        v213 v214 v215 v419 v437 v438 v445 v447 v501 b3_01

    * Variables required for the final specification itself.
    local required_vars ///
        v005 v008 v012 v025 v106 v201 v213 v445 v501 b3_01

    local loadvars ""
    local missing_required ""

    foreach var of local candidate_vars {
        capture quietly describe `var' using `"`filepath'"'
        if !_rc {
            local loadvars "`loadvars' `var'"
        }
        else {
            local req : list var in required_vars
            if `req' local missing_required "`missing_required' `var'"
        }
    }

    capture noisily use `loadvars' using `"`filepath'"', clear
    if _rc {
        post `finalpost' ///
            ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.)

        post `diagpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) ///
            (`B') (0) ("Could not load IR file")

        continue
    }

    keep if inrange(v012,15,49)

    if trim("`missing_required'")!="" {
        local msg "Missing required variables:`missing_required'"
        display as error "`msg'"

        post `finalpost' ///
            ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.)

        post `diagpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) ///
            (`B') (0) (`"`msg'"')

        continue
    }

    ****************************************************************************
    * 5C. CONSTRUCT BOOTSTRAP PSU AND STRATA
    *
    * Prefer DHS sampling-error variables v021/v022.
    * Fall back to v001 for PSU and v023 for strata if necessary.
    ****************************************************************************

    gen double psu = .

    capture confirm variable v021
    if !_rc {
        replace psu = v021 if !missing(v021)
    }

    capture confirm variable v001
    if !_rc {
        replace psu = v001 if missing(psu) & !missing(v001)
    }

    gen double strata = .

    capture confirm variable v022
    if !_rc {
        replace strata = v022 if !missing(v022)
    }

    capture confirm variable v023
    if !_rc {
        replace strata = v023 if missing(strata) & !missing(v023)
    }

    quietly count if missing(psu)
    local n_missing_psu = r(N)

    quietly count if missing(strata)
    local n_missing_strata = r(N)

    if `n_missing_psu'>0 | `n_missing_strata'>0 {
        local msg "Missing bootstrap PSU/strata values"
        display as error "`msg'"

        post `finalpost' ///
            ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.)

        post `diagpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) ///
            (`B') (0) ("`msg'")

        continue
    }

    ****************************************************************************
    * 5D. INDIA-CONSISTENT PREGNANCY DEFINITION
    ****************************************************************************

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
        replace gestdur = v214 ///
            if v213==1 & missing(gestdur) & inrange(v214,1,11)
    }

    gen byte preg = .
    replace preg = 0 if v213==0
    replace preg = 1 if v213==1 & gestdur>=3 & !missing(gestdur)

    ****************************************************************************
    * 5E. BMI / UNDERWEIGHT AND FINAL MATCHING VARIABLES
    ****************************************************************************

    gen double bmi = v445/100 ///
        if !missing(v445) & !inlist(v445,9998,9999)
    replace bmi = . if bmi<10 | bmi>70

    gen byte underweight = bmi<18.5 if !missing(bmi)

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

    gen byte parity = .
    replace parity = 1 if v201==0
    replace parity = 2 if v201==1
    replace parity = 3 if v201==2
    replace parity = 4 if v201>=3 & !missing(v201)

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

    * Exclude early/unknown-duration pregnancies from both target and controls,
    * exactly as in the existing final multicountry workflow.
    keep if inlist(preg,0,1)

    ****************************************************************************
    * 5F. ORIGINAL-SAMPLE ESTIMATE AND COUNTS
    ****************************************************************************

    quietly pp_reweight

    local point       = r(pp_underweight)
    local n_preg      = r(n_preg)
    local n_nonpreg   = r(n_nonpreg)
    local pct_dropped = r(pct_dropped)
    local n_used      = r(n_nonpreg_used)

    local status "success"

    if `n_preg'==0 {
        local status "no eligible pregnant women"
    }
    else if `n_used'==0 | missing(`point') {
        local status "no usable reweighted estimate"
    }
    else if "`survey_id'"=="ZA2016" {
        local status "provisional: South Africa requires module-specific weight"
    }

    display as text "Original pregnant N:       `n_preg'"
    display as text "Original nonpregnant N:    `n_nonpreg'"
    display as text "Pregnant dropped (%):      `pct_dropped'"
    display as text "Original PP underweight:   `point'"

    * Save a clean deterministic base file. The bootstrap starts here each time;
    * cleaning and variable construction are therefore NOT repeated 1,000 times.
    tempfile cleanbase
    save `cleanbase', replace

    ****************************************************************************
    * 5G. BOOTSTRAP IN CHUNKS OF 100
    ****************************************************************************

    local country_chunk_dir "$output_dir/bootstrap_chunks/`survey_id'"
    capture mkdir "`country_chunk_dir'"

    local do_bootstrap = 1
    if `n_preg'==0 | `n_used'==0 | missing(`point') {
        local do_bootstrap = 0
    }

    if `do_bootstrap' {

        forvalues chunk_start=1(`chunk_size')`B' {

            local chunk_end = min(`chunk_start'+`chunk_size'-1,`B')

            local start4 : display %04.0f `chunk_start'
            local end4   : display %04.0f `chunk_end'
            local start4 = trim("`start4'")
            local end4   = trim("`end4'")

            local chunk_file ///
                "`country_chunk_dir'/`survey_id'_boot_`start4'_`end4'.dta"

            capture confirm file "`chunk_file'"

            if !_rc & `skip_existing_chunks'==1 {
                display as text ///
                    "Chunk `chunk_start'-`chunk_end' exists; skipping."
                continue
            }

            display as result ///
                "Running `survey_id' bootstrap `chunk_start'-`chunk_end'"

            tempname bootpost

            postfile `bootpost' ///
                int iteration ///
                double pp_underweight ///
                double percent_pregnant_dropped ///
                byte success ///
                using "`chunk_file'", replace

            forvalues iteration=`chunk_start'/`chunk_end' {

                * Iteration-specific deterministic seed:
                * safe even if earlier chunks are skipped on a restart.
                local iter_seed = `base_seed' + (`s'*10000) + `iteration'
                set seed `iter_seed'

                quietly use `cleanbase', clear

                local boot_est = .
                local boot_drop = .
                local boot_success = 0

                capture quietly bsample, strata(strata) cluster(psu)

                if !_rc {
                    capture quietly pp_reweight

                    if !_rc {
                        local boot_est = r(pp_underweight)
                        local boot_drop = r(pct_dropped)

                        if !missing(`boot_est') {
                            local boot_success = 1
                        }
                    }
                }

                post `bootpost' ///
                    (`iteration') ///
                    (`boot_est') ///
                    (`boot_drop') ///
                    (`boot_success')

                if mod(`iteration',25)==0 {
                    display as text ///
                        "`survey_id': completed bootstrap iteration `iteration'"
                }
            }

            postclose `bootpost'

            display as result ///
                "Saved `chunk_file'"
        }
    }

    ****************************************************************************
    * 5H. APPEND ALL TEN COUNTRY CHUNKS
    ****************************************************************************

    local ci_low = .
    local ci_high = .
    local n_boot_success = 0

    if `do_bootstrap' {

        clear
        local first = 1

        forvalues chunk_start=1(`chunk_size')`B' {

            local chunk_end = min(`chunk_start'+`chunk_size'-1,`B')

            local start4 : display %04.0f `chunk_start'
            local end4   : display %04.0f `chunk_end'
            local start4 = trim("`start4'")
            local end4   = trim("`end4'")

            local chunk_file ///
                "`country_chunk_dir'/`survey_id'_boot_`start4'_`end4'.dta"

            capture confirm file "`chunk_file'"
            if _rc {
                display as error "Missing bootstrap chunk: `chunk_file'"
                continue
            }

            if `first' {
                use "`chunk_file'", clear
                local first = 0
            }
            else {
                append using "`chunk_file'"
            }
        }

        if !`first' {

            sort iteration

            * If rerunning after manual file manipulation, protect against
            * accidental duplicate iterations.
            quietly duplicates drop iteration, force

            save ///
                "$output_dir/bootstrap_country/`survey_id'_bootstrap_all.dta", ///
                replace

            quietly count if success==1 & !missing(pp_underweight)
            local n_boot_success = r(N)

            if `n_boot_success'>=2 {
                quietly _pctile pp_underweight ///
                    if success==1 & !missing(pp_underweight), ///
                    p(2.5 97.5)

                local ci_low  = r(r1)
                local ci_high = r(r2)
            }

            export delimited using ///
                "$output_dir/bootstrap_country/`survey_id'_bootstrap_all.csv", ///
                replace
        }
    }

    ****************************************************************************
    * 5I. POST ONE FINAL COUNTRY ROW
    ****************************************************************************

    local point_pct = .
    local ci_low_pct = .
    local ci_high_pct = .

    if !missing(`point') {
        local point_pct = 100*`point'
    }
    if !missing(`ci_low') {
        local ci_low_pct = 100*`ci_low'
    }
    if !missing(`ci_high') {
        local ci_high_pct = 100*`ci_high'
    }

    if `do_bootstrap' & `n_boot_success'<`B' {
        local status ///
            "`status'; bootstrap successes `n_boot_success'/`B'"
    }

    post `finalpost' ///
        ("`country'") ///
        (`survey_year') ///
        (`point_pct') ///
        (`ci_low_pct') ///
        (`ci_high_pct') ///
        (`n_preg') ///
        (`n_nonpreg') ///
        (`pct_dropped')

    post `diagpost' ///
        ("`survey_id'") ///
        ("`country'") ///
        (`survey_year') ///
        (`point_pct') ///
        (`ci_low_pct') ///
        (`ci_high_pct') ///
        (`n_preg') ///
        (`n_nonpreg') ///
        (`pct_dropped') ///
        (`B') ///
        (`n_boot_success') ///
        (`"`status'"')

    display as result ///
        "FINAL: `point_pct' [`ci_low_pct', `ci_high_pct']; " ///
        "bootstrap successes = `n_boot_success'/`B'"
}

********************************************************************************
* 6. EXPORT FINAL CLEAN TABLE
********************************************************************************

postclose `finalpost'
postclose `diagpost'

use `finaldata', clear

sort country survey_year

format prepregnancy_underweight_percent %9.2f
format prepregnancy_underweight_ci_low %9.2f
format prepregnancy_underweight_ci_high %9.2f
format percent_pregnant_women_dropped %9.2f

order ///
    country ///
    survey_year ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high ///
    n_pregnant_women ///
    n_nonpregnant_women ///
    percent_pregnant_women_dropped

save ///
    "$output_dir/prepregnancy_underweight_all_countries_bootstrap_ci.dta", ///
    replace

export delimited using ///
    "$output_dir/prepregnancy_underweight_all_countries_bootstrap_ci.csv", ///
    replace

********************************************************************************
* 7. EXPORT DIAGNOSTIC TABLE
********************************************************************************

use `diagdata', clear

sort country survey_year

format prepregnancy_underweight_percent %9.2f
format prepregnancy_underweight_ci_low %9.2f
format prepregnancy_underweight_ci_high %9.2f
format percent_pregnant_women_dropped %9.2f

save ///
    "$output_dir/prepregnancy_underweight_bootstrap_diagnostics.dta", ///
    replace

export delimited using ///
    "$output_dir/prepregnancy_underweight_bootstrap_diagnostics.csv", ///
    replace

display _newline
display as result "============================================================"
display as result "MULTICOUNTRY BOOTSTRAP COMPLETE"
display as result "============================================================"
display as text ///
    "$output_dir/prepregnancy_underweight_all_countries_bootstrap_ci.csv"
display as text ///
    "$output_dir/prepregnancy_underweight_bootstrap_diagnostics.csv"
********************************************************************************
