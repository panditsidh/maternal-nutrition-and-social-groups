do "$paths"
set more off

use "$dataset", clear

cap mkdir "data/results"
cap mkdir "figures"


/********************************************************************
WEALTH PCA

Estimated using one observation per household in the full dataset.
Standardized using the household-level distribution.
Higher wealth_pca = richer.
********************************************************************/

capture drop wealth_pca wealth_tmp hh_tag_wealth
capture drop floor_finished wall_finished roof_finished

*------------------------------------------------------------*
* 1. Clean durable assets
*------------------------------------------------------------*

foreach v in v119 v120 v121 v122 v123 v124 v125 {
    replace `v' = . if !inlist(`v',0,1)
}

*------------------------------------------------------------*
* 2. Housing materials
*------------------------------------------------------------*

gen byte floor_finished = ///
    inrange(v127,30,39) if v127<96

gen byte wall_finished = ///
    inrange(v128,30,39) if v128<96

gen byte roof_finished = ///
    inrange(v129,30,39) if v129<96

*------------------------------------------------------------*
* 3. Variables used in PCA
*------------------------------------------------------------*

local wealthvars ///
    v119 ///
    v120 ///
    v121 ///
    v122 ///
    v123 ///
    v124 ///
    v125 ///
    floor_finished ///
    wall_finished ///
    roof_finished

*------------------------------------------------------------*
* 4. One observation per household
*------------------------------------------------------------*

bysort v001 v002: gen byte hh_tag_wealth = (_n==1)

*------------------------------------------------------------*
* 5. Estimate PCA
*------------------------------------------------------------*

pca `wealthvars' if hh_tag_wealth==1, components(1)

predict double wealth_tmp, score

* Orient score so higher = richer

qui correlate wealth_tmp v122 if hh_tag_wealth==1

matrix C = r(C)

if C[1,2]<0 {
    replace wealth_tmp = -wealth_tmp
}

* Standardize using household-level distribution

qui sum wealth_tmp if hh_tag_wealth==1

gen double wealth_pca = ///
    (wealth_tmp-r(mean))/r(sd)

label variable wealth_pca ///
    "Standardized household asset wealth PCA score"

*------------------------------------------------------------*
* 6. Checks
*------------------------------------------------------------*

tabstat wealth_pca if hh_tag_wealth==1, ///
    stat(n mean sd p10 p25 p50 p75 p90)

corr wealth_pca v190 if hh_tag_wealth==1

tabstat wealth_pca if preg==1 [aw=v005], ///
    by(group) stat(n mean sd)


/********************************************************************
SURVEY DESIGN
********************************************************************/

svyset psu [pweight=v005], ///
    strata(strata) singleunit(centered)


/********************************************************************
MEAN HOUSEHOLD WEALTH ACROSS LOCAL CASTE RANK CUTOFFS

Direct survey-weighted estimates among pregnant women.

95% confidence intervals calculated using Taylor linearization,
accounting for clustering and stratification.

PCA loadings and standardization are treated as fixed.
********************************************************************/

tempname cutofflevel

postfile `cutofflevel' ///
    double cutoff ///
    int group ///
    double wealth wealth_se wealth_ll wealth_ul ///
    using "data/results/wealth_cutoff_estimates.dta", replace


capture drop subpop_wealth

gen byte subpop_wealth = 0


*------------------------------------------------------------*
* Forward caste reference estimate
* Calculated once because it does not vary across cutoffs
*------------------------------------------------------------*

replace subpop_wealth = ///
    (preg==1 & group==4 & !missing(wealth_pca))

quietly svy, subpop(subpop_wealth): mean wealth_pca

local forward_wealth = _b[wealth_pca]
local forward_se = _se[wealth_pca]

local critical = invttail(e(df_r),0.025)

local forward_ll = ///
    `forward_wealth' - `critical'*`forward_se'

local forward_ul = ///
    `forward_wealth' + `critical'*`forward_se'


*------------------------------------------------------------*
* Adivasi, Dalit, and OBC estimates at each cutoff
*------------------------------------------------------------*

forvalues c = 0(2)100 {

    local cutoff = `c'/100

    di as text "Cutoff: `cutoff'"

    foreach g of numlist 1/3 {

        quietly replace subpop_wealth = ///
            (preg==1 & group==`g' ///
            & pct_psu_higher<=`cutoff' ///
            & !missing(wealth_pca))

        quietly svy, subpop(subpop_wealth): mean wealth_pca

        local wealth = _b[wealth_pca]
        local wealth_se = _se[wealth_pca]

        local critical = invttail(e(df_r),0.025)

        local wealth_ll = ///
            `wealth' - `critical'*`wealth_se'

        local wealth_ul = ///
            `wealth' + `critical'*`wealth_se'

        post `cutofflevel' ///
            (`cutoff') ///
            (`g') ///
            (`wealth') ///
            (`wealth_se') ///
            (`wealth_ll') ///
            (`wealth_ul')

    }

    * Forward caste reference

    post `cutofflevel' ///
        (`cutoff') ///
        (4) ///
        (`forward_wealth') ///
        (`forward_se') ///
        (`forward_ll') ///
        (`forward_ul')

}

postclose `cutofflevel'


/********************************************************************
CHECK RESULTS
********************************************************************/

use "data/results/wealth_cutoff_estimates.dta", clear

isid cutoff group

assert _N==51*4

assert !missing(wealth, wealth_se, wealth_ll, wealth_ul)

assert wealth_ll<=wealth
assert wealth_ul>=wealth

sort cutoff group

list cutoff group wealth wealth_se wealth_ll wealth_ul ///
    if inlist(round(cutoff*100),0,10,20,50,100), ///
    sepby(cutoff) noobs


/********************************************************************
FIGURE
********************************************************************/

#delimit ;

twoway

    /* Confidence bands */

    (rarea wealth_ul wealth_ll cutoff if group==1,
        sort color(gs14))

    (rarea wealth_ul wealth_ll cutoff if group==2,
        sort color(gs14))

    (rarea wealth_ul wealth_ll cutoff if group==3,
        sort color(gs14))

    (rarea wealth_ul wealth_ll cutoff if group==4,
        sort color(gs14))


    /* Point estimates */

    (line wealth cutoff if group==1,
        sort lcolor(navy) lwidth(medthick))

    (line wealth cutoff if group==2,
        sort lcolor(maroon) lwidth(medthick))

    (line wealth cutoff if group==3,
        sort lcolor(green) lwidth(medthick))

    (line wealth cutoff if group==4,
        sort lcolor(gs8) lpattern(dash) lwidth(thin)),

    xscale(reverse range(0 1))

    xtick(0(0.02)1, tlength(tiny))

    xlabel(0(0.1)1,
        angle(0) labsize(vsmall) tlength(vsmall))

    ylabel(, angle(horizontal) labsize(vsmall))

    yline(0, lcolor(gs12) lpattern(shortdash))

    xtitle("Maximum fraction of nearby households"
           "ranked higher in caste than the woman")

    ytitle("Mean household wealth (z-score)")

    legend(order(5 "Adivasi"
                 6 "Dalit"
                 7 "OBC"
                 8 "Forward caste")
        rows(1) position(6) size(small))

    graphregion(color(white))

    note("Shaded areas indicate pointwise 95% confidence intervals"
         "accounting for survey clustering and stratification.",
         size(vsmall))

    name(wealth_cutoffs, replace)

;

#delimit cr


/********************************************************************
SAVE AND EXPORT
********************************************************************/

graph save wealth_cutoffs ///
    "figures/wealth_cutoffs.gph", replace

graph export "figures/wealth_cutoffs.pdf", ///
    name(wealth_cutoffs) replace
