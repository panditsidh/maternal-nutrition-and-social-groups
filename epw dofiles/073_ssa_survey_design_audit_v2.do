********************************************************************************
* 073_ssa_survey_design_audit.do
*
* PURPOSE
*   Audit the survey-design variables used for the SSA husband-underweight
*   estimates. For each survey, this script checks:
*
*       weight:  hv028
*       PSU:     hv021, compared with hv001
*       strata:  hv022, compared with hv023
*
*   It reports:
*     - variable labels and existence
*     - missing/zero weights
*     - whether hv021 differs from hv001
*     - whether hv022 differs from hv023
*     - whether each PSU belongs to only one stratum
*     - number of strata and PSUs
*     - singleton strata in the full male file and husband subpopulation
*     - weight distribution
*     - husband-underweight estimates under alternative survey declarations
*
* OUTPUTS
*   /Users/sidhpandit/Desktop/data/ssa husband underweight results/
*       ssa_survey_design_audit.log
*       ssa_survey_design_audit.csv
*
* NOTE
*   South Africa is omitted because hv028 is not the confirmed adult-health
*   weight for that survey.
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

global irroot ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/countries for husband underweight"

global prroot ///
"/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight"

global out ///
"/Users/sidhpandit/Desktop/data/ssa husband underweight results"

capture mkdir "$out"

capture log close _all
log using "$out/ssa_survey_design_audit.log", text replace

********************************************************************************
* 1. SURVEY MANIFEST
********************************************************************************

tempfile manifest audit_results
tempname manpost auditpost

postfile `manpost' ///
    str20 survey_id ///
    str30 country ///
    str12 survey_year ///
    str120 ir_folder ///
    str120 pr_folder ///
    using `manifest', replace

post `manpost' ///
    ("AO2023") ("Angola") ("2023") ///
    ("AOIR81DT - angola 2023 IR") ///
    ("AOPR81DT - angola 2023 hmr")

post `manpost' ///
    ("CD2023") ("DR Congo") ("2023") ///
    ("CDIR81DT - congo dr 2023") ///
    ("CDPR81DT - drc 2023 hmr")

post `manpost' ///
    ("GA2019") ("Gabon") ("2019") ///
    ("GAIR71DT - gabon 2019") ///
    ("GAPR71DT - gabon 2019 hmr")

post `manpost' ///
    ("GH2022") ("Ghana") ("2022") ///
    ("GHIR8CDT - ghana 2022") ///
    ("GHPR8CDT - ghana 2022 hmr")

post `manpost' ///
    ("KE2022") ("Kenya") ("2022") ///
    ("KEIR8CDT - kenya 2022") ///
    ("KEPR8CDT - kenya 2022 hmr")

post `manpost' ///
    ("LS2023") ("Lesotho") ("2023") ///
    ("LSIR81DT - lesotho 2023") ///
    ("LSPR81DT - lesotho 2023 hmr")

post `manpost' ///
    ("SL2019") ("Sierra Leone") ("2019") ///
    ("SLIR7ADT - sierra leone 2019") ///
    ("SLPR7ADT - sierra leone 2019 hmr")

post `manpost' ///
    ("TZ2022") ("Tanzania") ("2022") ///
    ("TZIR82DT - tanzania 2022") ///
    ("TZPR82DT - tanzania 2022 hmr")

post `manpost' ///
    ("UG2016") ("Uganda") ("2016") ///
    ("UGIR7BDT - uganda 2016 ir") ///
    ("UGPR7BDT - uganda 2016 hmr")

postclose `manpost'

********************************************************************************
* 2. OUTPUT STRUCTURE
********************************************************************************

postfile `auditpost' ///
    str20 survey_id ///
    str30 country ///
    str12 survey_year ///
    long n_all_males ///
    long n_husb_analysis ///
    long n_strata_full ///
    long n_psu_full ///
    long n_strata_analysis ///
    long n_psu_analysis ///
    long n_singleton_full ///
    long n_singleton_analysis ///
    long n_hv021_hv001_diff ///
    long n_hv022_hv023_diff ///
    long n_psu_multi_strata ///
    long n_weight_missing_all ///
    long n_weight_nonpositive_all ///
    long n_weight_missing_analysis ///
    double weight_min ///
    double weight_p1 ///
    double weight_p50 ///
    double weight_p99 ///
    double weight_max ///
    double est_hv021_hv022 ///
    double se_hv021_hv022 ///
    double ll_hv021_hv022 ///
    double ul_hv021_hv022 ///
    double est_hv001_hv022 ///
    double se_hv001_hv022 ///
    double est_hv021_hv023 ///
    double se_hv021_hv023 ///
    double est_srs_weighted ///
    double se_srs_weighted ///
    using `audit_results', replace

********************************************************************************
* 3. LOOP THROUGH SURVEYS
********************************************************************************

use `manifest', clear
quietly count
local nsurveys=r(N)

forvalues i=1/`nsurveys' {

    use `manifest', clear

    local survey_id   = survey_id[`i']
    local country     = country[`i']
    local survey_year = survey_year[`i']
    local ir_folder   = ir_folder[`i']
    local pr_folder   = pr_folder[`i']

    display _newline
    display as result "============================================================"
    display as result "`country' `survey_year'"
    display as result "============================================================"

    local irpath "$irroot/`ir_folder'"
    local prpath "$prroot/`pr_folder'"

    * Locate one IR file.
    local irfiles : dir "`irpath'" files "*IR*FL.DTA"
    if `"`irfiles'"'=="" {
        local irfiles : dir "`irpath'" files "*IR*FL.dta"
    }

    local nir : word count `irfiles'
    if `nir'!=1 {
        display as error "Expected exactly one IR file in `irpath'; found `nir'."
        exit 601
    }

    local irfile : word 1 of `irfiles'
    local irfile = subinstr(`"`irfile'"',`"""',"",.)

    * Locate one PR file.
    local prfiles : dir "`prpath'" files "*PR*FL.DTA"
    if `"`prfiles'"'=="" {
        local prfiles : dir "`prpath'" files "*PR*FL.dta"
    }

    local npr : word count `prfiles'
    if `npr'!=1 {
        display as error "Expected exactly one PR file in `prpath'; found `npr'."
        exit 601
    }

    local prfile : word 1 of `prfiles'
    local prfile = subinstr(`"`prfile'"',`"""',"",.)

    local ir  "`irpath'/`irfile'"
    local hmr "`prpath'/`prfile'"

    **************************************************************************
    * 3A. BUILD HUSBAND KEYS FROM IR
    **************************************************************************

    use `"`ir'"', clear

    foreach required in v000 v001 v002 v034 v213 {
        capture confirm variable `required'
        if _rc {
            display as error "`country': IR variable `required' not found."
            exit 111
        }
    }

    keep if v213==1
    keep if v034>0 & v034<.

    keep v000 v001 v002 v034
    duplicates drop

    gen byte husband_of_pregnant_woman=1

    tempfile husband_keys
    save `husband_keys', replace

    **************************************************************************
    * 3B. LOAD PR AND CONSTRUCT ANALYSIS INDICATOR
    **************************************************************************

    use `"`hmr'"', clear
    keep if hv104==1

    foreach required in hv000 hv001 hv002 hvidx hb2 hb3 ///
                    hv001 hv021 hv022 hv023 hv028 {
        capture confirm variable `required'
        if _rc {
            display as error "`country': PR variable `required' not found."
            exit 111
        }
    }

    display as text "Variable descriptions:"
    describe hv001 hv021 hv022 hv023 hv028

    display as text "Variable labels:"
    foreach x in hv001 hv021 hv022 hv023 hv028 {
        local xlab : variable label `x'
        display as text "  `x': `xlab'"
    }

    gen double male_weight_kg=hb2/10 if hb2<9994 & hb2<.
    gen double male_height_m=hb3/1000 if hb3<9994 & hb3<.
    gen double male_bmi=male_weight_kg/(male_height_m^2) ///
        if !missing(male_weight_kg,male_height_m)
    replace male_bmi=. if male_bmi<10 | male_bmi>70
    gen byte male_underweight=male_bmi<18.5 if !missing(male_bmi)

    gen double male_sample_weight=hv028/1000000 ///
        if hv028>0 & hv028<.

    rename hv000 v000
    rename hv001 v001
    rename hv002 v002
    rename hvidx v034

    merge 1:1 v000 v001 v002 v034 using `husband_keys', ///
        gen(_merge_husband_key)

    replace husband_of_pregnant_woman=0 ///
        if missing(husband_of_pregnant_woman)

    gen byte husband_analysis = ///
        husband_of_pregnant_woman==1 ///
        & !missing(male_underweight) ///
        & hv028>0 & hv028<. ///
        & !missing(hv021,hv022)

    quietly count
    local n_all_males=r(N)

    quietly count if husband_analysis==1
    local n_husb_analysis=r(N)

    **************************************************************************
    * 3C. CHECK WEIGHT
    **************************************************************************

    quietly count if missing(hv028)
    local n_weight_missing_all=r(N)

    quietly count if hv028<=0 & !missing(hv028)
    local n_weight_nonpositive_all=r(N)

    quietly count if husband_of_pregnant_woman==1 ///
        & !missing(male_underweight) ///
        & missing(hv028)
    local n_weight_missing_analysis=r(N)

    quietly summarize hv028 if hv028>0 & hv028<., detail
    local weight_min=r(min)
    local weight_p1=r(p1)
    local weight_p50=r(p50)
    local weight_p99=r(p99)
    local weight_max=r(max)

    display as text "hv028 distribution among positive values:"
    summarize hv028 if hv028>0 & hv028<., detail

    display as text "hv028 availability by anthropometry and husband status:"
    tabulate husband_of_pregnant_woman ///
        if !missing(male_underweight), missing
    count if !missing(male_underweight) & missing(hv028)
    count if husband_of_pregnant_woman==1 ///
        & !missing(male_underweight) & missing(hv028)

    **************************************************************************
    * 3D. CHECK PSU: hv021 VERSUS hv001
    **************************************************************************

    quietly count if hv021!=v001 & !missing(hv021,v001)
    local n_hv021_hv001_diff=r(N)

    display as text "Rows where hv021 differs from hv001: `n_hv021_hv001_diff'"

    if `n_hv021_hv001_diff'>0 {
        tabulate hv021 v001 if hv021!=v001, missing
    }

    **************************************************************************
    * 3E. CHECK STRATA: hv022 VERSUS hv023
    **************************************************************************

    quietly count if hv022!=hv023 & !missing(hv022,hv023)
    local n_hv022_hv023_diff=r(N)

    display as text "Rows where hv022 differs from hv023: `n_hv022_hv023_diff'"

    preserve
        keep hv022 hv023
        duplicates drop
        sort hv022 hv023
        list hv022 hv023, noobs separator(0)
    restore

    **************************************************************************
    * 3F. CHECK WHETHER PSU IS NESTED IN hv022
    **************************************************************************

    preserve
        keep if !missing(hv021,hv022)
        keep hv021 hv022
        duplicates drop

        bysort hv021: gen byte psu_multi_strata=(_N>1)
        bysort hv021: keep if _n==1

        quietly count if psu_multi_strata==1
        local n_psu_multi_strata=r(N)

        display as text ///
            "Distinct hv021 PSUs appearing in multiple hv022 strata: " ///
            "`n_psu_multi_strata'"

        if `n_psu_multi_strata'>0 {
            list hv021 if psu_multi_strata==1, noobs
        }
    restore

    **************************************************************************
    * 3G. COUNTS OF STRATA, PSUs, AND SINGLETON STRATA
    **************************************************************************

    egen byte tag_strata_full=tag(hv022) if !missing(hv022)
    quietly count if tag_strata_full==1
    local n_strata_full=r(N)

    egen byte tag_psu_full=tag(hv022 hv021) ///
        if !missing(hv022,hv021)
    quietly count if tag_psu_full==1
    local n_psu_full=r(N)

    egen byte tag_strata_analysis=tag(hv022) if husband_analysis==1
    quietly count if tag_strata_analysis==1
    local n_strata_analysis=r(N)

    egen byte tag_psu_analysis=tag(hv022 hv021) if husband_analysis==1
    quietly count if tag_psu_analysis==1
    local n_psu_analysis=r(N)

    preserve
        keep if !missing(hv022,hv021)
        keep hv022 hv021
        duplicates drop
        bysort hv022: gen long n_psus_in_stratum=_N
        bysort hv022: keep if _n==1
        quietly count if n_psus_in_stratum==1
        local n_singleton_full=r(N)

        display as text "Singleton strata in full male sample: `n_singleton_full'"
        if `n_singleton_full'>0 {
            list hv022 n_psus_in_stratum if n_psus_in_stratum==1, noobs
        }
    restore

    preserve
        keep if husband_analysis==1
        keep hv022 hv021
        duplicates drop
        bysort hv022: gen long n_psus_in_stratum=_N
        bysort hv022: keep if _n==1
        quietly count if n_psus_in_stratum==1
        local n_singleton_analysis=r(N)

        display as text ///
            "Singleton represented strata in husband analysis: " ///
            "`n_singleton_analysis'"
        if `n_singleton_analysis'>0 {
            list hv022 n_psus_in_stratum if n_psus_in_stratum==1, noobs
        }
    restore

    display as text "Full sample strata: `n_strata_full'"
    display as text "Full sample PSUs: `n_psu_full'"
    display as text "Analysis represented strata: `n_strata_analysis'"
    display as text "Analysis represented PSUs: `n_psu_analysis'"

    **************************************************************************
    * 3H. PRIMARY SPECIFICATION: hv021 + hv022 + hv028
    **************************************************************************

    local est_hv021_hv022=.
    local se_hv021_hv022=.
    local ll_hv021_hv022=.
    local ul_hv021_hv022=.

    svyset hv021 [pw=male_sample_weight], ///
        strata(hv022) ///
        vce(linearized) ///
        singleunit(centered)

    svyset

    capture noisily svy, subpop(husband_analysis): mean male_underweight

    if !_rc {
        matrix T=r(table)
        local est_hv021_hv022=100*T[1,1]
        local se_hv021_hv022 =100*T[2,1]
        local ll_hv021_hv022 =100*T[5,1]
        local ul_hv021_hv022 =100*T[6,1]
    }

    **************************************************************************
    * 3I. ALTERNATIVE PSU: hv001 + hv022 + hv028
    **************************************************************************

    local est_hv001_hv022=.
    local se_hv001_hv022=.

    svyset v001 [pw=male_sample_weight], ///
        strata(hv022) ///
        vce(linearized) ///
        singleunit(centered)

    capture quietly svy, subpop(husband_analysis): mean male_underweight

    if !_rc {
        matrix T_alt_psu=r(table)
        local est_hv001_hv022=100*T_alt_psu[1,1]
        local se_hv001_hv022 =100*T_alt_psu[2,1]
    }

    **************************************************************************
    * 3J. ALTERNATIVE STRATA: hv021 + hv023 + hv028
    **************************************************************************

    local est_hv021_hv023=.
    local se_hv021_hv023=.

    svyset hv021 [pw=male_sample_weight], ///
        strata(hv023) ///
        vce(linearized) ///
        singleunit(centered)

    capture quietly svy, subpop(husband_analysis): mean male_underweight

    if !_rc {
        matrix T_alt_strata=r(table)
        local est_hv021_hv023=100*T_alt_strata[1,1]
        local se_hv021_hv023 =100*T_alt_strata[2,1]
    }

    **************************************************************************
    * 3K. WEIGHTED MEAN WITHOUT CLUSTER/STRATA ADJUSTMENT
    **************************************************************************

    local est_srs_weighted=.
    local se_srs_weighted=.

    svyset _n [pw=male_sample_weight], vce(linearized)

    capture quietly svy, subpop(husband_analysis): mean male_underweight

    if !_rc {
        matrix T_srs=r(table)
        local est_srs_weighted=100*T_srs[1,1]
        local se_srs_weighted =100*T_srs[2,1]
    }

    **************************************************************************
    * 3L. DISPLAY COMPARISON
    **************************************************************************

    display as result "Specification comparison"
    display as text ///
        "hv021 + hv022: `est_hv021_hv022'  SE `se_hv021_hv022'"
    display as text ///
        "hv001 + hv022: `est_hv001_hv022'  SE `se_hv001_hv022'"
    display as text ///
        "hv021 + hv023: `est_hv021_hv023'  SE `se_hv021_hv023'"
    display as text ///
        "Weighted SRS:  `est_srs_weighted'  SE `se_srs_weighted'"

    **************************************************************************
    * 3M. POST AUDIT RESULTS
    **************************************************************************

    post `auditpost' ///
        ("`survey_id'") ///
        ("`country'") ///
        ("`survey_year'") ///
        (`n_all_males') ///
        (`n_husb_analysis') ///
        (`n_strata_full') ///
        (`n_psu_full') ///
        (`n_strata_analysis') ///
        (`n_psu_analysis') ///
        (`n_singleton_full') ///
        (`n_singleton_analysis') ///
        (`n_hv021_hv001_diff') ///
        (`n_hv022_hv023_diff') ///
        (`n_psu_multi_strata') ///
        (`n_weight_missing_all') ///
        (`n_weight_nonpositive_all') ///
        (`n_weight_missing_analysis') ///
        (`weight_min') ///
        (`weight_p1') ///
        (`weight_p50') ///
        (`weight_p99') ///
        (`weight_max') ///
        (`est_hv021_hv022') ///
        (`se_hv021_hv022') ///
        (`ll_hv021_hv022') ///
        (`ul_hv021_hv022') ///
        (`est_hv001_hv022') ///
        (`se_hv001_hv022') ///
        (`est_hv021_hv023') ///
        (`se_hv021_hv023') ///
        (`est_srs_weighted') ///
        (`se_srs_weighted')
}

postclose `auditpost'

********************************************************************************
* 4. EXPORT AUDIT TABLE
********************************************************************************

use `audit_results', clear

format weight_min weight_p1 weight_p50 weight_p99 weight_max %15.0fc

foreach x of varlist est_* se_* ll_* ul_* {
    format `x' %9.3f
}

sort country survey_year

export delimited using ///
    "$out/ssa_survey_design_audit.csv", replace

save "$out/ssa_survey_design_audit.dta", replace

list country survey_year n_husb_analysis ///
    n_strata_full n_psu_full ///
    n_hv021_hv001_diff n_hv022_hv023_diff ///
    n_psu_multi_strata n_singleton_full ///
    est_hv021_hv022 se_hv021_hv022 ///
    est_hv001_hv022 se_hv001_hv022 ///
    est_hv021_hv023 se_hv021_hv023, ///
    noobs abbreviate(24)

display _newline
display as result "Survey-design audit complete."
display as text "$out/ssa_survey_design_audit.log"
display as text "$out/ssa_survey_design_audit.csv"

log close
********************************************************************************
