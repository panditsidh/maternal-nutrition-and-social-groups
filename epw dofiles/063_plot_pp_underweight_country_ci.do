********************************************************************************
* 063_plot_pp_underweight_country_ci.do
*
* PURPOSE
*   Plot prepregnancy underweight point estimates and bootstrap 95% confidence
*   intervals for every country in:
*
*     prepregnancy_underweight_all_countries_bootstrap_ci.csv
*
* GRAPH
*   x-axis: country
*   y-axis: prepregnancy underweight (%)
*   point:  original-sample prepregnancy-underweight estimate
*   whisker: bootstrap percentile 95% CI
*   label:  point estimate rounded to nearest whole percent
*
* Countries with missing point estimates or missing CI bounds are excluded.
********************************************************************************

clear all
set more off
version 17

********************************************************************************
* 0. PATHS
********************************************************************************

global output_dir "/Users/sidhpandit/Desktop/data/clean underweight outputs"

local input ///
    "$output_dir/prepregnancy_underweight_all_countries_bootstrap_ci.csv"

local graph_png ///
    "$output_dir/prepregnancy_underweight_by_country_bootstrap_ci.png"

local graph_pdf ///
    "$output_dir/prepregnancy_underweight_by_country_bootstrap_ci.pdf"

local graph_gph ///
    "$output_dir/prepregnancy_underweight_by_country_bootstrap_ci.gph"

********************************************************************************
* 1. LOAD FINAL COUNTRY RESULTS
********************************************************************************

import delimited using "`input'", clear varnames(1)

foreach v in ///
    country ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high {

    capture confirm variable `v'
    if _rc {
        display as error "Required variable `v' not found in `input'."
        exit 111
    }
}

********************************************************************************
* 2. KEEP PLOTTABLE COUNTRY ESTIMATES
********************************************************************************

keep if ///
    !missing(prepregnancy_underweight_percent) ///
    & !missing(prepregnancy_underweight_ci_low) ///
    & !missing(prepregnancy_underweight_ci_high)

quietly count
if r(N)==0 {
    display as error "No countries have a complete point estimate and 95% CI."
    exit 2000
}

********************************************************************************
* 3. ORDER COUNTRIES
*
* Default: highest prepregnancy-underweight estimate to lowest.
* This makes a many-country graph easier to read.
*
* If you instead want alphabetical order, replace the next two lines with:
*
*     sort country
*     gen country_order = _n
********************************************************************************

gsort -prepregnancy_underweight_percent country
gen country_order = _n

********************************************************************************
* 4. LABEL POINT ESTIMATES
********************************************************************************

* Rounded whole-percent label, e.g. 18%
gen str8 point_label = ///
    string(round(prepregnancy_underweight_percent,1), "%9.0f") + "%"

replace point_label = trim(point_label)

********************************************************************************
* 5. BUILD COUNTRY VALUE LABELS FOR X AXIS
********************************************************************************

capture label drop country_axis

quietly count
local N = r(N)

forvalues i=1/`N' {
    local cname = country[`i']
    label define country_axis `i' `"`cname'"', add
}

label values country_order country_axis

********************************************************************************
* 6. PLOT
********************************************************************************

twoway ///
    (rcap ///
        prepregnancy_underweight_ci_high ///
        prepregnancy_underweight_ci_low ///
        country_order, ///
        lwidth(medthin)) ///
    (scatter ///
        prepregnancy_underweight_percent ///
        country_order, ///
        msymbol(O) ///
        msize(medsmall) ///
        mlabel(point_label) ///
        mlabposition(6) ///
        mlabsize(tiny)), ///
    xlabel(1(1)`N', ///
        valuelabel ///
        angle(60) ///
        labsize(vsmall) ///
        noticks) ///
    ylabel(, ///
        angle(horizontal) ///
        format(%4.0f) ///
        labsize(small)) ///
    xtitle("") ///
    ytitle("Prepregnancy underweight (%)") ///
    subtitle("Point estimates with bootstrap 95% confidence intervals") ///
    legend(off) ///
    graphregion(margin(l+2 r+8 b+4)) ///
    plotregion(margin(r+6)) ///
    name(pp_underweight_country_ci, replace)

********************************************************************************
* 7. EXPORT
********************************************************************************

graph save "`graph_gph'", replace

graph export "`graph_png'", ///
    width(3200) replace

graph export "`graph_pdf'", replace

display _newline
display as result "Graph created:"
display as text "`graph_png'"
display as text "`graph_pdf'"
display as text "`graph_gph'"
********************************************************************************
