********************************************************************************
* 070_ssa_direct_husbands_svy.do
*
* PURPOSE
*   For each finalized SSA survey with standard male-subsample weighting:
*     1. Identify currently pregnant women: v213 == 1
*     2. Identify women with a positive husband line number: v034 > 0
*     3. Match those women to their husbands in the PR/HMR
*     4. Track the wife-level matching funnel
*     5. Estimate underweight among UNIQUE matched husbands using:
*
*            PSU     = hv021
*            strata  = hv022
*            pweight = hv028
*
*        and retrieve the estimate, standard error, and 95% confidence interval
*        from r(table) after:
*
*            svy, subpop(husband_analysis): mean male_underweight
*
* IMPORTANT
*   The survey mean is estimated from the full male PR/HMR sample, with the
*   husbands of pregnant women marked as the analysis subpopulation. This is
*   preferable to deleting all other men before svy estimation.
*
*   If one man is linked to more than one currently pregnant wife, he is counted
*   once in the husband prevalence estimate. The wife-level merge diagnostics
*   still count each pregnant woman separately.
*
* INCLUDED
*   Angola 2023
*   DR Congo 2023
*   Gabon 2019
*   Ghana 2022
*   Kenya 2022
*   Lesotho 2023
*   Sierra Leone 2019
*   Tanzania 2022
*   Uganda 2016
*
* EXCLUDED
*   South Africa 2016 requires the survey-specific adult-health weight and
*   should be handled in a separate do-file.
*
* OUTPUT
*   /Users/sidhpandit/Desktop/data/ssa husband underweight results/
*   ssa_direct_husband_underweight_svy.csv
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

********************************************************************************
* 1. SURVEY MANIFEST
********************************************************************************

tempfile manifest results
tempname manpost outpost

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

postfile `outpost' ///
    str20 survey_id ///
    str30 country ///
    str12 survey_year ///
    long n_pregnant_all ///
    long n_preg_husb_line ///
    long n_wife_husb_unmatch ///
    long n_wife_husb_match ///
    long n_wife_husb_validbmi ///
    long n_unique_husb_match ///
    long n_unique_husb_validbmi ///
    long n_analysis_psus ///
    long n_analysis_strata ///
    double pct_wife_husb_match ///
    double husb_uw_percent ///
    double husb_uw_se ///
    double husb_uw_ci_low ///
    double husb_uw_ci_high ///
    double design_df ///
    using `results', replace

********************************************************************************
* 3. LOOP THROUGH SURVEYS
********************************************************************************

use `manifest', clear
quietly count
local nsurveys = r(N)

forvalues i=1/`nsurveys' {

    * Reload manifest because each iteration opens other datasets.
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

    * Locate IR file.
    local irfiles : dir "`irpath'" files "*IR*FL.DTA"
    if `"`irfiles'"'=="" {
        local irfiles : dir "`irpath'" files "*IR*FL.dta"
    }

    local nir : word count `irfiles'
    if `nir'!=1 {
        display as error "Expected exactly one IR file in:"
        display as error "`irpath'"
        display as error "Found `nir'."
        exit 601
    }

    local irfile : word 1 of `irfiles'
    local irfile = subinstr(`"`irfile'"',`"""',"",.)

    * Locate PR file.
    local prfiles : dir "`prpath'" files "*PR*FL.DTA"
    if `"`prfiles'"'=="" {
        local prfiles : dir "`prpath'" files "*PR*FL.dta"
    }

    local npr : word count `prfiles'
    if `npr'!=1 {
        display as error "Expected exactly one PR file in:"
        display as error "`prpath'"
        display as error "Found `npr'."
        exit 601
    }

    local prfile : word 1 of `prfiles'
    local prfile = subinstr(`"`prfile'"',`"""',"",.)

    local ir  "`irpath'/`irfile'"
    local hmr "`prpath'/`prfile'"

    **************************************************************************
    * 3A. BUILD CLEAN MALE PR/HMR FILE
    **************************************************************************

    use `"`hmr'"', clear
    keep if hv104==1

    foreach required in hb2 hb3 hv021 hv022 hv028 {
        capture confirm variable `required'
        if _rc {
            display as error "`country': required variable `required' not found."
            exit 111
        }
    }

    capture drop male_weight_kg male_height_m male_bmi
    capture drop male_underweight male_anthro_valid
    capture drop male_nonmeasurement_reason male_sample_weight

    * Clean raw anthropometry.
    gen double male_weight_kg = hb2/10 ///
        if hb2<9994 & hb2<.

    gen double male_height_m = hb3/1000 ///
        if hb3<9994 & hb3<.

    gen byte male_anthro_valid = ///
        !missing(male_weight_kg,male_height_m)

    gen double male_bmi = ///
        male_weight_kg/(male_height_m^2) ///
        if male_anthro_valid==1

    replace male_bmi=. if male_bmi<10 | male_bmi>70

    gen byte male_underweight = ///
        male_bmi<18.5 if !missing(male_bmi)

    * Scale weight for readability. Scaling by a constant does not change means.
    gen double male_sample_weight=hv028/1000000 ///
        if hv028>0 & hv028<.

    * Optional nonmeasurement reason.
    gen byte male_nonmeasurement_reason=.
    replace male_nonmeasurement_reason=1 ///
        if hb2==9994 | hb3==9994
    replace male_nonmeasurement_reason=2 ///
        if hb2==9995 | hb3==9995
    replace male_nonmeasurement_reason=3 ///
        if hb2==9996 | hb3==9996

    label define male_nonmeasurement_lbl ///
        1 "Not present" ///
        2 "Refused" ///
        3 "Other", replace

    label values male_nonmeasurement_reason male_nonmeasurement_lbl

    * Create common merge identifiers.
    rename hv000 v000
    rename hv001 v001
    rename hv002 v002
    rename hvidx v034

    keep v000 v001 v002 v034 ///
        hv021 hv022 hv028 male_sample_weight ///
        male_bmi male_underweight male_anthro_valid ///
        male_nonmeasurement_reason

    isid v000 v001 v002 v034

    tempfile all_men
    save `all_men', replace

    **************************************************************************
    * 3B. PREPARE PREGNANT WOMEN
    **************************************************************************

    use `"`ir'"', clear

    quietly count if v213==1
    local n_pregnant_all=r(N)

    keep if v213==1
    keep if v034>0 & v034<.

    quietly count
    local n_with_line=r(N)

    keep v000 v001 v002 v034

    * Save wife-level file for the matching funnel.
    tempfile pregnant_wives
    save `pregnant_wives', replace

    * Create unique husband keys for the prevalence subpopulation.
    duplicates tag v000 v001 v002 v034, gen(n_other_preg_wives)
    gen byte multiple_pregnant_wives = n_other_preg_wives>0

    bysort v000 v001 v002 v034: keep if _n==1
    gen byte husband_of_pregnant_woman=1

    keep v000 v001 v002 v034 ///
        husband_of_pregnant_woman multiple_pregnant_wives

    tempfile pregnant_husband_keys
    save `pregnant_husband_keys', replace

    **************************************************************************
    * 3C. WIFE-LEVEL MATCHING FUNNEL
    **************************************************************************

    use `pregnant_wives', clear

    merge m:1 v000 v001 v002 v034 ///
        using `all_men', gen(_merge_husband)

    drop if _merge_husband==2

    quietly count if _merge_husband==1
    local n_unmatched=r(N)

    quietly count if _merge_husband==3
    local n_matched=r(N)

    quietly count if _merge_husband==3 ///
        & !missing(male_underweight,male_sample_weight)
    local n_women_valid_bmi=r(N)

    local pct_match=.
    if `n_with_line'>0 {
        local pct_match=100*`n_matched'/`n_with_line'
    }

    **************************************************************************
    * 3D. FULL MALE SAMPLE + HUSBAND SUBPOPULATION
    **************************************************************************

    use `all_men', clear

    merge 1:1 v000 v001 v002 v034 ///
        using `pregnant_husband_keys', gen(_merge_preg_husband)

    replace husband_of_pregnant_woman=0 ///
        if missing(husband_of_pregnant_woman)

    gen byte husband_analysis = ///
        husband_of_pregnant_woman==1 ///
        & !missing(male_underweight) ///
        & male_sample_weight>0 & male_sample_weight<. ///
        & !missing(hv021,hv022)

    quietly count if husband_of_pregnant_woman==1
    local n_unique_matched=r(N)

    quietly count if husband_analysis==1
    local n_unique_valid=r(N)

    * Number of represented PSUs and strata in the analytic husband sample.
    egen byte tag_analysis_psu = tag(hv021) if husband_analysis==1
    quietly count if tag_analysis_psu==1
    local n_analysis_psus=r(N)

    egen byte tag_analysis_stratum = tag(hv022) if husband_analysis==1
    quietly count if tag_analysis_stratum==1
    local n_analysis_strata=r(N)

    **************************************************************************
    * 3E. SURVEY-WEIGHTED MEAN AND 95% CONFIDENCE INTERVAL
    **************************************************************************

    svyset hv021 [pw=male_sample_weight], ///
        strata(hv022) ///
        vce(linearized) ///
        singleunit(centered)

    local husband_uw=.
    local husband_se=.
    local husband_ll=.
    local husband_ul=.
    local husband_df=.

    quietly count if husband_analysis==1

    if r(N)>0 {

        quietly svy, subpop(husband_analysis): mean male_underweight

        matrix husband_table=r(table)

        * r(table) rows:
        *   1 = b
        *   2 = se
        *   5 = lower 95% CI
        *   6 = upper 95% CI
        *   7 = design df

        local husband_uw =100*husband_table[1,1]
        local husband_se =100*husband_table[2,1]
        local husband_ll =100*husband_table[5,1]
        local husband_ul =100*husband_table[6,1]
        local husband_df =   husband_table[7,1]
    }

    **************************************************************************
    * 3F. DISPLAY RESULTS
    **************************************************************************

    display as text "Pregnant women, v213==1: `n_pregnant_all'"
    display as text "Pregnant women with positive v034: `n_with_line'"
    display as text "Pregnant women whose husband did not match: `n_unmatched'"
    display as text "Pregnant women whose husband matched: `n_matched'"
    display as text "Pregnant women with matched husband and valid BMI: `n_women_valid_bmi'"
    display as text "Unique matched husbands: `n_unique_matched'"
    display as text "Unique matched husbands in analysis: `n_unique_valid'"
    display as text "Analysis PSUs: `n_analysis_psus'"
    display as text "Analysis strata: `n_analysis_strata'"
    display as text "Husband match percent: `pct_match'"
    display as text "Husband underweight percent: `husband_uw'"
    display as text "Standard error: `husband_se'"
    display as text "95% CI: [`husband_ll', `husband_ul']"
    display as text "Design df: `husband_df'"

    post `outpost' ///
        ("`survey_id'") ///
        ("`country'") ///
        ("`survey_year'") ///
        (`n_pregnant_all') ///
        (`n_with_line') ///
        (`n_unmatched') ///
        (`n_matched') ///
        (`n_women_valid_bmi') ///
        (`n_unique_matched') ///
        (`n_unique_valid') ///
        (`n_analysis_psus') ///
        (`n_analysis_strata') ///
        (`pct_match') ///
        (`husband_uw') ///
        (`husband_se') ///
        (`husband_ll') ///
        (`husband_ul') ///
        (`husband_df')
}

postclose `outpost'

********************************************************************************
* 4. EXPORT RESULTS
********************************************************************************

use `results', clear

format pct_wife_husb_match %9.2f
format husb_uw_percent %9.2f
format husb_uw_se %9.2f
format husb_uw_ci_low %9.2f
format husb_uw_ci_high %9.2f
format design_df %12.0f

sort country survey_year

export delimited using ///
    "$out/ssa_direct_husband_underweight_svy.csv", replace

save ///
    "$out/ssa_direct_husband_underweight_svy.dta", replace

display _newline
display as result "Completed all SSA husband analyses with survey CIs."
display as text "$out/ssa_direct_husband_underweight_svy.csv"
********************************************************************************
