*------------------------------------------------------------
* Figure A1: Underweight among nonpregnant women
* by social group and all five groups combined
*------------------------------------------------------------

clear all
set more off

do "$paths"

local outfile "figures/figure nonpregnant underweight figure 1.pdf"

*------------------------------------------------------------
* Load data
*------------------------------------------------------------

use "$dataset", clear

keep if preg == 0
keep if inrange(group, 1, 5)

*------------------------------------------------------------
* Survey design
*------------------------------------------------------------

svyset psu [pweight=v005], strata(strata) singleunit(centered)

*------------------------------------------------------------
* Estimate prevalence and confidence intervals
*------------------------------------------------------------

tempfile results

postfile handle group double mean ll ul using `results', replace

* Estimates by social group

forvalues g = 1/5 {

    quietly svy, subpop(if group == `g'): mean underweight

    matrix M = r(table)

    post handle (`g') (M[1,1]) (M[5,1]) (M[6,1])
}

* All five groups combined

quietly svy: mean underweight

matrix M = r(table)

post handle (6) (M[1,1]) (M[5,1]) (M[6,1])

postclose handle

use `results', clear

sort group

*------------------------------------------------------------
* Store point estimates for text labels
*------------------------------------------------------------

forvalues i = 1/6 {

    quietly sum mean if group == `i'

    local outcome_`i' = r(mean)
    local textpos_`i' = 0.28 + `i'
}

*------------------------------------------------------------
* Figure
*------------------------------------------------------------

#delimit ;

twoway
    (rcap ul ll group,
        lcolor(black)
    )
    (scatter mean group,
        msymbol(circle)
        mcolor(black)
    ),
    xlabel(
        1 "Adivasi"
        2 "Dalit"
        3 "OBC"
        4 "Forward"
        5 "Muslim"
        6 "All five groups",
        nogrid
    )
    ylabel(0(.05)0.3, grid)
    ytitle("Prevalence of underweight among nonpregnant women")
    xtitle("")
    yscale(range(0 .))
    graphregion(color(white) margin(r+12))
    plotregion(color(white))
    legend(off)
    text(`outcome_1' `textpos_1' "`=string(`outcome_1', "%4.2f")'",
        placement(west) size(small)
    )
    text(`outcome_2' `textpos_2' "`=string(`outcome_2', "%4.2f")'",
        placement(west) size(small)
    )
    text(`outcome_3' `textpos_3' "`=string(`outcome_3', "%4.2f")'",
        placement(west) size(small)
    )
    text(`outcome_4' `textpos_4' "`=string(`outcome_4', "%4.2f")'",
        placement(west) size(small)
    )
    text(`outcome_5' `textpos_5' "`=string(`outcome_5', "%4.2f")'",
        placement(west) size(small)
    )
    text(`outcome_6' `textpos_6' "`=string(`outcome_6', "%4.2f")'",
        placement(west) size(small)
    )
    text(-0.035 4.35 "caste Hindu",
        placement(west)
    );

#delimit cr

*------------------------------------------------------------
* Export
*------------------------------------------------------------

graph export "`outfile'", replace
