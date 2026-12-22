* figure_parity_birth_spacing: combine distributions and existing estimates
clear all
set more off
do "$paths"
capture mkdir "figures"

* Distribution panels
use "$dataset", clear
drop if group == 6 | missing(group)
local panels parity bs
local title_parity "A. Parity distribution"
local title_bs "B. Birth spacing distribution"

local colors3 "eltblue%55 ebblue%55 emidblue%55"
local colors4 "eltblue%55 ebblue%55 emidblue%55 navy%55"
local colors5 "eltblue%55 ebblue%55 emidblue%55 navy%55 dknavy%55"




local graphlist ""

foreach panel of local panels {
    
    *--------------------------------------------------------
    * Reset panel-specific locals
    *--------------------------------------------------------
    
    local overvar "`panel'"
    local overtitle "`title_`panel''"
    local over_dummies ""
    local legend_order ""
    local baropts ""
    
    * Get value label attached to this variable
    local vallab : value label `overvar'
    
    * Get levels among pregnant women only
    levelsof `overvar' if preg == 1, local(over)
    
    * Number of categories
    local n_categories : word count `over'
    
	if `n_categories' == 3 {
		local colors `colors3'
		local n_legend_cols = 3
	}
	else if `n_categories' == 4 {
		local colors `colors4'
		local n_legend_cols = 2
	}
	else if `n_categories' == 5 {
		local colors `colors5'
		local n_legend_cols = 3
	}
	else {
		di as error "Panel `overvar' has `n_categories' categories; define a color palette for this case."
		exit 198
	}
    
    local i = 1
    
    foreach level of local over {
        
        * Dummy variable for this category
        local dummy `overvar'_`level'
        
        capture drop `dummy'
        gen `dummy' = (`overvar' == `level') * 100 if !missing(`overvar')
        
        * Add dummy to stacked bar variable list
        local over_dummies `over_dummies' `dummy'
        
        * Get value label for this category
        if "`vallab'" != "" {
            local lab : label `vallab' `level'
        }
        else {
            local lab "`level'"
        }
        
        * Clean labels for graph legend
        local lab = subinstr(`"`lab'"', "\%", "%", .)
        
        * Add to legend order
        local legend_order `legend_order' `i' `"`lab'"'
        
        * Assign consistent ordered blue shading
        local thiscolor : word `i' of `colors'
        local baropts `baropts' bar(`i', color("`thiscolor'") lcolor(none))
        
        local ++i
    }
    
    preserve
        
        keep if preg == 1
        
        count if !missing(`overvar')
        local sample_size : display %15.0fc r(N)
		local note_wealth_index "n=`sample_size' (3+ month married pregnant women)"
		local note_parity "n=`sample_size' (3+ month married pregnant women)"
		
		local note_bs "n=`sample_size' (3+ month married pregnant women with 1+ prior live births)"

        
        #delimit ;
        graph hbar (mean) `over_dummies' [aw=v005],
            over(group, label(angle(0) labsize(tiny)))
            stack
            `baropts'
            legend(order(`legend_order')
                   cols(`n_legend_cols')
                   pos(6)
                   size(vsmall)
				   symxsize(small)
				   symysize(small)
                   region(lstyle(none)))
            blabel(bar, format(%4.0f) position(inside) size(tiny))
            ytitle("Percent", size(vsmall))
            ylabel(0(20)100, labsize(vsmall))
            title("`overtitle'", size(small))
			note("`note_`overvar''", size(tiny))
            graphregion(color(white))
            name(g_`panel', replace);
        #delimit cr
        
    restore
    
    local graphlist `graphlist' g_`panel'
}


* Estimate panels
use "data/results/decomplevel_results_with_ci.dta", clear

*------------------------------------------------------------
* Keep groups to graph
*------------------------------------------------------------
keep if inlist(grouplevel, 1, 2, 3, 4)

*------------------------------------------------------------
* Scale underweight estimates from proportion to percent
*------------------------------------------------------------
foreach v in underweight_mean underweight_ll underweight_ul {
    replace `v' = 100 * `v'
}

*------------------------------------------------------------
* Output folder
*------------------------------------------------------------
capture mkdir "figures"

*------------------------------------------------------------
* Social group labels
*------------------------------------------------------------
capture label drop grouplbl
label define grouplbl ///
    1 "Adivasi" ///
    2 "Dalit" ///
    3 "OBC" ///
    4 "Forward" ///
    5 "Muslim", replace

label values grouplevel grouplbl

*------------------------------------------------------------
* X-axis value labels
* Name labels as `overvar'lbl so we can call them dynamically
*------------------------------------------------------------
capture label drop paritylbl
label define paritylbl ///
    1 "1 (no live births)" ///
    2 "2 (1 live birth)" ///
    3 "3 (2 live births)" ///
    4 "4+ (3+ live births)", replace

capture label drop bslbl
label define bslbl ///
    1 "Under 2 years" ///
    2 "2-3 years" ///
    3 "Over 3 years", replace

capture label drop v190lbl
label define v190lbl ///
    1 "Poorest" ///
    2 "Poorer" ///
    3 "Middle" ///
    4 "Richer" ///
    5 "Richest", replace


local figtitle_parity "C. Prepregnancy underweight by parity"
local figtitle_bs "D. Prepregnancy underweight by birth spacing"
local overvars parity bs

local outcome underweight
local ytitle "Underweight (%)"

local colors navy forest_green dkorange maroon
local symbols Oh Sh Dh Th

local graphlist

*------------------------------------------------------------
* Loop over decomposition variables
*------------------------------------------------------------
foreach dv of local overvars {

    preserve

        *------------------------------------------------------------
        * Keep current decomposition variable
        *------------------------------------------------------------
        keep if decompvar == "`dv'"
        drop if missing(decompvarlevel)
        drop if missing(grouplevel)
        drop if missing(`outcome'_mean)

        *------------------------------------------------------------
        * X-axis variable
        *------------------------------------------------------------
        gen double x = decompvarlevel

        *------------------------------------------------------------
        * Dynamic stagger within each x-axis category
        *------------------------------------------------------------
        capture drop grouppos offset xpos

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

        *------------------------------------------------------------
        * Y-axis range: add 5 percentage points of headroom
        *------------------------------------------------------------
        quietly summarize `outcome'_ll, meanonly
        local ymin = r(min)

        quietly summarize `outcome'_ul, meanonly
        local ymax = r(max) + 5

        * Optional: keep lower bound clean if estimates are all positive
        if `ymin' > 0 {
            local ymin = 0
        }

        *------------------------------------------------------------
        * Dynamic x-axis labels
        * Assumes value label is named `dv'lbl
        * e.g. bs -> bslbl, parity -> paritylbl
        *------------------------------------------------------------
        local labname "`dv'lbl"

        levelsof x, local(xlevels) clean

        local xlabels

        foreach lev of local xlevels {
            local thislab : label `labname' `lev'

            if `"`thislab'"' == "" {
                local thislab "`lev'"
            }

            local xlabels `xlabels' `lev' `"`thislab'"'
        }

        *------------------------------------------------------------
        * Build twoway layers dynamically by social group
        *------------------------------------------------------------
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
                (rcap `outcome'_ul `outcome'_ll xpos if grouplevel == `g', ///
                    lcolor(`color'%60)) ///
                (scatter `outcome'_mean xpos if grouplevel == `g', ///
                    mcolor(`color') ///
                    msymbol(`symbol') ///
                    msize(small) ///
                    mlab(`outcome'_mean) ///
                    mlabposition(12) ///
                    mlabsize(tiny) ///
                    mlabformat(%4.1f) ///
                    mlabcolor(`color'))

            * Legend only for scatter layers.
            * Each group contributes:
            *   rcap    = 2*k - 1
            *   scatter = 2*k
            local scatter_layer = 2 * `k'

            local legend `legend' `scatter_layer' `"`glab'"'
        }

        *------------------------------------------------------------
        * Single graph
        *------------------------------------------------------------
        local gname "underweight_`dv'"

        local xscaleopt "xscale(range(`xmin' `xmax'))"

        /*
        if "`dv'" == "psu_od_besideshh_q4" {
            local xscaleopt "xscale(reverse range(`xmin' `xmax'))"
        }
        */

        twoway `plots', ///
            xlabel(`xlabels', angle(45) labsize(vsmall) nogrid) ///
            `xscaleopt' ///
            ylabel(`ymin'(5)`ymax', angle(horizontal) labsize(tiny) grid) ///
            yscale(range(`ymin' `ymax')) ///
            ytitle("`ytitle'", size(vsmall)) ///
            xtitle("") ///
            title("`figtitle_`dv''", size(small)) ///
            legend(order(`legend') cols(4) pos(6) ring(1) region(lstyle(none)) size(tiny)) ///
            graphregion(color(white)) ///
            plotregion(color(white)) ///
            name(`gname', replace)


        local graphlist `graphlist' `gname'

    restore
}


* Combine panels in row-major order
graph combine g_parity g_bs underweight_parity underweight_bs, ///
    cols(2) xsize(11) ysize(8) ///
    graphregion(color(white)) name(figure_parity_birth_spacing, replace)

graph save "figures/figure_parity_birth_spacing.gph", replace
graph export "figures/figure_parity_birth_spacing.pdf", replace
graph export "figures/figure_parity_birth_spacing.png", replace width(3000)
