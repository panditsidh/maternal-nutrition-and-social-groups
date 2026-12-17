********************************************************************************
* 071_appendix_sample_linkage_diagnostics.do
*
* PURPOSE
*   Build an appendix diagnostic table for the multicountry prepregnancy-
*   underweight analysis.
*
* WOMEN'S COLUMNS CALCULATED HERE
*   (a) n_preg_complete_bmi
*       Eligible pregnant women (>=3 months gestation) with:
*           - nonmissing FINAL reweighting variables, AND
*           - nonmissing valid BMI.
*
*       n_nonpreg_complete_bmi
*       Nonpregnant women with:
*           - nonmissing FINAL reweighting variables, AND
*           - nonmissing valid BMI.
*
*   (b) n_preg_dropped
*       Number of eligible pregnant target women dropped from reweighting
*       because:
*           1. at least one matching variable is missing, OR
*           2. their matching cell has no nonpregnant donor.
*
*       pct_preg_dropped
*       Unweighted percent of all eligible pregnant target women dropped.
*
* HUSBAND-LINKAGE COLUMNS
*   (c) n_preg_women_living_with_husband
*       Calculated from the women's IR file when v034 and v135 are available:
*           - currently pregnant (v213==1; NO >=3-month restriction)
*           - currently in union (v501==1 or 2)
*           - woman is a usual household resident (v135==1)
*           - husband/partner has a valid household line number (v034)
*
*   The following columns are intentionally created but LEFT MISSING for now:
*       male_anthropometry_available
*       n_husbands_matched
*       pct_preg_matched_husband
*       n_matched_husbands_valid_bmi
*       pct_matched_husbands_valid_bmi
*
*   Reason: the male anthropometry/linkage file differs across surveys
*   (MR vs household-member/HMR modules and sometimes module-specific weights).
*   These columns can be filled in survey by survey later without changing the
*   women's diagnostics.
*
* FINAL REWEIGHTING SPECIFICATION
*   agebin2 + parity_bs + rural + less_edu + inunion
*
* PREGNANCY DEFINITION FOR PP REWEIGHTING
*   nonpregnant target donors: v213==0
*   pregnant target:          v213==1 and gestational duration >=3 months
*
* OUTPUTS
*   All survey rounds:
*     appendix_sample_linkage_diagnostics_all_surveys.dta/.csv
*
*   Most recent usable PP-underweight survey per country:
*     appendix_sample_linkage_diagnostics_latest.dta/.csv/.xlsx
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 0. OUTPUT PATH
********************************************************************************

global output_dir ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

capture mkdir "$output_dir"


********************************************************************************
* 1. SURVEY MANIFEST
*
* Same source paths used in the multicountry PP-underweight work.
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
* 2. HELPER: LOCATE IR FILE
********************************************************************************

capture program drop locate_ir
program define locate_ir, rclass
    syntax, Source(string)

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
* 3. RESULTS POSTFILE
********************************************************************************

tempfile results
tempname outpost

postfile `outpost' ///
    str14 survey_id ///
    str30 country ///
    int survey_year ///
    long n_preg_eligible ///
    long n_nonpreg_eligible ///
    long n_preg_complete_bmi ///
    long n_nonpreg_complete_bmi ///
    long n_preg_supported ///
    long n_preg_dropped ///
    double pct_preg_dropped ///
    double male_anthropometry_available ///
    long n_preg_women_living_with_husband ///
    double n_husbands_matched ///
    double pct_preg_matched_husband ///
    double n_matched_husbands_valid_bmi ///
    double pct_matched_husbands_valid_bmi ///
    str120 women_status ///
    using `results', replace


********************************************************************************
* 4. LOOP THROUGH SURVEYS
********************************************************************************

forvalues s=1/`nsurveys' {

    use `manifest', clear

    local survey_id   = survey_id[`s']
    local country     = country[`s']
    local survey_year = survey_year[`s']
    local source_path = source_path[`s']

    display _newline(2)
    display as result "============================================================"
    display as result "`survey_id': `country' (`survey_year')"
    display as result "============================================================"

    quietly locate_ir, source(`"`source_path'"')
    local found = r(found)
    local filepath `"`r(filepath)'"'

    if !`found' {
        display as error "Could not resolve exactly one IR file."

        post `outpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) (.) ///
            (.) (.) (.) (.) (.) (.) ///
            ("IR file not found or ambiguous")
        continue
    }

    display as text `"Using: `filepath'"'

    ***************************************************************************
    * 4A. LOAD ONLY VARIABLES THAT ACTUALLY EXIST
    ***************************************************************************

    local candidate_vars ///
        "v005 v008 v012 v025 v106 v201 v213 v214 v215 v445 v501 b3_01 v034 v135"

    local essential ///
        "v005 v008 v012 v025 v106 v201 v213 v445 v501"

    local loadvars ""
    local missing_essential ""

    foreach v of local candidate_vars {

        capture quietly describe `v' using `"`filepath'"'

        if !_rc {
            local loadvars "`loadvars' `v'"
        }
        else {
            local req : list v in essential
            if `req' local missing_essential "`missing_essential' `v'"
        }
    }

    if trim("`missing_essential'")!="" {

        display as error ///
            "Missing essential women's variable(s): `missing_essential'"

        post `outpost' ///
            ("`survey_id'") ("`country'") (`survey_year') ///
            (.) (.) (.) (.) (.) (.) (.) ///
            (.) (.) (.) (.) (.) (.) ///
            ("Missing essential:`missing_essential'")
        continue
    }

    quietly use `loadvars' using `"`filepath'"', clear

    keep if inrange(v012,15,49)

    ***************************************************************************
    * 4B. PREGNANCY / GESTATIONAL DURATION
    *
    * Same construction used in the multicountry PP-underweight analysis.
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
        replace gestdur = v214 ///
            if v213==1 & missing(gestdur) & inrange(v214,1,11)
    }

    gen byte preg = .
    replace preg = 0 if v213==0
    replace preg = 1 if v213==1 & gestdur>=3 & !missing(gestdur)

    quietly count if preg==1
    local n_preg = r(N)

    quietly count if preg==0
    local n_nonpreg = r(N)

    ***************************************************************************
    * 4C. BMI
    ***************************************************************************

    gen double bmi = v445/100 ///
        if !missing(v445) & !inlist(v445,9998,9999)

    replace bmi = . if bmi<10 | bmi>70

    ***************************************************************************
    * 4D. FINAL MATCHING VARIABLES
    *
    * Final multicountry specification:
    *   agebin2 + parity_bs + rural + less_edu + inunion
    ***************************************************************************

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

    capture confirm variable b3_01
    if !_rc {
        replace birth_space = (v008-b3_01)+9 ///
            if preg==0 & !missing(v008,b3_01)

        replace birth_space = (v008-b3_01)+(9-gestdur) ///
            if preg==1 & !missing(v008,b3_01,gestdur)
    }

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

    local binvars "agebin2 parity_bs rural less_edu inunion"
    local k : word count `binvars'

    egen byte complete_spec = rownonmiss(`binvars')
    replace complete_spec = (complete_spec==`k')

    egen long matchcell = group(`binvars') if complete_spec

    bysort matchcell: egen long n_nonpreg_cell = ///
        total(preg==0) if complete_spec

    ***************************************************************************
    * 4E. APPENDIX COUNTS
    ***************************************************************************

    * (a) Complete matching variables AND valid BMI.
    quietly count if preg==1 & complete_spec==1 & !missing(bmi)
    local n_preg_complete_bmi = r(N)

    quietly count if preg==0 & complete_spec==1 & !missing(bmi)
    local n_nonpreg_complete_bmi = r(N)

    * Pregnant women whose matching cells actually have a donor.
    quietly count if preg==1 ///
        & complete_spec==1 ///
        & n_nonpreg_cell>0
    local n_preg_supported = r(N)

    * (b) Dropped from PP reweighting:
    *     missing match vars OR complete cell with no nonpregnant donor.
    quietly count if preg==1 & complete_spec==0
    local n_missing_match = r(N)

    quietly count if preg==1 ///
        & complete_spec==1 ///
        & n_nonpreg_cell==0
    local n_unsupported = r(N)

    local n_dropped = `n_missing_match' + `n_unsupported'

    local pct_dropped = .
    if `n_preg'>0 {
        local pct_dropped = 100*`n_dropped'/`n_preg'
    }

    ***************************************************************************
    * 4F. IR-SIDE HUSBAND-LINKAGE DENOMINATOR
    *
    * This uses ALL currently pregnant women, matching the husband analysis,
    * not only women >=3 months pregnant.
    ***************************************************************************

    local n_live_husband = .

    capture confirm variable v034
    local has_v034 = !_rc

    capture confirm variable v135
    local has_v135 = !_rc

    if `has_v034' & `has_v135' {

        quietly count if ///
            v213==1 ///
            & inlist(v501,1,2) ///
            & v135==1 ///
            & v034>0 & v034<.

        local n_live_husband = r(N)
    }

    ***************************************************************************
    * 4G. MALE COLUMNS -- PLACEHOLDERS
    ***************************************************************************

    local male_available = .
    local n_husbands_matched = .
    local pct_husbands_matched = .
    local n_husbands_bmi = .
    local pct_husbands_bmi = .

    local status "OK"

    if `n_preg'==0 {
        local status "No eligible >=3-month pregnant women"
    }
    else if `n_nonpreg_complete_bmi'==0 {
        local status "No usable nonpregnant complete-case BMI donors"
    }
    else if "`survey_id'"=="ZA2016" {
        local status "Provisional: South Africa Adult Health weighting"
    }

    display as result ///
        "Preg complete+BMI: " `n_preg_complete_bmi' ///
        " | Nonpreg complete+BMI: " `n_nonpreg_complete_bmi'

    display as result ///
        "Preg dropped: " `n_dropped' ///
        " (" %6.2f `pct_dropped' "%)"

    display as result ///
        "Pregnant women living with husband/partner (IR): " ///
        `n_live_husband'

    post `outpost' ///
        ("`survey_id'") ///
        ("`country'") ///
        (`survey_year') ///
        (`n_preg') ///
        (`n_nonpreg') ///
        (`n_preg_complete_bmi') ///
        (`n_nonpreg_complete_bmi') ///
        (`n_preg_supported') ///
        (`n_dropped') ///
        (`pct_dropped') ///
        (`male_available') ///
        (`n_live_husband') ///
        (`n_husbands_matched') ///
        (`pct_husbands_matched') ///
        (`n_husbands_bmi') ///
        (`pct_husbands_bmi') ///
        ("`status'")
}

postclose `outpost'


********************************************************************************
* 5. SAVE ALL SURVEY ROUNDS
********************************************************************************

use `results', clear

format pct_preg_dropped %6.2f
format pct_preg_matched_husband %6.2f
format pct_matched_husbands_valid_bmi %6.2f

sort country survey_year

save ///
"$output_dir/appendix_sample_linkage_diagnostics_all_surveys.dta", ///
replace

export delimited using ///
"$output_dir/appendix_sample_linkage_diagnostics_all_surveys.csv", ///
replace


********************************************************************************
* 6. KEEP MOST RECENT USABLE PP SURVEY PER COUNTRY
*
* This mirrors the main cross-country table: retain the most recent survey
* with a usable women's PP-underweight sample.
********************************************************************************

preserve

    keep if inlist(women_status, ///
        "OK", ///
        "Provisional: South Africa Adult Health weighting")

    sort country survey_year
    by country: keep if _n==_N

    gen str12 survey_label = string(survey_year)

    replace survey_label = "2023-24" if country=="Angola"
    replace survey_label = "2017-18" if country=="Benin"
    replace survey_label = "2016-17" if country=="Burundi"
    replace survey_label = "2023-24" if country=="DR Congo"
    replace survey_label = "2024-25" if country=="Ethiopia"
    replace survey_label = "2019-21" if country=="Gabon"
    replace survey_label = "2019-20" if country=="Gambia"
    replace survey_label = "2019-21" if country=="India"
    replace survey_label = "2023-24" if country=="Lesotho"
    replace survey_label = "2019-20" if country=="Liberia"
    replace survey_label = "2023-24" if country=="Mali"
    replace survey_label = "2019-21" if country=="Mauritania"
    replace survey_label = "2022-23" if country=="Mozambique"
    replace survey_label = "2019-20" if country=="Rwanda"

    order ///
        country ///
        survey_label ///
        n_preg_complete_bmi ///
        n_nonpreg_complete_bmi ///
        n_preg_dropped ///
        pct_preg_dropped ///
        male_anthropometry_available ///
        n_preg_women_living_with_husband ///
        n_husbands_matched ///
        pct_preg_matched_husband ///
        n_matched_husbands_valid_bmi ///
        pct_matched_husbands_valid_bmi ///
        n_preg_eligible ///
        n_nonpreg_eligible ///
        n_preg_supported ///
        women_status

    save ///
    "$output_dir/appendix_sample_linkage_diagnostics_latest.dta", ///
    replace

    export delimited using ///
    "$output_dir/appendix_sample_linkage_diagnostics_latest.csv", ///
    replace

    ***************************************************************************
    * Excel export
    ***************************************************************************

    putexcel set ///
        "$output_dir/appendix_sample_linkage_diagnostics_latest.xlsx", ///
        replace sheet("Appendix")

    putexcel A1 = ///
        ("Appendix Table. Sample construction and husband-linkage diagnostics"), ///
        bold

    putexcel A3 = ("Country") ///
             B3 = ("Survey year") ///
             C3 = ("Pregnant women: complete reweighting vars + BMI") ///
             D3 = ("Nonpregnant women: complete reweighting vars + BMI") ///
             E3 = ("Pregnant women dropped") ///
             F3 = ("Pregnant women dropped (%)") ///
             G3 = ("Men's anthropometry available") ///
             H3 = ("Pregnant women living with husband") ///
             I3 = ("Husbands matched") ///
             J3 = ("Pregnant women matched to husband (%)") ///
             K3 = ("Matched husbands with BMI") ///
             L3 = ("Matched husbands with BMI (%)")

    putexcel A3:L3, bold border(bottom)

    quietly count
    local N = r(N)

    forvalues i=1/`N' {

        local row = `i'+3

        putexcel A`row' = (country[`i']) ///
                 B`row' = (survey_label[`i']) ///
                 C`row' = (n_preg_complete_bmi[`i']) ///
                 D`row' = (n_nonpreg_complete_bmi[`i']) ///
                 E`row' = (n_preg_dropped[`i']) ///
                 F`row' = (pct_preg_dropped[`i']) ///
                 G`row' = (male_anthropometry_available[`i']) ///
                 H`row' = (n_preg_women_living_with_husband[`i']) ///
                 I`row' = (n_husbands_matched[`i']) ///
                 J`row' = (pct_preg_matched_husband[`i']) ///
                 K`row' = (n_matched_husbands_valid_bmi[`i']) ///
                 L`row' = (pct_matched_husbands_valid_bmi[`i'])
    }

    local lastrow = `N'+3

    putexcel F4:F`lastrow', nformat("0.00")
    putexcel J4:J`lastrow', nformat("0.00")
    putexcel L4:L`lastrow', nformat("0.00")

    local noterow = `lastrow'+2

    putexcel A`noterow' = ///
        ("Notes: Pregnant target women are currently pregnant women at least three months into pregnancy; nonpregnant women have v213=0. Complete reweighting variables are age group, parity/birth-spacing category, rural residence, education, and union status. Pregnant women are dropped if a matching variable is missing or their cell contains no nonpregnant donor. Husband-linkage denominator uses all currently pregnant women, without the three-month restriction, who are in union, are usual household residents, and have a husband/partner line number in the household. Male-data columns are placeholders pending survey-specific MR/HMR linkage."), ///
        italic

    display _newline
    display as result "LATEST SURVEY APPENDIX TABLE"
    list ///
        country survey_label ///
        n_preg_complete_bmi n_nonpreg_complete_bmi ///
        n_preg_dropped pct_preg_dropped ///
        n_preg_women_living_with_husband ///
        women_status, ///
        noobs abbreviate(28)

restore


********************************************************************************
* 7. DONE
********************************************************************************

display _newline
display as result "Created:"
display as result ///
"$output_dir/appendix_sample_linkage_diagnostics_all_surveys.csv"
display as result ///
"$output_dir/appendix_sample_linkage_diagnostics_latest.csv"
display as result ///
"$output_dir/appendix_sample_linkage_diagnostics_latest.xlsx"

********************************************************************************
* END
********************************************************************************
