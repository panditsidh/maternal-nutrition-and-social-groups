clear all


do "$paths"
// use "$dataset", clear

tempfile results

postfile handle ///
    double cutoff adivasi_ppunderweight dalit_ppunderweight obc_ppunderweight ///
    using `results', replace
	
	
global binvars agebin rural less_edu noboy group


forvalues c = 100(-2)0 {
    
    di "Now on cutoff `c'"
    
    qui { 
    
    use "$dataset", clear
	
    
    local cutoff = `c'/100
    
    keep if pct_psu_higher <= `cutoff'
    
    do "dofiles/00 resubmission/040 reweighting"
	

    }
    
    foreach group in 1 2 3 {
        
        qui {
        sum underweight if preg == 0 & group == `group' [aw=reweightingfxn]
        local b`group' = r(mean)
		
        
        sum dropbin if group == `group'
        local pct_dropped = r(mean) * 100
        }

        if `pct_dropped' > 5 {
            di "Warning: for cutoff `cutoff' and group `group', `pct_dropped'% pregnant women are dropped."
        }
        
    }
    
    post handle (`cutoff') (`b1') (`b2') (`b3')
    
}


postclose handle


use `results', clear


*------------------------------------------------------------
* Save line-results dataset
*------------------------------------------------------------
foreach var in adivasi_ppunderweight dalit_ppunderweight obc_ppunderweight {
    capture confirm variable pct_`var'
    if _rc {
        gen pct_`var' = 100 * `var'
    }
}

tempfile line_results
save `line_results', replace


*------------------------------------------------------------
* Build CI dataset from new cutoff-level results file
*------------------------------------------------------------
use "data/results/cutofflevel_results_with_ci.dta", clear

keep if inlist(group, 1, 2, 3)

gen pp_mean = 100 * underweight_mean
gen pp_ll   = 100 * underweight_ll
gen pp_ul   = 100 * underweight_ul

keep group cutoff pp_mean pp_ll pp_ul

tempfile ci_results
save `ci_results', replace


*------------------------------------------------------------
* Merge CI variables into line-results dataset
*------------------------------------------------------------
use `line_results', clear

merge 1:m cutoff using `ci_results', nogen


* Split CI variables by group for easier graphing
gen adivasi_ci_mean = pp_mean if group == 1
gen adivasi_ci_ll   = pp_ll   if group == 1
gen adivasi_ci_ul   = pp_ul   if group == 1

gen dalit_ci_mean = pp_mean if group == 2
gen dalit_ci_ll   = pp_ll   if group == 2
gen dalit_ci_ul   = pp_ul   if group == 2

gen obc_ci_mean = pp_mean if group == 3
gen obc_ci_ll   = pp_ll   if group == 3
gen obc_ci_ul   = pp_ul   if group == 3


*------------------------------------------------------------
* Forward caste reference line and CI
*------------------------------------------------------------
use "data/results/grouplevel_results_with_ci.dta", clear

keep if estimate_level == "group" & level == 4

gen forward_ppu = 100 * underweight_mean
gen forward_ll  = 100 * underweight_ll
gen forward_ul  = 100 * underweight_ul

sum forward_ppu
local forward_ppu = r(mean)

sum forward_ll
local forward_ll = r(mean)

sum forward_ul
local forward_ul = r(mean)


*------------------------------------------------------------
* Return to merged line + CI dataset
*------------------------------------------------------------
use `line_results', clear
merge 1:m cutoff using `ci_results', nogen


* Split CI variables by group for easier graphing
gen adivasi_ci_mean = pp_mean if group == 1
gen adivasi_ci_ll   = pp_ll   if group == 1
gen adivasi_ci_ul   = pp_ul   if group == 1

gen dalit_ci_mean = pp_mean if group == 2
gen dalit_ci_ll   = pp_ll   if group == 2
gen dalit_ci_ul   = pp_ul   if group == 2

gen obc_ci_mean = pp_mean if group == 3
gen obc_ci_ll   = pp_ll   if group == 3
gen obc_ci_ul   = pp_ul   if group == 3


* Add one Forward caste CI observation at x = 0
gen forward_ci_ll = .
gen forward_ci_ul = .

local oldN = _N
set obs `=`oldN' + 1'

replace cutoff = 0 in `=`oldN' + 1'
replace forward_ci_ll = `forward_ll' in `=`oldN' + 1'
replace forward_ci_ul = `forward_ul' in `=`oldN' + 1'


*------------------------------------------------------------
* Graph
*------------------------------------------------------------
*------------------------------------------------------------
* Graph
*------------------------------------------------------------

// local forward_ppu 16

twoway ///
    (line pct_adivasi_ppunderweight cutoff, sort lwidth(medthick) lcolor(navy)) ///
    (rcap adivasi_ci_ul adivasi_ci_ll cutoff if !missing(adivasi_ci_ll), ///
        lcolor(navy)) ///
    ///
    (line pct_dalit_ppunderweight cutoff, sort lwidth(medthick) lcolor(maroon)) ///
    (rcap dalit_ci_ul dalit_ci_ll cutoff if !missing(dalit_ci_ll), ///
        lcolor(maroon)) ///
    ///
    (line pct_obc_ppunderweight cutoff, sort lwidth(medthick) lcolor(green)) ///
    (rcap obc_ci_ul obc_ci_ll cutoff if !missing(obc_ci_ll), ///
        lcolor(green)) ///
    ///
    (function y = `forward_ppu', range(0 1) lpattern(dash) lcolor(gs10) lwidth(thin)) ///
    (rcap forward_ci_ul forward_ci_ll cutoff if !missing(forward_ci_ll), ///
        lcolor(gs8)) ///
    ///
    , ///
    xscale(reverse range(0 1)) ///
	xtick(0(0.02)1, tlength(tiny)) ///
    xlabel(1(.1)0, tlength(vsmall) angle(0) labsize(vsmall)) ///
    ylabel(, angle(0) labsize(vsmall)) ///
	title("A. Prepregnancy underweight at different" "levels of local caste composition", size(medlarge)) ///
    xtitle("Maximum fraction of nearby households" "ranked higher in caste than the woman") ///
    ytitle("Prepregnancy underweight (%)") ///
    legend(order(1 "Adivasi" 3 "Dalit" 5 "OBC" 7 "Forward caste") ///
           rows(1) position(6)) ///
    note("At each tick on the x-axis, the sample of Adivasi, Dalit, and OBC women is restricted to women for whom the fraction" ///
	"of nearby households ranked higher in caste is less than or equal to that value. Prepregnancy underweight is then" ///
     "re-estimated using the reweighting method within the restricted sample. Confidence intervals are shown at select values." ///
     "For Forward caste women, this fraction is always 0 by construction. Their estimate is shown as a line for reference.", size(vsmall))

* Each 0.02 increment of maximum fraction of nearby households higher ranking in caste restricts the original sample of Adivasi, Dalit, and OBC women to those with a

* At each 0.02 tick on the x-axis, the sample is restricted to women for whom the share of nearby households higher ranking in caste is less than the maximum 


		 
* Prepregnancy underweight is re-estimated at each 0.02 increment of maximum fraction of nearby households higher ranking in caste. 
* Each increment restricts the original sample of Adivasi, Dalit, and OBC women to those with 

graph save "figures/ppu_cutoff_line.gph", replace

graph export "figures/ppu_by_pct_psu_higher_cutoff_with_ci.png", as(pdf) replace 



do "dofiles/00 resubmission/091 two panel with cdf"


