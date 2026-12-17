********************************************************************************
* 03_husbands_nonpregnant_reweighted.do
*
* One output:
*   03_husbands_nonpregnant_reweighted_results.csv
*
* Each measured husband of a nonpregnant wife receives:
*   male_weight x
*   (weighted pregnant wives in her characteristic cell /
*    weighted nonpregnant wives in her characteristic cell)
*
* Wife cells:
*   agebin2 parity_bs rural less_edu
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
    double husband_underweight_reweighted ///
    long n_pregnant ///
    long n_nonpregnant ///
    long n_nonpreg_husband_line_reported ///
    long n_nonpreg_husband_matched ///
    double pct_nonpreg_matched ///
    long n_measurement_applicable ///
    long n_husband_measured ///
    double pct_measured ///
    double pct_not_present ///
    double pct_refused ///
    double pct_other_not_measured ///
    long n_husbands_used ///
    double pct_pregnant_dropped ///
    double effective_n ///
    str120 notes ///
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
    foreach v in v000 v001 v002 v003 v005 v008 v012 v025 v034 ///
        v106 v201 v213 v214 v215 v501 b3_01 {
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

    gen byte wife_agebin2=.
    replace wife_agebin2=1 if inrange(v012,15,19)
    replace wife_agebin2=2 if inrange(v012,20,24)
    replace wife_agebin2=3 if inrange(v012,25,29)
    replace wife_agebin2=4 if inrange(v012,30,34)
    replace wife_agebin2=5 if inrange(v012,35,49)

    gen byte rural=.
    replace rural=0 if v025==1
    replace rural=1 if v025==2

    gen byte wife_less_edu=.
    replace wife_less_edu=1 if inlist(v106,0,1)
    replace wife_less_edu=0 if inlist(v106,2,3)

    gen byte parity=.
    replace parity=1 if v201==0
    replace parity=2 if v201==1
    replace parity=3 if v201==2
    replace parity=4 if v201>=3 & !missing(v201)

    gen double birth_space=.
    replace birth_space=(v008-b3_01)+9 ///
        if preg==0 & !missing(v008,b3_01)
    replace birth_space=(v008-b3_01)+(9-gestdur) ///
        if preg==1 & !missing(v008,b3_01,gestdur)

    gen byte bs=.
    replace bs=1 if birth_space<24 & !missing(birth_space)
    replace bs=2 if inrange(birth_space,24,36)
    replace bs=3 if birth_space>36 & !missing(birth_space)

    gen byte wife_parity_bs=.
    replace wife_parity_bs=1 if parity==1
    local category=2
    foreach p of numlist 2/4 {
        foreach b of numlist 1/3 {
            replace wife_parity_bs=`category' if parity==`p' & bs==`b'
            local ++category
        }
    }

    quietly count if preg==1
    local n_pregnant=r(N)
    quietly count if preg==0
    local n_nonpregnant=r(N)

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

    gen byte valid_husband_bmi=husband_matched ///
        & !missing(male_weight,husband_underweight)

    quietly count if preg==0 & v034>0 & !missing(v034)
    local n_line=r(N)
    quietly count if preg==0 & husband_matched
    local n_match=r(N)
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
        quietly count if preg==0 & husband_matched ///
            & !missing(male_weight,husband_hb13)
        local n_app=r(N)
        quietly count if preg==0 & husband_matched ///
            & !missing(male_weight) & husband_hb13==0
        local n_measured=r(N)
        if `n_app'>0 {
            local p_measured=100*`n_measured'/`n_app'
            quietly count if preg==0 & husband_matched ///
                & !missing(male_weight) & husband_hb13==3
            local p_np=100*r(N)/`n_app'
            quietly count if preg==0 & husband_matched ///
                & !missing(male_weight) & husband_hb13==4
            local p_ref=100*r(N)/`n_app'
            quietly count if preg==0 & husband_matched ///
                & !missing(male_weight) & !missing(husband_hb13) & !inlist(husband_hb13,0,3,4)
            local p_other=100*r(N)/`n_app'
        }
    }

    local binvars "wife_agebin2 wife_parity_bs rural wife_less_edu"
    local k : word count `binvars'
    egen byte complete_match=rownonmiss(`binvars')
    replace complete_match=(complete_match==`k')
    egen long bin_match=group(`binvars') if complete_match

    bysort bin_match: egen long n_preg_bin=total(preg==1) if complete_match
    bysort bin_match: egen long n_nonpreg_bin=total(preg==0) if complete_match

    quietly count if preg==1 & !complete_match
    local n_missing=r(N)
    quietly count if preg==1 & complete_match & n_nonpreg_bin==0
    local n_unsupported=r(N)
    local pct_drop=.
    if `n_pregnant'>0 local pct_drop=100*(`n_missing'+`n_unsupported')/`n_pregnant'

    egen double preg_cell_weight=total(v005) ///
        if preg==1 & complete_match, by(bin_match)
    egen double nonpreg_cell_weight=total(v005) ///
        if preg==0 & complete_match, by(bin_match)
    egen double transfer_preg=mean(preg_cell_weight), by(bin_match)
    egen double transfer_nonpreg=mean(nonpreg_cell_weight), by(bin_match)

    gen double final_weight=male_weight*transfer_preg/transfer_nonpreg ///
        if preg==0 & valid_husband_bmi & complete_match ///
        & n_preg_bin>0 & n_nonpreg_bin>0

    quietly count if preg==0 & !missing(husband_underweight,final_weight)
    local n_used=r(N)

    local uw=.
    quietly summarize husband_underweight [aw=final_weight] ///
        if preg==0 & !missing(husband_underweight,final_weight)
    if r(N)>0 local uw=r(mean)

    local effn=.
    quietly summarize final_weight ///
        if preg==0 & !missing(husband_underweight,final_weight)
    if r(N)>0 {
        local sumw=r(sum)
        gen double fw2=final_weight^2 ///
            if preg==0 & !missing(husband_underweight,final_weight)
        quietly summarize fw2 if !missing(fw2)
        local sumw2=r(sum)
        if `sumw2'>0 local effn=(`sumw'^2)/`sumw2'
    }

    local note=""
    if missing(`uw') local note="No usable reweighted husband estimate"
    else if `effn'<50 local note="Very low effective sample size (<50)"
    else if `effn'<100 local note="Low effective sample size (<100)"
    if `pct_drop'>5 & `pct_drop'<. ///
        local note=trim("`note' More than 5% of pregnant target dropped.")

    post `results' ("`survey_id'") ("`country'") (`survey_year') ///
        (`uw') (`n_pregnant') (`n_nonpregnant') (`n_line') (`n_match') ///
        (`pct_match') (`n_app') (`n_measured') (`p_measured') ///
        (`p_np') (`p_ref') (`p_other') (`n_used') (`pct_drop') ///
        (`effn') ("`note'")
}
postclose `results'
use `resultdata', clear
sort country survey_year
format husband_underweight_reweighted %9.4f
format pct_* %9.2f
format effective_n %12.1f
save "$output_dir/03_husbands_nonpregnant_reweighted_results.dta", replace
export delimited using ///
    "$output_dir/03_husbands_nonpregnant_reweighted_results.csv", replace
display as result ///
    "Created: $output_dir/03_husbands_nonpregnant_reweighted_results.csv"
********************************************************************************
