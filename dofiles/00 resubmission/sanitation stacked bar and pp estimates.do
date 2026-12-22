/********************************************************************
Purpose:
    Panel A: Distribution of neighborhood open defecation quartiles
             among pregnant women by social group.

    Panel B: Prepregnancy underweight estimates and 95% CIs
             by neighborhood open defecation quartile and social group.

    Combine both panels into one figure.

Inputs:
    $dataset
    data/results/decomplevel_results_with_ci.dta

Outputs:
    figures/psu_od_besideshh_q4_distribution.gph
    figures/psu_od_besideshh_q4_underweight.gph
    figures/combined_sanitation_distribution_underweight.pdf
    figures/combined_sanitation_distribution_underweight.png
********************************************************************/

clear all
set more off

do "$paths"

capture mkdir "figures"


/********************************************************************
PANEL A: SANITATION DISTRIBUTION AMONG PREGNANT WOMEN
********************************************************************/

use "$dataset", clear

drop if group == 6 | group == .

keep if preg == 1
keep if !missing(psu_od_besideshh_q4, group)

count
local sample_size : display %15.0fc r(N)

local colors "eltblue%55 ebblue%55 emidblue%55 navy%55"

local vallab : value label psu_od_besideshh_q4

local dummies ""
local legend_order ""
local baropts ""
local xlabels ""

levelsof psu_od_besideshh_q4, local(levels)

local i = 1

foreach level of local levels {

    gen psu_od_besideshh_q4_`level' = ///
        (psu_od_besideshh_q4 == `level') * 100

    local dummies `dummies' psu_od_besideshh_q4_`level'

    if "`vallab'" != "" {
        local lab : label `vallab' `level'
    }
    else {
        local lab "`level'"
    }

    local lab = subinstr(`"`lab'"', "\%", "%", .)

    local legend_order `legend_order' `i' `"`lab'"'

    * Store labels for Panel B
    local xlabels `xlabels' `level' `"`lab'"'

    local thiscolor : word `i' of `colors'

    local baropts `baropts' ///
        bar(`i', color("`thiscolor'") lcolor(none))

    local ++i
}


#delimit ;

graph hbar (mean) `dummies' [aw=v005],
    over(group, label(angle(0) labsize(tiny)))
    stack
    `baropts'
    legend(order(`legend_order')
           cols(2)
           pos(6)
           size(vsmall)
           symxsize(small)
           symysize(small)
           region(lstyle(none)))
    blabel(bar, format(%4.0f) position(inside) size(tiny))
    ytitle("Percent", size(vsmall))
    ylabel(0(20)100, labsize(vsmall))
    title("A. Neighborhood open defecation distribution", size(small))
    note("n=`sample_size' (3+ month married pregnant women)", size(vsmall))
    graphregion(color(white))
    plotregion(color(white))
    name(psu_od_besideshh_q4_distribution, replace);

#delimit cr


graph save "figures/psu_od_besideshh_q4_distribution.gph", replace

graph export "figures/psu_od_besideshh_q4_distribution.pdf", ///
    replace as(pdf) name(psu_od_besideshh_q4_distribution)



/********************************************************************
PANEL B: PREPREGNANCY UNDERWEIGHT BY SANITATION QUARTILE
********************************************************************/

use "data/results/decomplevel_results_with_ci.dta", clear


*------------------------------------------------------------
* Keep sanitation only
*------------------------------------------------------------

keep if decompvar == "psu_od_besideshh_q4"
keep if inlist(grouplevel, 1, 2, 3, 4)

drop if missing(decompvarlevel)
drop if missing(grouplevel)
drop if missing(underweight_mean)


* Percent scale

foreach v in underweight_mean underweight_ll underweight_ul {
    replace `v' = 100 * `v'
}


*------------------------------------------------------------
* Social group labels
*------------------------------------------------------------

capture label drop grouplbl

label define grouplbl ///
    1 "Adivasi" ///
    2 "Dalit" ///
    3 "OBC" ///
    4 "Forward", replace

label values grouplevel grouplbl


*------------------------------------------------------------
* X-axis and staggered group positions
*------------------------------------------------------------

gen double x = decompvarlevel

egen grouppos = group(grouplevel)

quietly summarize grouppos, meanonly
local n_groups = r(max)

local radius = 1.7 * min(0.12, 0.035 + 0.02 * `n_groups')

gen double offset = .

if `n_groups' == 1 {
    replace offset = 0
}
else {
    replace offset = -`radius' + ///
        (grouppos - 1) * (2 * `radius' / (`n_groups' - 1))
}

gen double xpos = x + offset

quietly summarize x, meanonly
local xmin = r(min) - .30
local xmax = r(max) + .30

quietly summarize underweight_ll, meanonly
local ymin = r(min)

quietly summarize underweight_ul, meanonly
local ymax = r(max) + 5

if `ymin' > 0 {
    local ymin = 0
}


*------------------------------------------------------------
* Build plot layers
*------------------------------------------------------------

local colors navy forest_green dkorange maroon
local symbols Oh Sh Dh Th

levelsof grouplevel, local(groups_graph) clean

local plots
local legend
local k = 0

foreach g of local groups_graph {

    local ++k

    local color  : word `k' of `colors'
    local symbol : word `k' of `symbols'

    local glab : label grouplbl `g'

    local plots `plots' ///
        (rcap underweight_ul underweight_ll xpos if grouplevel == `g', ///
            lcolor(`color'%60)) ///
        (scatter underweight_mean xpos if grouplevel == `g', ///
            mcolor(`color') ///
            msymbol(`symbol') ///
            msize(small) ///
            mlab(underweight_mean) ///
            mlabposition(12) ///
            mlabsize(tiny) ///
            mlabformat(%4.1f) ///
            mlabcolor(`color'))

    local scatter_layer = 2 * `k'

    local legend `legend' `scatter_layer' `"`glab'"'
}


*------------------------------------------------------------
* Graph
*------------------------------------------------------------

twoway `plots', ///
    xlabel(`xlabels', angle(30) labsize(vsmall) nogrid) ///
    xscale(range(`xmin' `xmax')) ///
    ylabel(`ymin'(5)`ymax', angle(horizontal) labsize(tiny) grid) ///
    yscale(range(`ymin' `ymax')) ///
    ytitle("Prepregnancy underweight (%)", size(vsmall)) ///
    xtitle("") ///
    title("B. Prepregnancy underweight by neighborhood open defecation", ///
        size(small)) ///
    legend(order(`legend') cols(4) pos(11) ring(0) ///
        region(lstyle(none)) size(tiny)) ///
    graphregion(color(white)) ///
    plotregion(color(white)) ///
    name(psu_od_besideshh_q4_underweight, replace)


graph save "figures/psu_od_besideshh_q4_underweight.gph", replace

graph export "figures/psu_od_besideshh_q4_underweight.pdf", ///
    replace as(pdf) name(psu_od_besideshh_q4_underweight)

graph export "figures/psu_od_besideshh_q4_underweight.png", ///
    replace as(png) name(psu_od_besideshh_q4_underweight) width(2400)



/********************************************************************
COMBINE PANELS
********************************************************************/

graph combine ///
    psu_od_besideshh_q4_distribution ///
    psu_od_besideshh_q4_underweight, ///
    cols(1) ///
    xsize(7.5) ///
    ysize(10) ///
    graphregion(color(white)) ///
    name(sanitation_distribution, replace)


graph save "figures/combined_sanitation_distribution_underweight.gph", ///
    replace

graph export "figures/combined_sanitation_distribution_underweight.pdf", ///
    replace as(pdf) name(sanitation_distribution)

graph export "figures/combined_sanitation_distribution_underweight.png", ///
    replace as(png) name(sanitation_distribution) width(2400)
