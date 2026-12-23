do "$paths"
set more off

use "$dataset", clear

cap mkdir "data/results"
cap mkdir "figures"


svyset psu [pweight=v005], ///
    strata(strata) singleunit(centered)


/********************************************************************
MEAN HOUSEHOLD WEALTH ACROSS LOCAL CASTE RANK CUTOFFS

Direct survey-weighted estimates among pregnant women.

95% confidence intervals calculated using Taylor linearization,
accounting for clustering and stratification.

PCA loadings and standardization are treated as fixed.
********************************************************************/

tempname cutofflevel results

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

svy, subpop(subpop_wealth): mean wealth_pca, level(95)

matrix `results' = r(table)

local forward_wealth = `results'[1,1]
local forward_se     = `results'[2,1]
local forward_ll     = `results'[5,1]
local forward_ul     = `results'[6,1]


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

        quietly svy, subpop(subpop_wealth): ///
            mean wealth_pca, level(95)

        matrix `results' = r(table)

        local wealth    = `results'[1,1]
        local wealth_se = `results'[2,1]
        local wealth_ll = `results'[5,1]
        local wealth_ul = `results'[6,1]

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
