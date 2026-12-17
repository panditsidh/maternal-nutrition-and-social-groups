********************************************************************************
* 065_plot_men_women_underweight_country_ci.do
*
* PURPOSE
*   For the 9 countries with adequate husband samples, plot:
*
*       - estimated prepregnancy underweight among women
*       - observed underweight among pregnant women's husbands
*
*   Each country has one central x-axis tick. Women's and men's estimates are
*   staggered slightly to the left/right of that tick so the two estimates are
*   close together, while adjacent countries remain clearly separated.
*
*   Both estimates are shown with 95% confidence intervals and rounded percent
*   labels beside the point estimates.
*
* COUNTRY ORDER
*   Angola, DR Congo, India, Uganda, Kenya, Tanzania,
*   Sierra Leone, Gabon, Ghana
*
* INPUTS
*   Women's prepregnancy results:
*     /Users/sidhpandit/Desktop/data/clean underweight outputs/
*       prepregnancy_underweight_all_countries_bootstrap_ci.csv
*
*   Husband results:
*     /Users/sidhpandit/Desktop/data/ssa husband underweight results/
*       ssa_direct_husband_underweight_svy.csv
*
*     /Users/sidhpandit/Desktop/data/ssa husband underweight results/
*       india_nfhs5_pregnant_husbands_underweight.csv
*
* IMPORTANT
*   The women's India row must already have a valid bootstrap CI. If India's
*   CI is still missing, run the India-only bootstrap/update do-file first.
********************************************************************************

clear all
set more off
version 17

********************************************************************************
* 0. PATHS
********************************************************************************

global women_dir ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

global husband_dir ///
"/Users/sidhpandit/Desktop/data/ssa husband underweight results"

local women_file ///
"$women_dir/prepregnancy_underweight_all_countries_bootstrap_ci.csv"

local ssa_husband_file ///
"$husband_dir/ssa_direct_husband_underweight_svy.csv"

local india_husband_file ///
"$husband_dir/india_nfhs5_pregnant_husbands_underweight.csv"

local graph_png ///
"$women_dir/men_women_underweight_selected_countries.png"

local graph_pdf ///
"$women_dir/men_women_underweight_selected_countries.pdf"

local graph_gph ///
"$women_dir/men_women_underweight_selected_countries.gph"

********************************************************************************
* 1. BUILD WOMEN'S DATASET
********************************************************************************

import delimited using "`women_file'", clear varnames(1)

foreach v in country survey_year ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high {

    capture confirm variable `v'
    if _rc {
        display as error "Required women's variable `v' not found."
        exit 111
    }
}

* Keep exactly the survey/country combinations represented in the husband table.
gen byte keep_country = 0

replace keep_country = 1 if country=="Angola"        & survey_year==2023
replace keep_country = 1 if country=="DR Congo"      & survey_year==2023
replace keep_country = 1 if country=="India"         & survey_year==2021
replace keep_country = 1 if country=="Uganda"        & survey_year==2016
replace keep_country = 1 if country=="Kenya"         & survey_year==2022
replace keep_country = 1 if country=="Tanzania"      & survey_year==2022
replace keep_country = 1 if country=="Sierra Leone"  & survey_year==2019
replace keep_country = 1 if country=="Gabon"         & survey_year==2019
replace keep_country = 1 if country=="Ghana"         & survey_year==2022

keep if keep_country==1
drop keep_country

* Verify one row per selected country.
isid country

* Rename women's variables into common plotting names.
rename prepregnancy_underweight_percent women_est
rename prepregnancy_underweight_ci_low  women_ll
rename prepregnancy_underweight_ci_high women_ul

keep country survey_year women_est women_ll women_ul

* Explicitly stop if any selected women's CI is missing.
count if missing(women_est,women_ll,women_ul)
if r(N)>0 {
    display as error ///
        "At least one selected country is missing a women's point estimate or CI."
    list country survey_year women_est women_ll women_ul ///
        if missing(women_est,women_ll,women_ul), noobs
    display as error ///
        "If India is listed, run the India-only bootstrap/update do-file first."
    exit 459
}

tempfile women
save `women', replace

********************************************************************************
* 2. BUILD SSA HUSBAND DATASET
********************************************************************************

import delimited using "`ssa_husband_file'", clear varnames(1)

foreach v in country survey_year ///
    husb_uw_percent husb_uw_ci_low husb_uw_ci_high {

    capture confirm variable `v'
    if _rc {
        display as error "Required SSA husband variable `v' not found."
        exit 111
    }
}

gen byte keep_country = ///
    inlist(country, ///
        "Angola", ///
        "DR Congo", ///
        "Uganda", ///
        "Kenya", ///
        "Tanzania", ///
        "Sierra Leone", ///
        "Gabon", ///
        "Ghana")

keep if keep_country==1
drop keep_country

rename husb_uw_percent men_est
rename husb_uw_ci_low  men_ll
rename husb_uw_ci_high men_ul

keep country survey_year men_est men_ll men_ul

tempfile ssa_men
save `ssa_men', replace

********************************************************************************
* 3. ADD INDIA HUSBAND DATA
********************************************************************************

import delimited using "`india_husband_file'", clear varnames(1)

foreach v in country ///
    husband_underweight_percent ///
    husband_underweight_ci_low ///
    husband_underweight_ci_high {

    capture confirm variable `v'
    if _rc {
        display as error "Required India husband variable `v' not found."
        exit 111
    }
}

keep if country=="India"

gen survey_year = 2021

rename husband_underweight_percent men_est
rename husband_underweight_ci_low  men_ll
rename husband_underweight_ci_high men_ul

keep country survey_year men_est men_ll men_ul

append using `ssa_men'

* Exact one row per husband country.
isid country

tempfile men
save `men', replace

********************************************************************************
* 4. MERGE WOMEN AND MEN
********************************************************************************

use `women', clear

merge 1:1 country using `men'

tab _merge

if _N!=9 {
    display as error ///
        "Expected exactly 9 selected countries after merge; found " _N "."
    list country survey_year _merge, noobs
    exit 459
}

count if _merge!=3
if r(N)>0 {
    display as error ///
        "Some selected countries do not have both women's and men's estimates."
    list country survey_year _merge, noobs
    exit 459
}

drop _merge

count if missing(men_est,men_ll,men_ul)
if r(N)>0 {
    display as error "Some husband estimates or confidence intervals are missing."
    list country men_est men_ll men_ul ///
        if missing(men_est,men_ll,men_ul), noobs
    exit 459
}

********************************************************************************
* 5. FIX COUNTRY ORDER
*
* Preserve the substantive order used in the husband table supplied by the
* user rather than sorting alphabetically.
********************************************************************************

gen byte country_order = .

replace country_order = 1 if country=="Angola"
replace country_order = 2 if country=="DR Congo"
replace country_order = 3 if country=="India"
replace country_order = 4 if country=="Uganda"
replace country_order = 5 if country=="Kenya"
replace country_order = 6 if country=="Tanzania"
replace country_order = 7 if country=="Sierra Leone"
replace country_order = 8 if country=="Gabon"
replace country_order = 9 if country=="Ghana"

sort country_order

capture label drop country_axis
label define country_axis ///
    1 "Angola" ///
    2 "DR Congo" ///
    3 "India" ///
    4 "Uganda" ///
    5 "Kenya" ///
    6 "Tanzania" ///
    7 "Sierra Leone" ///
    8 "Gabon" ///
    9 "Ghana"

label values country_order country_axis

********************************************************************************
* 6. STAGGER MEN AND WOMEN AROUND EACH COUNTRY TICK
*
* Country ticks are 1 unit apart.
*
* Women: country tick - 0.07
* Men:   country tick + 0.07
*
* Therefore:
*   within-country distance = 0.14
*   nearest between-country distance = 0.86
*
* So men/women within a country are visibly grouped much more closely than
* observations from neighboring countries.
********************************************************************************

gen double x_women = country_order - 0.07
gen double x_men   = country_order + 0.07

********************************************************************************
* 7. ROUNDED POINT LABELS
********************************************************************************

gen str8 women_label = ///
    trim(string(round(women_est,1), "%9.0f")) + "%"

gen str8 men_label = ///
    trim(string(round(men_est,1), "%9.0f")) + "%"

********************************************************************************
* 8. GRAPH
********************************************************************************

twoway ///
    /* Women's bootstrap CI */ ///
    (rcap women_ul women_ll x_women, ///
        lcolor(maroon) ///
        lwidth(medthin)) ///
    /* Women's point estimate */ ///
    (scatter women_est x_women, ///
        mcolor(maroon) ///
        msymbol(O) ///
        msize(medium) ///
        mlabel(women_label) ///
        mlabcolor(maroon) ///
        mlabposition(11) ///
        mlabsize(vsmall)) ///
    /* Men's survey-design CI */ ///
    (rcap men_ul men_ll x_men, ///
        lcolor(navy) ///
        lwidth(medthin)) ///
    /* Men's point estimate */ ///
    (scatter men_est x_men, ///
        mcolor(navy) ///
        msymbol(D) ///
        msize(medium) ///
        mlabel(men_label) ///
        mlabcolor(navy) ///
        mlabposition(1) ///
        mlabsize(vsmall)), ///
    xlabel( ///
        1 "Angola" ///
        2 "DR Congo" ///
        3 "India" ///
        4 "Uganda" ///
        5 "Kenya" ///
        6 "Tanzania" ///
        7 "Sierra Leone" ///
        8 "Gabon" ///
        9 "Ghana", ///
        angle(45) ///
        labsize(small) ///
        noticks) ///
    xscale(range(0.55 9.45)) ///
    ylabel(0(5)30, ///
        angle(horizontal) ///
        format(%3.0f) ///
        labsize(small) ///
        nogrid) ///
    yscale(range(0 30)) ///
    xtitle("") ///
    ytitle("Underweight (%)") ///
    subtitle("Underweight among prepregnant women and husbands of pregnant women") ///
    legend( ///
        order(2 "Prepregnant women" 4 "Husbands of pregnant women") ///
        rows(1) ///
        position(6)) ///
    graphregion(margin(l+2 r+3 b+3)) ///
    plotregion(margin(t+2)) ///
    name(men_women_underweight_ci, replace)

********************************************************************************
* 9. EXPORT
********************************************************************************

graph save "`graph_gph'", replace

graph export "`graph_png'", ///
    width(3200) replace

graph export "`graph_pdf'", replace

display _newline
display as result "============================================================"
display as result "MEN/WOMEN UNDERWEIGHT GRAPH CREATED"
display as result "============================================================"
display as text "`graph_png'"
display as text "`graph_pdf'"
display as text "`graph_gph'"
********************************************************************************
