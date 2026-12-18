do "$paths"
set more off

use "$dataset", clear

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
MEAN HOUSEHOLD WEALTH ACROSS LOCAL CASTE RANK CUTOFFS
********************************************************************/

cap mkdir "data/results"

tempname cutofflevel

postfile `cutofflevel' double cutoff int group double wealth ///
    using "data/results/wealth_cutoff_estimates.dta", replace

foreach cutoff of numlist 0(0.02)1 {

    preserve

    keep if pct_psu_higher <= `cutoff' | group==4

    foreach group of numlist 1/4 {

        local wealth = .

        qui sum wealth_pca [aw=v005] ///
            if preg==1 & group==`group'

        if r(N)>0 {
            local wealth = r(mean)
        }

        post `cutofflevel' (`cutoff') (`group') (`wealth')
    }

    restore
}

postclose `cutofflevel'


/********************************************************************
FIGURE
********************************************************************/

use "data/results/wealth_cutoff_estimates.dta", clear

#delimit ;

twoway
    (line wealth cutoff if group==1,
        sort lcolor(navy) lwidth(medthick))
    (line wealth cutoff if group==2,
        sort lcolor(maroon) lwidth(medthick))
    (line wealth cutoff if group==3,
        sort lcolor(forest_green) lwidth(medthick))
    (line wealth cutoff if group==4,
        sort lcolor(black) lpattern(dash)),

    xscale(reverse)
    xlabel(0(0.2)1)
    ylabel(, angle(horizontal))
    yline(0, lcolor(gs12) lpattern(shortdash))
    xtitle("Fraction of nearby households ranked higher in caste")
    ytitle("Mean household wealth (z-score)")
    legend(order(1 "Adivasi" 2 "Dalit" 3 "OBC" 4 "Forward")
        rows(1) position(6))
    graphregion(color(white))
    name(wealth_cutoffs, replace)
;

#delimit cr

graph export "figures/wealth_cutoffs.pdf", replace
