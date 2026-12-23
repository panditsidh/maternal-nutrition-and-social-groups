do "$paths"

set more off
clear all

cap mkdir "figures"


/********************************************************************
FIGURE 4: LOCAL CASTE COMPOSITION

Panel A: Prepregnancy underweight at different caste rank cutoffs
Panel B: Cumulative distribution of local caste composition

Both panels have reversed x-axes.
Panels are stacked vertically.
********************************************************************/


/********************************************************************
PANEL A: PREPREGNANCY UNDERWEIGHT
********************************************************************/

*------------------------------------------------------------*
* Load cutoff-level point estimates and confidence intervals
*------------------------------------------------------------*

use "data/results/cutofflevel_results_with_ci_all51.dta", clear

keep if inlist(group,1,2,3)

capture drop cutoff_key

gen cutoff_key = round(cutoff*100)

isid cutoff_key group

assert _N==51*3

assert !missing(underweight_mean,underweight_ll,underweight_ul)


* Convert estimates to percentages

gen double pp_mean = 100*underweight_mean
gen double pp_ll   = 100*underweight_ll
gen double pp_ul   = 100*underweight_ul

keep cutoff_key group pp_mean pp_ll pp_ul


* Reshape to wide format

reshape wide pp_mean pp_ll pp_ul, ///
    i(cutoff_key) j(group)

gen double cutoff = cutoff_key/100


* Adivasi

rename pp_mean1 pct_adivasi_ppunderweight
rename pp_ll1 adivasi_ci_ll
rename pp_ul1 adivasi_ci_ul


* Dalit

rename pp_mean2 pct_dalit_ppunderweight
rename pp_ll2 dalit_ci_ll
rename pp_ul2 dalit_ci_ul


* OBC

rename pp_mean3 pct_obc_ppunderweight
rename pp_ll3 obc_ci_ll
rename pp_ul3 obc_ci_ul


tempfile panel_a_data

save `panel_a_data', replace 


*------------------------------------------------------------*
* Load Forward caste reference estimate and confidence interval
*------------------------------------------------------------*

use "data/results/grouplevel_results_with_ci.dta", clear

keep if estimate_level=="group" & level==4

assert _N==1

assert !missing(underweight_mean,underweight_ll,underweight_ul)

local forward_ppu = 100*underweight_mean[1]
local forward_ll  = 100*underweight_ll[1]
local forward_ul  = 100*underweight_ul[1]


*------------------------------------------------------------*
* Add Forward caste reference to Panel A dataset
*------------------------------------------------------------*

use `panel_a_data', clear

gen double forward_ppu   = `forward_ppu'
gen double forward_ci_ll = `forward_ll'
gen double forward_ci_ul = `forward_ul'

sort cutoff


*------------------------------------------------------------*
* Plot Panel A
*------------------------------------------------------------*

#delimit ;

twoway

    /* Confidence bands */

    /* Confidence bands */

    (rarea adivasi_ci_ul adivasi_ci_ll cutoff,
        sort fcolor(gs14%60) lcolor(gs11) lwidth(vthin))

    (rarea dalit_ci_ul dalit_ci_ll cutoff,
        sort fcolor(gs14%60) lcolor(gs11) lwidth(vthin))

    (rarea obc_ci_ul obc_ci_ll cutoff,
        sort fcolor(gs14%60) lcolor(gs11) lwidth(vthin))

    (rarea forward_ci_ul forward_ci_ll cutoff,
        sort fcolor(gs14%60) lcolor(gs11) lwidth(vthin))


    /* Point estimates */

    (line pct_adivasi_ppunderweight cutoff,
        sort lwidth(medthick) lcolor(navy))

    (line pct_dalit_ppunderweight cutoff,
        sort lwidth(medthick) lcolor(maroon))

    (line pct_obc_ppunderweight cutoff,
        sort lwidth(medthick) lcolor(green))

    (line forward_ppu cutoff,
        sort lpattern(dash) lcolor(gs8) lwidth(thin)),

    xscale(reverse range(0 1))

    xtick(0(0.02)1, tlength(tiny))

    xlabel(0(0.1)1,
        tlength(vsmall) angle(0) labsize(vsmall))

    ylabel(, angle(0) labsize(vsmall))

    title("B. Prepregnancy underweight at different"
          "levels of local caste composition",
          size(medlarge))

    xtitle("Maximum fraction of nearby households"
           "ranked higher in caste than the woman")

    ytitle("Prepregnancy underweight (%)")

    legend(order(5 "Adivasi"
                 6 "Dalit"
                 7 "OBC"
                 8 "Forward caste")
        rows(1) position(6) size(small))

    graphregion(color(white))

    name(ppu_cutoff_line, replace)

;

#delimit cr


graph save ppu_cutoff_line ///
    "figures/ppu_cutoff_line.gph", replace



/********************************************************************
PANEL B: CUMULATIVE DISTRIBUTION OF LOCAL CASTE COMPOSITION
********************************************************************/

use "$dataset", clear

keep if preg==1
keep if inlist(group,1,2,3)
keep if !missing(pct_psu_higher)
keep if v005>0 & !missing(v005)


*------------------------------------------------------------*
* Calculate cumulative percentage of pregnant women retained
*------------------------------------------------------------*

tempfile cdf_results
tempname cdf_handle

postfile `cdf_handle' ///
    double cutoff ///
    double adivasi_cdf dalit_cdf obc_cdf ///
    using `cdf_results', replace


forvalues c = 0(2)100 {

    local cutoff = `c'/100

    tempvar retained

    quietly gen byte `retained' = ///
        (pct_psu_higher<=`cutoff')

    foreach g of numlist 1/3 {

        quietly sum `retained' [aw=v005] ///
            if group==`g'

        local cdf`g' = 100*r(mean)

    }

    post `cdf_handle' ///
        (`cutoff') ///
        (`cdf1') ///
        (`cdf2') ///
        (`cdf3')

    drop `retained'

}

postclose `cdf_handle'


use `cdf_results', clear

sort cutoff


*------------------------------------------------------------*
* Plot Panel B
*------------------------------------------------------------*

#delimit ;

twoway

    (line adivasi_cdf cutoff,
        sort lwidth(medthick) lcolor(navy))

    (line dalit_cdf cutoff,
        sort lwidth(medthick) lcolor(maroon))

    (line obc_cdf cutoff,
        sort lwidth(medthick) lcolor(green)),

    xscale(reverse range(0 1))

    yscale(range(0 100))

    xtick(0(0.02)1, tlength(tiny))

    xlabel(0(0.1)1,
        tlength(vsmall) angle(0) labsize(vsmall))

    ylabel(0(20)100,
        angle(0) labsize(vsmall))

    title("B. Cumulative distribution of"
          "local caste composition",
          size(medlarge))

    xtitle("Maximum fraction of nearby households"
           "ranked higher in caste than the woman")

    ytitle("Pregnant women (%)")

    legend(order(1 "Adivasi"
                 2 "Dalit"
                 3 "OBC")
        rows(1) position(6) size(small))

    graphregion(color(white))

    name(caste_cdf, replace)

;

#delimit cr


graph save caste_cdf ///
    "figures/caste_cdf.gph", replace



/********************************************************************
COMBINE PANELS
********************************************************************/

#delimit ;

graph combine ppu_cutoff_line caste_cdf,

    cols(1)

    xsize(8)

    ysize(10)

    xcommon

    imargin(small)

    graphregion(color(white))

    note(
        "Notes: In Panel A, at each tick on the x-axis, the sample of Adivasi, Dalit, and OBC women is"
        "restricted to women for whom the fraction of nearby households ranked higher in caste is less"
        "than or equal to that value. Prepregnancy underweight is re-estimated using the reweighting"
        "method within the restricted sample. Shaded areas indicate pointwise 95% confidence intervals."
        "For Forward caste women, this fraction is always 0 by construction. Their estimate is shown"
        "as a line for reference. Panel B shows the cumulative percentage of pregnant women in each"
        "social group retained at each cutoff.",
        size(vsmall))

    name(figure4, replace)

;

#delimit cr



/********************************************************************
SAVE AND EXPORT
********************************************************************/

graph save figure4 ///
    "figures/figure4_local_caste_composition.gph", replace

graph export ///
    "figures/figure4_local_caste_composition.pdf", ///
    name(figure4) as(pdf) replace





// clear all
//
//
// do "$paths"
// // use "$dataset", clear
//
// tempfile results
//
// postfile handle ///
//     double cutoff adivasi_ppunderweight dalit_ppunderweight obc_ppunderweight ///
//     using `results', replace
//	
//	
// global binvars agebin rural less_edu noboy group
//
//
// forvalues c = 100(-2)0 {
//    
//     di "Now on cutoff `c'"
//    
//     qui { 
//    
//     use "$dataset", clear
//	
//    
//     local cutoff = `c'/100
//    
//     keep if pct_psu_higher <= `cutoff'
//    
//     do "dofiles/00 resubmission/040 reweighting"
//	
//
//     }
//    
//     foreach group in 1 2 3 {
//        
//         qui {
//         sum underweight if preg == 0 & group == `group' [aw=reweightingfxn]
//         local b`group' = r(mean)
//		
//        
//         sum dropbin if group == `group'
//         local pct_dropped = r(mean) * 100
//         }
//
//         if `pct_dropped' > 5 {
//             di "Warning: for cutoff `cutoff' and group `group', `pct_dropped'% pregnant women are dropped."
//         }
//        
//     }
//    
//     post handle (`cutoff') (`b1') (`b2') (`b3')
//    
// }
//
//
// postclose handle
//
//
// use `results', clear
//
//
// *------------------------------------------------------------
// * Save line-results dataset
// *------------------------------------------------------------
// foreach var in adivasi_ppunderweight dalit_ppunderweight obc_ppunderweight {
//     capture confirm variable pct_`var'
//     if _rc {
//         gen pct_`var' = 100 * `var'
//     }
// }
//
// tempfile line_results
// save `line_results', replace
//
//
// *------------------------------------------------------------
// * Build CI dataset from new cutoff-level results file
// *------------------------------------------------------------
// use "data/results/cutofflevel_results_with_ci.dta", clear
//
// keep if inlist(group, 1, 2, 3)
//
// gen pp_mean = 100 * underweight_mean
// gen pp_ll   = 100 * underweight_ll
// gen pp_ul   = 100 * underweight_ul
//
// keep group cutoff pp_mean pp_ll pp_ul
//
// tempfile ci_results
// save `ci_results', replace
//
//
// *------------------------------------------------------------
// * Merge CI variables into line-results dataset
// *------------------------------------------------------------
// use `line_results', clear
//
// merge 1:m cutoff using `ci_results', nogen
//
//
// * Split CI variables by group for easier graphing
// gen adivasi_ci_mean = pp_mean if group == 1
// gen adivasi_ci_ll   = pp_ll   if group == 1
// gen adivasi_ci_ul   = pp_ul   if group == 1
//
// gen dalit_ci_mean = pp_mean if group == 2
// gen dalit_ci_ll   = pp_ll   if group == 2
// gen dalit_ci_ul   = pp_ul   if group == 2
//
// gen obc_ci_mean = pp_mean if group == 3
// gen obc_ci_ll   = pp_ll   if group == 3
// gen obc_ci_ul   = pp_ul   if group == 3
//
//
// *------------------------------------------------------------
// * Forward caste reference line and CI
// *------------------------------------------------------------
// use "data/results/grouplevel_results_with_ci.dta", clear
//
// keep if estimate_level == "group" & level == 4
//
// gen forward_ppu = 100 * underweight_mean
// gen forward_ll  = 100 * underweight_ll
// gen forward_ul  = 100 * underweight_ul
//
// sum forward_ppu
// local forward_ppu = r(mean)
//
// sum forward_ll
// local forward_ll = r(mean)
//
// sum forward_ul
// local forward_ul = r(mean)
//
//
// *------------------------------------------------------------
// * Return to merged line + CI dataset
// *------------------------------------------------------------
// use `line_results', clear
// merge 1:m cutoff using `ci_results', nogen
//
//
// * Split CI variables by group for easier graphing
// gen adivasi_ci_mean = pp_mean if group == 1
// gen adivasi_ci_ll   = pp_ll   if group == 1
// gen adivasi_ci_ul   = pp_ul   if group == 1
//
// gen dalit_ci_mean = pp_mean if group == 2
// gen dalit_ci_ll   = pp_ll   if group == 2
// gen dalit_ci_ul   = pp_ul   if group == 2
//
// gen obc_ci_mean = pp_mean if group == 3
// gen obc_ci_ll   = pp_ll   if group == 3
// gen obc_ci_ul   = pp_ul   if group == 3
//
//
// * Add one Forward caste CI observation at x = 0
// gen forward_ci_ll = .
// gen forward_ci_ul = .
//
// local oldN = _N
// set obs `=`oldN' + 1'
//
// replace cutoff = 0 in `=`oldN' + 1'
// replace forward_ci_ll = `forward_ll' in `=`oldN' + 1'
// replace forward_ci_ul = `forward_ul' in `=`oldN' + 1'
//
//
// *------------------------------------------------------------
// * Graph
// *------------------------------------------------------------
// *------------------------------------------------------------
// * Graph
// *------------------------------------------------------------
//
// // local forward_ppu 16
//
// twoway ///
//     (line pct_adivasi_ppunderweight cutoff, sort lwidth(medthick) lcolor(navy)) ///
//     (rcap adivasi_ci_ul adivasi_ci_ll cutoff if !missing(adivasi_ci_ll), ///
//         lcolor(navy)) ///
//     ///
//     (line pct_dalit_ppunderweight cutoff, sort lwidth(medthick) lcolor(maroon)) ///
//     (rcap dalit_ci_ul dalit_ci_ll cutoff if !missing(dalit_ci_ll), ///
//         lcolor(maroon)) ///
//     ///
//     (line pct_obc_ppunderweight cutoff, sort lwidth(medthick) lcolor(green)) ///
//     (rcap obc_ci_ul obc_ci_ll cutoff if !missing(obc_ci_ll), ///
//         lcolor(green)) ///
//     ///
//     (function y = `forward_ppu', range(0 1) lpattern(dash) lcolor(gs10) lwidth(thin)) ///
//     (rcap forward_ci_ul forward_ci_ll cutoff if !missing(forward_ci_ll), ///
//         lcolor(gs8)) ///
//     ///
//     , ///
//     xscale(reverse range(0 1)) ///
// 	xtick(0(0.02)1, tlength(tiny)) ///
//     xlabel(1(.1)0, tlength(vsmall) angle(0) labsize(vsmall)) ///
//     ylabel(, angle(0) labsize(vsmall)) ///
// 	title("A. Prepregnancy underweight at different" "levels of local caste composition", size(medlarge)) ///
//     xtitle("Maximum fraction of nearby households" "ranked higher in caste than the woman") ///
//     ytitle("Prepregnancy underweight (%)") ///
//     legend(order(1 "Adivasi" 3 "Dalit" 5 "OBC" 7 "Forward caste") ///
//            rows(1) position(6)) ///
//     note("At each tick on the x-axis, the sample of Adivasi, Dalit, and OBC women is restricted to women for whom the fraction" ///
// 	"of nearby households ranked higher in caste is less than or equal to that value. Prepregnancy underweight is then" ///
//      "re-estimated using the reweighting method within the restricted sample. Confidence intervals are shown at select values." ///
//      "For Forward caste women, this fraction is always 0 by construction. Their estimate is shown as a line for reference.", size(vsmall))
//
// * Each 0.02 increment of maximum fraction of nearby households higher ranking in caste restricts the original sample of Adivasi, Dalit, and OBC women to those with a
//
// * At each 0.02 tick on the x-axis, the sample is restricted to women for whom the share of nearby households higher ranking in caste is less than the maximum 
//
//
//		 
// * Prepregnancy underweight is re-estimated at each 0.02 increment of maximum fraction of nearby households higher ranking in caste. 
// * Each increment restricts the original sample of Adivasi, Dalit, and OBC women to those with 
//
// graph save "figures/ppu_cutoff_line.gph", replace
//
// graph export "figures/ppu_by_pct_psu_higher_cutoff_with_ci.png", as(pdf) replace 
//
//
//
// do "dofiles/00 resubmission/091 two panel with cdf"
//
//
