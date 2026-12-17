********************************************************************************
* 02_husbands_pregnant_direct.do
*
* One output:
*   02_husbands_pregnant_direct_results.csv
*
* Women are restricted to ages 15-49 and currently married.
* Measurement percentages use matched husbands in positive-hv028 households
* with a nonmissing hb13 result as the applicable measurement denominator.
********************************************************************************
clear all
set more off
version 17
set maxvar 32767
global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"
capture mkdir "$output_dir"

tempfile manifest
clear
input ///
    str14 survey_id str30 country int survey_year ///
    str244 ir_path str244 pr_folder str244 hr_folder

"AO2023" "Angola" 2023 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/AOIR81DT - angola 2023 IR" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/AOPR81DT - angola 2023 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/AOHR81DT - angola 2023 hr"
"CD2023" "DR Congo" 2023 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/CDIR81DT - congo dr 2023" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/CDPR81DT - drc 2023 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/CDHR81DT - drc 2023 hr"
"GA2019" "Gabon" 2019 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/GAIR71DT - gabon 2019" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/GAPR71DT - gabon 2019 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/GAHR71DT - gabon 2019 hr"
"GH2022" "Ghana" 2022 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR8CDT - ghana 2022" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/GHPR8CDT - ghana 2022 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/GHHR8CDT - ghana 2022 hr"
"KE2022" "Kenya" 2022 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR8CDT - kenya 2022" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/KEPR8CDT - kenya 2022 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/KEHR8CDT - kenya 2022 hr"
"LS2023" "Lesotho" 2023 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/LSIR81DT - lesotho 2023" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/LSPR81DT - lesotho 2023 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/LSHR81DT - lesotho 2023 hr"
"SL2019" "Sierra Leone" 2019 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/SLIR7ADT - sierra leone 2019" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/SLPR7ADT - sierra leone 2019 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/SLHR7ADT - sierra leone 2019 hr"
"ZA2016" "South Africa" 2016 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/ZAIR71DT - south africa 2016" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/ZAPR71DT - south africa 2016 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/ZAHR71DT - south africa 2016 hr"
"TZ2022" "Tanzania" 2022 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/TZIR82DT - tanzania 2022" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/TZPR82DT - tanzania 2022 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/TZHR82DT - tanzania 2022 hr"
"UG2016" "Uganda" 2016 ///
"/Users/sidhpandit/Desktop/data/ssa individual recodes/UGIR7BDT - uganda 2016 ir" ///
"/Users/sidhpandit/Desktop/data/ssa hmr/UGPR7BDT - uganda 2016 hmr" ///
"/Users/sidhpandit/Desktop/data/ssa hr/UGHR7BDT - uganda 2016 hr"
"BD2022" "Bangladesh" 2022 ///
"/Users/sidhpandit/Desktop/data/asia individual recodes/BDIR81DT - bangladesh 2022 ir" ///
"/Users/sidhpandit/Desktop/data/asia hmr/BDPR81DT - bangladesh hmr 2022" ///
"/Users/sidhpandit/Desktop/data/asia hr/BDHR81DT - bangladesh hr 2022"
"NP2022" "Nepal" 2022 ///
"/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR82DT - nepal 2022 ir" ///
"/Users/sidhpandit/Desktop/data/asia hmr/NPPR82DT - nepal hmr 2022" ///
"/Users/sidhpandit/Desktop/data/asia hr/NPHR82DT - nepal hr 2022"
end
save `manifest', replace
local nsurveys = _N

capture program drop locate_file
program define locate_file, rclass
    syntax, Path(string) Type(string)
    local files ""
    local lower = lower(`"`path'"')
    if substr(`"`lower'"',-4,4)==".dta" {
        capture confirm file `"`path'"'
        return scalar found = !_rc
        return local filepath `"`path'"'
        exit
    }
    local files : dir `"`path'"' files "*`type'*FL.DTA"
    if `"`files'"'=="" local files : dir `"`path'"' files "*`type'*FL.dta"
    local n : word count `files'
    if `n'!=1 {
        return scalar found = 0
        return local filepath ""
        exit
    }
    local f : word 1 of `files'
    local f = subinstr(`"`f'"',`"""',"",.)
    return scalar found = 1
    return local filepath `"`path'/`f'"'
end

tempname results
tempfile resultdata
postfile `results' ///
    str14 survey_id str30 country int survey_year ///
    double husband_underweight_direct ///
    long n_pregnant ///
    long n_husband_line_reported ///
    long n_husband_matched ///
    double pct_husband_not_in_household ///
    double pct_line_reported_matched ///
    long n_measurement_applicable ///
    long n_husband_measured ///
    double pct_measured ///
    double pct_not_present ///
    double pct_refused ///
    double pct_other_not_measured ///
    str100 notes ///
    using `resultdata', replace

forvalues s=1/`nsurveys' {
    quietly use `manifest', clear
    local survey_id=survey_id[`s']
    local country=country[`s']
    local survey_year=survey_year[`s']
    local ir_path=ir_path[`s']
    local pr_folder=pr_folder[`s']
    local hr_folder=hr_folder[`s']

    locate_file, path(`"`ir_path'"') type("IR")
    local ir_ok = r(found)
    local ir_file `"`r(filepath)'"'
    locate_file, path(`"`pr_folder'"') type("PR")
    local pr_ok = r(found)
    local pr_file `"`r(filepath)'"'
    locate_file, path(`"`hr_folder'"') type("HR")
    local hr_ok = r(found)
    local hr_file `"`r(filepath)'"'

    if !`ir_ok' | !`pr_ok' | !`hr_ok' {
        post `results' ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) (.) (.) (.) (.) (.) ///
            ("IR/PR/HR file missing")
        continue
    }

    tempfile husbands households

    local prload ""
    foreach v in hv000 hv001 hv002 hvidx hv104 hv105 hb1 hb13 hb40 hv028 {
        capture quietly describe `v' using `"`pr_file'"'
        if !_rc local prload "`prload' `v'"
    }
    use `prload' using `"`pr_file'"', clear
    capture confirm variable hv104
    if _rc continue
    keep if hv104==1
    rename hv000 v000
    rename hv001 v001
    rename hv002 v002
    rename hvidx v034
    capture rename hv105 husband_hv105
    capture rename hb1 husband_hb1
    capture rename hb13 husband_hb13
    capture rename hb40 husband_hb40
    capture rename hv028 pr_hv028
    isid v000 v001 v002 v034

    gen double husband_bmi = .
    capture confirm variable husband_hb40
    if !_rc {
        replace husband_bmi = husband_hb40/100 ///
            if husband_hb40<9996 & husband_hb40<.
        replace husband_bmi = . if husband_bmi<10 | husband_bmi>70
    }
    gen byte husband_underweight = husband_bmi<18.5 if !missing(husband_bmi)
    save `husbands', replace

    use `"`hr_file'"', clear
    capture isid hv000 hv001 hv002
    if _rc continue
    local hhkeep "hv000 hv001 hv002"
    capture confirm variable hv028
    if !_rc local hhkeep "`hhkeep' hv028"
    keep `hhkeep'
    rename hv000 v000
    rename hv001 v001
    rename hv002 v002
    capture rename hv028 hh_hv028
    save `households', replace

    local irload ""
    foreach v in v000 v001 v002 v003 v005 v012 v034 v213 v214 v215 v501 {
        capture quietly describe `v' using `"`ir_file'"'
        if !_rc local irload "`irload' `v'"
    }
    use `irload' using `"`ir_file'"', clear
    keep if inrange(v012,15,49) & v501==1

    gen double moperiod = .
    capture confirm variable v215
    if !_rc {
        replace moperiod=1 if inrange(v215,101,128)
        replace moperiod=2 if inrange(v215,129,156)
        replace moperiod=3 if inrange(v215,157,184)
        replace moperiod=4 if inrange(v215,185,198)
        replace moperiod=1 if inrange(v215,201,204)
        replace moperiod=2 if inrange(v215,205,208)
        replace moperiod=3 if inrange(v215,209,213)
        forvalues month=1/11 {
            replace moperiod=`month' if v215==300+`month'
        }
    }
    gen double gestdur=moperiod if v213==1
    capture confirm variable v214
    if !_rc replace gestdur=v214 if v213==1 & missing(gestdur) ///
        & inrange(v214,1,11)
    gen byte preg=.
    replace preg=0 if v213==0
    replace preg=1 if v213==1 & gestdur>=3 & !missing(gestdur)

    keep if preg==1
    local n_pregnant=_N

    gen byte husband_not_in_household=(v034==0)
    gen byte husband_line_reported=(v034>0 & !missing(v034))

    merge m:1 v000 v001 v002 using `households', gen(_merge_hr)
    drop if _merge_hr==2
    merge m:1 v000 v001 v002 v034 using `husbands', gen(_merge_pr)
    drop if _merge_pr==2

    gen byte husband_matched=(_merge_pr==3)
    gen double male_weight=.
    capture confirm variable hh_hv028
    if !_rc replace male_weight=hh_hv028 if hh_hv028>0 & hh_hv028<.
    capture confirm variable pr_hv028
    if !_rc replace male_weight=pr_hv028 ///
        if missing(male_weight) & pr_hv028>0 & pr_hv028<.

    quietly count if husband_line_reported
    local n_line=r(N)
    quietly count if husband_matched
    local n_match=r(N)
    quietly count if husband_not_in_household
    local n_not_hh=r(N)

    local pct_not_hh=.
    if `n_pregnant'>0 local pct_not_hh=100*`n_not_hh'/`n_pregnant'
    local pct_match=.
    if `n_line'>0 local pct_match=100*`n_match'/`n_line'

    local n_app=0
    local n_measured=0
    local p_measured=.
    local p_np=.
    local p_ref=.
    local p_other=.

    capture confirm variable husband_hb13
    if !_rc {
        quietly count if husband_matched & !missing(male_weight) ///
            & !missing(husband_hb13)
        local n_app=r(N)

        quietly count if husband_matched & !missing(male_weight) ///
            & husband_hb13==0
        local n_measured=r(N)

        if `n_app'>0 {
            local p_measured=100*`n_measured'/`n_app'
            quietly count if husband_matched & !missing(male_weight) ///
                & husband_hb13==3
            local p_np=100*r(N)/`n_app'
            quietly count if husband_matched & !missing(male_weight) ///
                & husband_hb13==4
            local p_ref=100*r(N)/`n_app'
            quietly count if husband_matched & !missing(male_weight) ///
                & !missing(husband_hb13) & !inlist(husband_hb13,0,3,4)
            local p_other=100*r(N)/`n_app'
        }
    }

    local uw=.
    quietly summarize husband_underweight [aw=male_weight] ///
        if husband_matched & husband_hb13==0 ///
        & !missing(husband_underweight,male_weight)
    if r(N)>0 local uw=r(mean)

    local note=""
    if missing(`uw') local note="No usable direct husband estimate"
    else if `n_measured'<50 local note="Direct estimate based on fewer than 50 measured husbands"

    post `results' ("`survey_id'") ("`country'") (`survey_year') ///
        (`uw') (`n_pregnant') (`n_line') (`n_match') ///
        (`pct_not_hh') (`pct_match') (`n_app') (`n_measured') ///
        (`p_measured') (`p_np') (`p_ref') (`p_other') ("`note'")
}
postclose `results'
use `resultdata', clear
sort country survey_year
format husband_underweight_direct %9.4f
format pct_* %9.2f
save "$output_dir/02_husbands_pregnant_direct_results.dta", replace
export delimited using ///
    "$output_dir/02_husbands_pregnant_direct_results.csv", replace
display as result ///
    "Created: $output_dir/02_husbands_pregnant_direct_results.csv"
********************************************************************************
