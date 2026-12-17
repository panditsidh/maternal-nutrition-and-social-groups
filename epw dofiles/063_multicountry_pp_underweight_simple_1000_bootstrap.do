********************************************************************************
* 063_multicountry_pp_underweight_simple_diagnostics.do
*
* PURPOSE
*   Keep this simple.
*
*   For each DHS/NFHS survey:
*     - load the IR file
*     - check required source variables
*     - flag derived analysis variables with >5% missing
*     - define pregnancy directly from v213
*     - define BMI, underweight, PSU, strata, and reweighting variables
*     - define c_user
*     - if c_user is missing for >10% of the analytic sample, set c_user=0
*       for everyone in that survey and note it
*     - do the prepregnancy reweighting
*     - post one row per survey
*
* OUTPUT
*   country
*   survey_year
*   prepregnancy_underweight_percent
*   prepregnancy_underweight_ci_low
*   prepregnancy_underweight_ci_high
*   n_pregnant_reweighting
*   n_nonpregnant_reweighting
*   percent_pregnant_dropped
*   other_notes
*
* DEFINITIONS
*   n_pregnant_reweighting / n_nonpregnant_reweighting:
*       women with nonmissing BMI and all reweighting variables.
*
*   percent_pregnant_dropped:
*       among pregnant women with complete BMI + reweighting variables,
*       percent whose matching cell has no nonpregnant donor.
*
* REWEIGHTING VARIABLES
*   agebin2 parity_bs rural less_edu inunion c_user
********************************************************************************

clear all
set more off
version 17

global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"

local B = 1000
set seed 1231231

********************************************************************************
* 1. SURVEY LIST
********************************************************************************

tempfile manifest

clear

input ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    str244 source_path

"AO2023"    "Angola"         2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/AOIR81DT - angola 2023 IR/AOIR81FL.DTA"
"BF2021"    "Burkina Faso"   2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BFIR81DT - burkina faso 2021 IR/BFIR81FL.DTA"
"BJ2018"    "Benin"          2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BJIR71DT - benin 2018 IR/BJIR71FL.DTA"
"BU2016"    "Burundi"        2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/BUIR71DT - burundi 2016 IR/BUIR71FL.DTA"
"CD2023"    "DR Congo"       2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CDIR81DT - congo dr 2023/CDIR81FL.DTA"
"CI2021"    "Cote d'Ivoire"  2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CIIR81DT - cote divoire 2021/CIIR81FL.DTA"
"CM2018"    "Cameroon"       2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/CMIR71DT - cameroon 2018/CMIR71FL.DTA"
"ET2024"    "Ethiopia"       2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ETIR8ADT - ethiopia 2024/ETIR8AFL.DTA"
"GA2019"    "Gabon"          2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GAIR71DT - gabon 2019/GAIR71FL.DTA"
"GH2014"    "Ghana"          2014 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR72DT - ghana 2014/GHIR72FL.DTA"
"GH2022"    "Ghana"          2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR8CDT - ghana 2022/GHIR8CFL.DTA"
"GM2019"    "Gambia"         2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GMIR81DT - gambia 2019/GMIR81FL.DTA"
"GN2018"    "Guinea"         2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/GNIR71DT - guinea 2018/GNIR71FL.DTA"
"KE2014"    "Kenya"          2014 "/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR72DT - kenya 2014/KEIR72FL.DTA"
"KE2022"    "Kenya"          2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR8CDT - kenya 2022/KEIR8CFL.DTA"
"LB2019"    "Liberia"        2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/LBIR7ADT - liberia 2019/LBIR7AFL.DTA"
"LS2023"    "Lesotho"        2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/LSIR81DT - lesotho 2023/LSIR81FL.DTA"
"MD2021"    "Madagascar"     2021 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MDIR81DT - madagascar 2021/MDIR81FL.DTA"
"ML2023"    "Mali"           2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MLIR8ADT - mali 2023/MLIR8AFL.DTA"
"MR2019"    "Mauritania"     2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MRIR71DT - mauritiania 2019/MRIR71FL.DTA"
"MW2024"    "Malawi"         2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MWIR81DT - malawi 2024/MWIR81FL.DTA"
"MZ2022"    "Mozambique"     2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/MZIR81DT - mozambique 2022/MZIR81FL.DTA"
"NG2018"    "Nigeria"        2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/NGIR7BDT - nigeria 2018/NGIR7BFL.DTA"
"NG2024"    "Nigeria"        2024 "/Users/sidhpandit/Desktop/data/ssa individual recodes/NGIR8BDT - nigeria 2024/NGIR8BFL.DTA"
"RW2019"    "Rwanda"         2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/RWIR81DT - rwanda 2019/RWIR81FL.DTA"
"SL2019"    "Sierra Leone"   2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SLIR7ADT - sierra leone 2019/SLIR7AFL.DTA"
"SN2019"    "Senegal"        2019 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SNIR8BDT - senegal 2019/SNIR8BFL.DTA"
"SN2023"    "Senegal"        2023 "/Users/sidhpandit/Desktop/data/ssa individual recodes/SNIR8SDT - senegal 2023/SNIR8SFL.DTA"
"TZ2022"    "Tanzania"       2022 "/Users/sidhpandit/Desktop/data/ssa individual recodes/TZIR82DT - tanzania 2022/TZIR82FL.DTA"
"UG2016"    "Uganda"         2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/UGIR7BDT - uganda 2016 ir/UGIR7BFL.DTA"
"ZA2016"    "South Africa"   2016 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ZAIR71DT - south africa 2016/ZAIR71FL.DTA"
"ZM2018"    "Zambia"         2018 "/Users/sidhpandit/Desktop/data/ssa individual recodes/ZMIR71DT - zambia 2018/ZMIR71FL.DTA"
"BD2017_18" "Bangladesh"     2018 "/Users/sidhpandit/Desktop/data/asia individual recodes/BDIR7RDT - bangladesh 2017-18 ir/BDIR7RFL.DTA"
"BD2022"    "Bangladesh"     2022 "/Users/sidhpandit/Desktop/data/asia individual recodes/BDIR81DT - bangladesh 2022 ir/BDIR81FL.DTA"
"NP2016"    "Nepal"          2016 "/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR7HDT - nepal 2016 ir/NPIR7HFL.DTA"
"NP2022"    "Nepal"          2022 "/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR82DT - nepal 2022 ir/NPIR82FL.DTA"
"IA2019_21" "India"          2021 "/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA"
end

save `manifest', replace

********************************************************************************
* 2. POST RESULTS
********************************************************************************

tempname results

postfile `results' ///
    str30 country ///
    int survey_year ///
    double prepregnancy_underweight_percent ///
    double prepregnancy_underweight_ci_low ///
    double prepregnancy_underweight_ci_high ///
    long n_pregnant_reweighting ///
    long n_nonpregnant_reweighting ///
    double percent_pregnant_dropped ///
    int n_boot_success ///
    str244 other_notes ///
    using "$output_dir/prepregnancy_underweight_simple_diagnostics.dta", replace

********************************************************************************
* 3. LOOP THROUGH SURVEYS
********************************************************************************

use `manifest', clear
local nsurveys = _N

forvalues s = 1/`nsurveys' {

    quietly {

    use `manifest', clear

    local country     = country[`s']
    local survey_year = survey_year[`s']
    local source_path = source_path[`s']


    ****************************************************************************
    * FIND IR FILE
    ****************************************************************************

    use "`source_path'", clear

    ****************************************************************************
    * KEEP WOMEN 15-49
    ****************************************************************************

    keep if inrange(v012,15,49)

    ****************************************************************************
    * CHECK REQUIRED SOURCE VARIABLES
    *
    * No capture confirm loops. Load the file, get the variable list, and check
    * whether each required variable name is present in that list.
    ****************************************************************************

    ds
    local allvars `r(varlist)'

    local required ///
        v005 v008 v012 v025 v106 v201 v213 v214 v445 v501 b3_01

    local missing_required ""

    foreach x of local required {
        local where : list posof "`x'" in allvars
        if `where'==0 {
            local missing_required "`missing_required' `x'"
        }
    }

    * Need one PSU variable: prefer v021, otherwise v001.
    local has_v021 : list posof "v021" in allvars
    local has_v001 : list posof "v001" in allvars

    if `has_v021'==0 & `has_v001'==0 {
        local missing_required "`missing_required' PSU(v021/v001)"
    }

    * Need one strata variable: prefer v022, otherwise v023.
    local has_v022 : list posof "v022" in allvars
    local has_v023 : list posof "v023" in allvars

    if `has_v022'==0 & `has_v023'==0 {
        local missing_required "`missing_required' strata(v022/v023)"
    }

    local notes ""

    if trim("`missing_required'")!="" {

        local notes "MISSING REQUIRED VARIABLES:`missing_required'"

        di as error "`notes'"

        post `results' ///
            ("`country'") (`survey_year') ///
            (.) (.) (.) ///
            (.) (.) (.) ///
            (0) ///
            ("`notes'")

        continue
    }

    ****************************************************************************
    * DEFINE PSU AND STRATA
    ****************************************************************************

    if `has_v021'>0 {
        gen psu = v021
    }
    else {
        gen psu = v001
        local notes "`notes' PSU uses v001."
    }

    if `has_v022'>0 {
        gen strata = v022
    }
    else {
        gen strata = v023
        local notes "`notes' Strata uses v023."
    }

    ****************************************************************************
    * PREGNANCY
    *
    * Keep this simple: pregnancy is just v213.
    ****************************************************************************

    gen preg = .
    replace preg = 0 if v213==0
    replace preg = 1 if v213==1

    keep if inlist(preg,0,1)

    ****************************************************************************
    * BMI AND UNDERWEIGHT
    ****************************************************************************

    gen bmi = v445
    replace bmi = . if inlist(v445,9998,9999)
    replace bmi = bmi/100
    replace bmi = . if bmi<10 | bmi>70

    gen underweight = bmi<18.5 if !missing(bmi)

    ****************************************************************************
    * REWEIGHTING VARIABLES
    ****************************************************************************

    * age
    gen agebin2 = .
    replace agebin2 = 1 if inrange(v012,15,19)
    replace agebin2 = 2 if inrange(v012,20,24)
    replace agebin2 = 3 if inrange(v012,25,29)
    replace agebin2 = 4 if inrange(v012,30,34)
    replace agebin2 = 5 if inrange(v012,35,49)

    * rural
    gen rural = .
    replace rural = 0 if v025==1
    replace rural = 1 if v025==2

    * education
    gen less_edu = .
    replace less_edu = 1 if inlist(v106,0,1)
    replace less_edu = 0 if inlist(v106,2,3)

    * marital union
    gen inunion = .
    replace inunion = 1 if inlist(v501,1,2)
    replace inunion = 0 if inlist(v501,0,3,4,5,6)

    * parity
    gen parity = .
    replace parity = 1 if v201==0
    replace parity = 2 if v201==1
    replace parity = 3 if v201==2
    replace parity = 4 if v201>=3 & !missing(v201)

    * birth spacing
    * nonpregnant: last birth -> expected next birth
    * pregnant: last birth -> estimated conception, using v214 only for spacing
    * v214 DOES NOT determine whether someone counts as pregnant.
    gen birth_space = .
    replace birth_space = (v008-b3_01)+9 ///
        if preg==0 & !missing(b3_01)

    replace birth_space = (v008-b3_01)+(9-v214) ///
        if preg==1 & !missing(b3_01,v214)

    gen bs = .
    replace bs = 1 if birth_space<24 & !missing(birth_space)
    replace bs = 2 if inrange(birth_space,24,36)
    replace bs = 3 if birth_space>36 & !missing(birth_space)

    gen parity_bs = .
    replace parity_bs = 1 if parity==1

    local i = 2
    foreach p of numlist 2/4 {
        foreach b of numlist 1/3 {
            replace parity_bs = `i' if parity==`p' & bs==`b'
            local i = `i' + 1
        }
    }

    ****************************************************************************
    * CONTRACEPTION
    *
    * If v312/v313/vcal_1 are absent, or if resulting c_user is missing for
    * >10% of women, set c_user=0 for everyone and note it.
    ****************************************************************************

    ds
    local allvars `r(varlist)'

    local has_v312  : list posof "v312" in allvars
    local has_v313  : list posof "v313" in allvars
    local has_vcal1 : list posof "vcal_1" in allvars

    gen c_user = .

    if `has_v312'>0 & `has_v313'>0 & `has_vcal1'>0 {

        gen modernmethod = .
        replace modernmethod = (v313==3) if preg==0 & !missing(v313)

        gen precon_pos = indexnot(trim(vcal_1),"P") ///
            if preg==1 & trim(vcal_1)!=""

        gen str1 precon_code = substr(trim(vcal_1),precon_pos,1) ///
            if preg==1 & precon_pos>0 & !missing(precon_pos)

        replace modernmethod = 0 ///
            if preg==1 & precon_code!="" & precon_code!="?"

        replace modernmethod = 1 ///
            if preg==1 & inlist(precon_code,"1","2","3","4","5","6","7")

        replace modernmethod = 1 ///
            if preg==1 & inlist(precon_code,"N","L","C","F","E","S","M")

        gen female_ster = .
        gen male_ster = .
        gen sterilized = .

        replace female_ster = (v312==6) if preg==0 & !missing(v312)
        replace male_ster   = (v312==7) if preg==0 & !missing(v312)

        replace female_ster = (precon_code=="6") if preg==1 & precon_code!=""
        replace male_ster   = (precon_code=="7") if preg==1 & precon_code!=""

        replace sterilized = 1 if female_ster==1 | male_ster==1
        replace sterilized = 0 if female_ster==0 & male_ster==0

        replace c_user = 1 if sterilized==1 | modernmethod==1
        replace c_user = 0 if modernmethod==0 & ///
            (sterilized==0 | missing(sterilized))
    }

    else {
        replace c_user = 0
        local notes "`notes' Contraception source variable(s) absent; c_user set to 0 for everyone."
    }

    * If c_user missing for >10% of the sample, do not use it for this survey.
    count
    local N = r(N)

    count if missing(c_user)
    local n_cmissing = r(N)
    local pct_cmissing = 100*`n_cmissing'/`N'

    if `pct_cmissing'>10 {
        replace c_user = 0
        local notes "`notes' c_user missing `=string(`pct_cmissing',"%4.1f")'% (>10%); c_user set to 0 for everyone."
    }

    ****************************************************************************
    * MISSINGNESS CHECK
    *
    * Flag any final analysis variable missing for >5% of this pregnant +
    * nonpregnant sample. This is more useful than flagging structural raw
    * missingness in b3_01 for women with no prior birth.
    ****************************************************************************

    local checkvars bmi agebin2 parity_bs rural less_edu inunion psu strata

    foreach x of local checkvars {

        count if missing(`x')
        local nmiss = r(N)
        local pctmiss = 100*`nmiss'/`N'

        if `pctmiss'>5 {
            local notes "`notes' `x' missing `=string(`pctmiss',"%4.1f")'%."
        }
    }

    ****************************************************************************
    * COMPLETE ANALYSIS SAMPLE
    ****************************************************************************

    egen n_nonmissing = rownonmiss( ///
        bmi agebin2 parity_bs rural less_edu inunion c_user)

    gen complete = n_nonmissing==7

    count if preg==1 & complete
    local n_preg_complete = r(N)

    count if preg==0 & complete
    local n_nonpreg_complete = r(N)

    ****************************************************************************
    * REWEIGHTING
    ****************************************************************************

    egen bin = group(agebin2 parity_bs rural less_edu inunion c_user) ///
        if complete

    egen pregweight = total(v005) if preg==1 & complete, by(bin)
    egen nonpregweight = total(v005) if preg==0 & complete, by(bin)

    egen transferpreg = mean(pregweight), by(bin)
    egen transfernonpreg = mean(nonpregweight), by(bin)

    gen supported = complete & transferpreg>0 & transfernonpreg>0 ///
        & !missing(transferpreg,transfernonpreg)

    gen reweightingfxn = ///
        v005*transferpreg/transfernonpreg ///
        if preg==0 & supported

    ****************************************************************************
    * PREGNANT WOMEN DROPPED FOR LACK OF A NONPREGNANT DONOR CELL
    ****************************************************************************

    count if preg==1 & complete & !supported
    local n_preg_dropped = r(N)

    local pct_preg_dropped = .
    if `n_preg_complete'>0 {
        local pct_preg_dropped = ///
            100*`n_preg_dropped'/`n_preg_complete'
    }

    ****************************************************************************
    * PREPREGNANCY UNDERWEIGHT: ORIGINAL-SAMPLE POINT ESTIMATE
    ****************************************************************************

    sum underweight [aw=reweightingfxn] if preg==0 & supported

    local pp_underweight = .
    if r(N)>0 {
        local pp_underweight = 100*r(mean)
    }
    else {
        local notes "`notes' No usable reweighted estimate."
    }

    ****************************************************************************
    * SIMPLE 1,000-REPLICATION PSU-WITHIN-STRATA BOOTSTRAP
    *
    * No programs. No chunks.
    * Recompute matching cells and reweighting from scratch in every draw.
    ****************************************************************************

    tempfile cleanbase bootresults
    save `cleanbase', replace

    tempname bootpost
    postfile `bootpost' int iteration double pp_underweight ///
        using `bootresults', replace

    forvalues iteration = 1/`B' {

        noisily di as text ///
            "Survey `s'/`nsurveys': `country' `survey_year' | bootstrap `iteration'/`B'"

        use `cleanbase', clear

        bsample, strata(strata) cluster(psu)

        * Rebuild complete-case indicator.
        capture drop n_nonmissing complete bin pregweight nonpregweight ///
            transferpreg transfernonpreg supported reweightingfxn

        egen n_nonmissing = rownonmiss( ///
            bmi agebin2 parity_bs rural less_edu inunion c_user)

        gen complete = n_nonmissing==7

        * Rebuild matching cells in this bootstrap draw.
        egen bin = group(agebin2 parity_bs rural less_edu inunion c_user) ///
            if complete

        egen pregweight = total(v005) if preg==1 & complete, by(bin)
        egen nonpregweight = total(v005) if preg==0 & complete, by(bin)

        egen transferpreg = mean(pregweight), by(bin)
        egen transfernonpreg = mean(nonpregweight), by(bin)

        gen supported = complete & transferpreg>0 & transfernonpreg>0 ///
            & !missing(transferpreg,transfernonpreg)

        gen reweightingfxn = ///
            v005*transferpreg/transfernonpreg ///
            if preg==0 & supported

        sum underweight [aw=reweightingfxn] if preg==0 & supported

        local boot_pp = .
        if r(N)>0 {
            local boot_pp = 100*r(mean)
        }

        post `bootpost' (`iteration') (`boot_pp')
    }

    postclose `bootpost'

    ****************************************************************************
    * PERCENTILE 95% BOOTSTRAP CI
    ****************************************************************************

    use `bootresults', clear

    count if !missing(pp_underweight)
    local n_boot_success = r(N)

    local ci_low = .
    local ci_high = .

    if `n_boot_success'>0 {
        centile pp_underweight if !missing(pp_underweight), centile(2.5 97.5)
        local ci_low = r(c_1)
        local ci_high = r(c_2)
    }

    if `n_boot_success'<`B' {
        local notes "`notes' Bootstrap successes: `n_boot_success'/`B'."
    }

    ****************************************************************************
    * POST
    ****************************************************************************

    post `results' ///
        ("`country'") (`survey_year') ///
        (`pp_underweight') ///
        (`ci_low') ///
        (`ci_high') ///
        (`n_preg_complete') ///
        (`n_nonpreg_complete') ///
        (`pct_preg_dropped') ///
        (`n_boot_success') ///
        ("`notes'")

    }
}

postclose `results'

********************************************************************************
* 4. FINAL OUTPUT
********************************************************************************

use "$output_dir/prepregnancy_underweight_simple_diagnostics.dta", clear

format prepregnancy_underweight_percent %6.2f
format prepregnancy_underweight_ci_low %6.2f
format prepregnancy_underweight_ci_high %6.2f
format percent_pregnant_dropped %6.2f

gsort -prepregnancy_underweight_percent country

order country survey_year ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high ///
    n_pregnant_reweighting ///
    n_nonpregnant_reweighting ///
    percent_pregnant_dropped ///
    n_boot_success ///
    other_notes

save "$output_dir/prepregnancy_underweight_simple_diagnostics.dta", replace

export delimited using ///
    "$output_dir/prepregnancy_underweight_simple_diagnostics.csv", replace


********************************************************************************
* END
********************************************************************************
