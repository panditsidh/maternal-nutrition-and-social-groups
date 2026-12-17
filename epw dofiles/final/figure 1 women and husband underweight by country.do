********************************************************************************
* FIGURE 1: PREPREGNANCY UNDERWEIGHT AMONG WOMEN VS HUSBANDS
*
* Countries ordered by DECLINING women's prepregnancy underweight.
*
* X-axis labels show:
*   Country
*   Survey year
********************************************************************************

clear all
set more off
version 17


********************************************************************************
* 0. PATHS
********************************************************************************

global outdir ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

local women_file ///
"$outdir/prepregnancy_underweight_selected12_simple_diagnostics.dta"

local husband_file ///
"$outdir/husband_underweight_figure1_countries.dta"

local graph_png ///
"$outdir/figure1_women_husbands_underweight.png"

local graph_pdf ///
"$outdir/figure1_women_husbands_underweight.pdf"

local graph_gph ///
"$outdir/figure1_women_husbands_underweight.gph"


********************************************************************************
* 1. WOMEN'S PREPREGNANCY UNDERWEIGHT RESULTS
********************************************************************************

use "`women_file'", clear

keep if ///
    inlist(country,"Angola","DR Congo","India","Nepal","Uganda") | ///
    inlist(country,"Kenya","Tanzania","Sierra Leone","Gabon","Ghana")

keep country ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high

rename prepregnancy_underweight_percent women_est
rename prepregnancy_underweight_ci_low  women_ll
rename prepregnancy_underweight_ci_high women_ul

isid country

tempfile women
save `women', replace


********************************************************************************
* 2. HUSBAND UNDERWEIGHT RESULTS
********************************************************************************

use "`husband_file'", clear

keep if ///
    inlist(country,"Angola","DR Congo","India","Nepal","Uganda") | ///
    inlist(country,"Kenya","Tanzania","Sierra Leone","Gabon","Ghana")

keep country ///
    husband_underweight_pct ///
    husband_underweight_ci_low ///
    husband_underweight_ci_high

rename husband_underweight_pct     men_est
rename husband_underweight_ci_low  men_ll
rename husband_underweight_ci_high men_ul

isid country

tempfile men
save `men', replace


********************************************************************************
* 3. MERGE
********************************************************************************

use `women', clear

merge 1:1 country using `men'

keep if _merge == 3
drop _merge

count

if r(N) != 10 {
    display as error ///
        "Expected 10 countries with both women and husband estimates."
    list country women_est men_est, noobs
    exit 459
}


********************************************************************************
* 4. ORDER COUNTRIES BY DECLINING WOMEN'S PP UNDERWEIGHT
********************************************************************************

gsort -women_est country

gen byte country_order = _n

gen double x_women = country_order - 0.07
gen double x_men   = country_order + 0.07


********************************************************************************
* 5. VERIFY COUNTRY ORDER
********************************************************************************

display _newline
display as text "Country order: declining women's PP underweight"

list ///
    country ///
    women_est ///
    men_est ///
    country_order, ///
    noobs separator(0)


********************************************************************************
* 6. TWO-LINE X-AXIS LABELS
*
* Compound quotes allow country and survey year to be displayed
* on separate lines as a single tick label.
********************************************************************************

local xlabels ///
    1 `" "India" "2019-21" "' ///
    2 `" "Nepal" "2022" "' ///
    3 `" "DR Congo" "2023-24" "' ///
    4 `" "Angola" "2023-24" "' ///
    5 `" "Kenya" "2022" "' ///
    6 `" "Tanzania" "2022" "' ///
    7 `" "Uganda" "2016" "' ///
    8 `" "Sierra Leone" "2019" "' ///
    9 `" "Gabon" "2019-21" "' ///
    10 `" "Ghana" "2022" "'


********************************************************************************
* 7. ROUNDED POINT LABELS
********************************************************************************

gen str8 women_label = ///
    trim(string(round(women_est,1), "%9.0f")) + "%"

gen str8 men_label = ///
    trim(string(round(men_est,1), "%9.0f")) + "%"


********************************************************************************
* 8. FIGURE 1
********************************************************************************

twoway ///
    (rcap women_ul women_ll x_women, ///
        lcolor(maroon) ///
        lwidth(medthin)) ///
    (scatter women_est x_women, ///
        mcolor(maroon) ///
        msymbol(O) ///
        msize(medium) ///
        mlabel(women_label) ///
        mlabcolor(maroon) ///
        mlabposition(11) ///
        mlabsize(vsmall)) ///
    (rcap men_ul men_ll x_men, ///
        lcolor(navy) ///
        lwidth(medthin)) ///
    (scatter men_est x_men, ///
        mcolor(navy) ///
        msymbol(D) ///
        msize(medium) ///
        mlabel(men_label) ///
        mlabcolor(navy) ///
        mlabposition(1) ///
        mlabsize(vsmall)), ///
    xlabel(`xlabels', ///
        angle(0) ///
        labsize(vsmall) ///
        noticks) ///
    xscale(range(0.55 10.45)) ///
    ylabel(0(5)30, ///
        angle(horizontal) ///
        format(%3.0f) ///
        labsize(small) ///
        nogrid) ///
    yscale(range(0 30)) ///
    xtitle("") ///
    ytitle("Underweight (%)") ///
    legend( ///
        order(2 "Prepregnant women" ///
              4 "Husbands of pregnant women") ///
        rows(1) ///
        position(6)) ///
    graphregion( ///
        margin(l+2 r+3 b+5)) ///
    plotregion( ///
        margin(t+2)) ///
    name(figure1_underweight, replace)


********************************************************************************
* 9. EXPORT
********************************************************************************

graph save ///
    "`graph_gph'", ///
    replace

graph export ///
    "`graph_png'", ///
    width(3200) replace

graph export ///
    "`graph_pdf'", ///
    replace


********************************************************************************
* 10. DONE
********************************************************************************

display _newline

display as result ///
    "============================================================"

display as result ///
    "FIGURE 1 CREATED"

display as result ///
    "Countries ordered by declining women's PP underweight"

display as result ///
    "Country + survey year shown on two-line x-axis labels"

display as result ///
    "============================================================"

display as text "`graph_png'"
display as text "`graph_pdf'"
display as text "`graph_gph'"


********************************************************************************
* END
********************************************************************************
