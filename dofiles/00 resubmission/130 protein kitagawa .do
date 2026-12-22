do "$paths"
set more off

capture mkdir "tables"

local decompvars protein_q4 psu_od_besideshh_q4

tempfile groupdata decompdata results

*============================================================
* 1. Prepare overall group estimates
*============================================================

use "data/results/bootstrap_grouplevel_all.dta", clear

keep if estimate_level=="group" & inrange(level,1,4)
keep iteration level underweight

rename underweight mean

* Add original sample point estimates as iteration 0

preserve

use "data/results/grouplevel_results_with_ci.dta", clear

keep if estimate_level=="group" & inrange(level,1,4)
keep level underweight_mean

rename underweight_mean mean
gen iteration = 0

tempfile grouppoints
save `grouppoints'

restore

append using `grouppoints'

reshape wide mean, i(iteration) j(level)

isid iteration
quietly summarize iteration, meanonly
local B = r(max)
assert r(min)==0
assert _N==`B'+1

save `groupdata'


*============================================================
* 2. Prepare decomposition inputs
*============================================================

use "data/results/bootstrap_decomplevel_all.dta", clear

keep if inrange(grouplevel,1,4) & inlist(decompvar,"protein_q4","psu_od_besideshh_q4")
drop if missing(decompvarlevel)

save `decompdata', replace


* Add original sample estimates as iteration 0

foreach d of local decompvars {

    use "$dataset", clear

    global binvars agebin rural less_edu noboy group `d'
    quietly do "dofiles/00 resubmission/040 reweighting"

    levelsof `d', local(levels)

    tempfile points
    tempname handle

    postfile `handle' int iteration str100 decompvar ///
        int decompvarlevel grouplevel ///
        double underweight proportion using `points', replace

    foreach p of local levels {

        tempvar indicator
        gen byte `indicator' = (`d'==`p') if !missing(`d')

        foreach g in 1 2 3 4 {

            quietly sum underweight [aw=reweightingfxn] ///
                if preg==0 & group==`g' & `d'==`p'
            local uw = r(mean)

            quietly sum `indicator' [aw=v005] ///
                if preg==1 & group==`g'
            local prop = r(mean)

            post `handle' (0) ("`d'") (`p') (`g') ///
                (`uw') (`prop')
        }

        drop `indicator'
    }

    postclose `handle'

    use `decompdata', clear
    append using `points'
    save `decompdata', replace
}


*============================================================
* 3. Kitagawa decomposition for every iteration
*============================================================

local first = 1

foreach d of local decompvars {

    foreach g in 1 2 3 {

        use `decompdata', clear

        keep if decompvar=="`d'" & inlist(grouplevel,`g',4)

        keep iteration decompvarlevel grouplevel underweight proportion

        levelsof decompvarlevel, local(levels)

        * Reshape comparison and Forward caste side by side

        reshape wide underweight proportion,  i(iteration decompvarlevel) j(grouplevel)

        rename underweight4 fwd_uw
        rename proportion4 fwd_prop

        rename underweight`g' comp_uw
        rename proportion`g' comp_prop

        * Reshape categories into columns

        reshape wide fwd_uw fwd_prop comp_uw comp_prop, i(iteration) j(decompvarlevel)

        * Merge overall underweight estimates

        merge 1:1 iteration using `groupdata',  assert(match) nogen

        assert _N==`B'+1

        * Overall gap in percentage points

        gen double gap = 100*(mean`g'-mean4)

        * Kitagawa components

        gen double within = 0
        gen double between = 0

        gen double fwd_total = 0
        gen double comp_total = 0

        foreach p of local levels {

            replace within = within + ///
                100*(comp_uw`p'-fwd_uw`p') * ///
                (comp_prop`p'+fwd_prop`p')/2 ///
                if !(comp_prop`p'==0 & fwd_prop`p'==0)

            replace between = between + ///
                100*(comp_prop`p'-fwd_prop`p') * ///
                (comp_uw`p'+fwd_uw`p')/2 ///
                if !(comp_prop`p'==0 & fwd_prop`p'==0)

            replace fwd_total = fwd_total + fwd_prop`p'
            replace comp_total = comp_total + comp_prop`p'
        }

        * Check that category proportions sum to one

        replace within = . if ///
            abs(fwd_total-1)>0.00001 | ///
            abs(comp_total-1)>0.00001

        replace between = . if ///
            abs(fwd_total-1)>0.00001 | ///
            abs(comp_total-1)>0.00001

        gen double pct = 100*between/gap

        gen double discrepancy = within+between-gap

        gen str100 decompvar = "`d'"
        gen grouplevel = `g'

        keep iteration decompvar grouplevel ///
            gap within between pct discrepancy

        * Append this comparison to the results

        if `first'==0 {
            append using `results'
        }

        save `results', replace
        local first = 0
    }
}

use `results', clear

sort decompvar grouplevel iteration

isid iteration decompvar grouplevel
assert _N==(`B'+1)*2*3

save "data/results/kitagawa_protein_sanitation_iterations.dta", replace


*============================================================
* 4. Point estimates and 95% confidence intervals
*============================================================

tempfile ciresults
tempname handle

postfile `handle' str100 decompvar int grouplevel ///
    str10 component double point_estimate ci_ll ci_ul ///
    int n_bootstrap using `ciresults', replace

foreach d of local decompvars {

    foreach g in 1 2 3 {

        foreach v in gap within between pct {

            quietly sum `v' if iteration==0 ///
                & decompvar=="`d'" & grouplevel==`g'

            local point = r(mean)

            quietly count if iteration>0 ///
                & decompvar=="`d'" & grouplevel==`g' ///
                & !missing(`v')

            local n = r(N)

            local ll = .
            local ul = .

            if `n'>0 {

                quietly _pctile `v' if iteration>0 ///
                    & decompvar=="`d'" & grouplevel==`g', ///
                    p(2.5 97.5)

                local ll = r(r1)
                local ul = r(r2)
            }

            post `handle' ("`d'") (`g') ("`v'") ///
                (`point') (`ll') (`ul') (`n')
        }
    }
}

postclose `handle'

use `ciresults', clear

* Overall gap is identical across decomposition variables

drop if component=="gap" & decompvar!="protein_q4"

tab n_bootstrap

list decompvar grouplevel component n_bootstrap ///
    if n_bootstrap<`B', noobs

assert !missing(point_estimate,ci_ll,ci_ul)

save "data/results/kitagawa_protein_sanitation_results_with_ci.dta", replace


*============================================================
* 5. Format LaTeX table
*============================================================

gen double order = .
gen str200 rowlabel = ""

replace order = 1 if component=="gap"

replace rowlabel = ///
    "percentage point difference in prepregnancy underweight" ///
    if component=="gap"


* Panel A: Protein consumption

replace order = 3 if decompvar=="protein_q4" & component=="within"
replace order = 4 if decompvar=="protein_q4" & component=="between"
replace order = 5 if decompvar=="protein_q4" & component=="pct"

replace rowlabel = ///
    "pp difference within protein consumption category" if order==3

replace rowlabel = ///
    "pp difference across protein consumption category" if order==4

replace rowlabel = ///
    "\% explained by protein consumption" if order==5


* Panel B: Neighborhood open defecation

replace order = 7 if decompvar=="psu_od_besideshh_q4" & component=="within"
replace order = 8 if decompvar=="psu_od_besideshh_q4" & component=="between"
replace order = 9 if decompvar=="psu_od_besideshh_q4" & component=="pct"

replace rowlabel = "pp difference within open defecation quartile" if order==7
replace rowlabel = "pp difference across open defecation quartiles" if order==8
replace rowlabel = "\% explained by neighborhood open defecation" if order==9


* Format point estimates and confidence intervals

gen str80 value = strtrim(string(point_estimate,"%9.1f"))

expand 2, gen(cirow)

replace value = "{\footnotesize [" + strtrim(string(ci_ll,"%9.1f")) ///
    + ", " + strtrim(string(ci_ul,"%9.1f")) + "]}" if cirow

replace order = order+.25 if cirow
replace rowlabel = "" if cirow

keep order rowlabel grouplevel value

reshape wide value, i(order rowlabel) j(grouplevel)

rename value1 adivasi
rename value2 dalit
rename value3 obc


* Add panel headers

local N = _N
set obs `=`N'+2'

replace order = 2  in `=`N'+1'
replace order = 6  in `=`N'+2'

replace rowlabel = ///
    "\textbf{Panel A: Decomposition by protein consumption}" ///
    if order==2

replace rowlabel = ///
    "\textbf{Panel B: Decomposition by neighborhood open defecation}" ///
    if order==6

* Add blank rows before panel headers

expand 2 if inlist(order,2,6), gen(blankrow)

replace order = order-.5 if blankrow
replace rowlabel = "" if blankrow

sort order

keep order rowlabel adivasi dalit obc

list rowlabel adivasi dalit obc, noobs clean


*============================================================
* 6. Export LaTeX table
*============================================================

* Write explicit row endings to control spacing after CI rows.
tempname tex
file open `tex' using "tables/table2 kitagawa decomposition protein sanitation.tex", write text replace

file write `tex' "\begin{tabular}{lccc}" _n
file write `tex' "\toprule" _n
file write `tex' " & Adivasi-Forward & Dalit-Forward & OBC-Forward " _char(92) _char(92) _n
file write `tex' "\midrule" _n

forvalues i = 1/`=_N' {
    file write `tex' (rowlabel[`i']) " & " (adivasi[`i']) " & " ///
        (dalit[`i']) " & " (obc[`i']) " " _char(92) _char(92)

    if mod(order[`i'],1)==.25 {
        file write `tex' "[6pt]"
    }

    file write `tex' _n
}

file write `tex' "\bottomrule" _n
file write `tex' "\end{tabular}" _n
file close `tex'



// /********************************************************************
// Purpose:
//     Protein-only Kitagawa decomposition of prepregnancy underweight gaps
//
// Output:
//     tables/table2 kitagawa decomposition protein.tex
// ********************************************************************/
//
// clear all
// set more off
//
// do "$paths"
//
// tempname decompresults
// tempfile decompresultsfile
//
// capture postclose `decompresults'
//
// postfile `decompresults' ///
//     str100 quantity ///
//     double adivasigap dalitgap obcgap ///
//     using `decompresultsfile', replace
//
//
// *------------------------------------------------------------
// * Outcome and decomposition variable
// *------------------------------------------------------------
//
// local outcome underweight
// local decompvar protein_q4
//
//
// *------------------------------------------------------------
// * First calculate total gaps
// *------------------------------------------------------------
//
// use "$dataset", clear
//
//
//
// global binvars agebin rural less_edu noboy group 
// do "dofiles/00 resubmission/040 reweighting"
//
// * Forward caste prepreg outcome
// quietly sum `outcome' [aw=reweightingfxn] if group == 4 & preg == 0
// local fwd_`outcome' = r(mean) * 100
//
// * Adivasi, Dalit, OBC prepreg outcomes and gaps
// foreach g in 1 2 3 {
//
//     quietly sum `outcome' [aw=reweightingfxn] if group == `g' & preg == 0
//     local group_`g'_`outcome' = r(mean) * 100
//
//     local diff_`g' = `group_`g'_`outcome'' - `fwd_`outcome''
//
// }
//
// post `decompresults' ///
//     ("gaps") ///
//     (`diff_1') (`diff_2') (`diff_3')
//
//
// *------------------------------------------------------------
// * Kitagawa decomposition by protein_q4
// *------------------------------------------------------------
//
// use "$dataset", clear
//
//
//
//
//
// global binvars agebin rural less_edu noboy group `decompvar'
// do "dofiles/00 resubmission/040 reweighting"
//
// levelsof `decompvar' if !missing(`decompvar'), local(decompvarlevels)
//
// foreach g in 1 2 3 {
//
//     local within_group_`g' = 0
//     local between_group_`g' = 0
//
//     foreach p in `decompvarlevels' {
//
//         tempvar level_indicator
//         gen `level_indicator' = (`decompvar' == `p') if !missing(`decompvar')
//
//         * Proportion of forward caste pregnant women at protein level p
//         quietly sum `level_indicator' if group == 4 & preg == 1 [aw=v005]
//         local fwd_wt_`p' = r(mean)
//
//         * Proportion of group g pregnant women at protein level p
//         quietly sum `level_indicator' if group == `g' & preg == 1 [aw=v005]
//         local g_wt_`p' = r(mean)
//
//         drop `level_indicator'
//
//         * Prepreg underweight of forward caste women at protein level p
//         quietly sum `outcome' if group == 4 & `decompvar' == `p' & preg == 0 [aw=reweightingfxn]
//         local fwd_outcome_`p' = r(mean) * 100
//
//         * Prepreg underweight of group g women at protein level p
//         quietly sum `outcome' if group == `g' & `decompvar' == `p' & preg == 0 [aw=reweightingfxn]
//         local g_outcome_`p' = r(mean) * 100
//
//         * Within-group / unexplained component
//         local within_level_`p' = ///
//             (`g_outcome_`p'' - `fwd_outcome_`p'') * ///
//             (`g_wt_`p'' + `fwd_wt_`p'') / 2
//
//         * Between-group / compositional component
//         local between_level_`p' = ///
//             (`g_wt_`p'' - `fwd_wt_`p'') * ///
//             (`g_outcome_`p'' + `fwd_outcome_`p'') / 2
//
//         local within_group_`g' = ///
//             `within_group_`g'' + `within_level_`p''
//
//         local between_group_`g' = ///
//             `between_group_`g'' + `between_level_`p''
//
//     }
//
//     local pct_group_`g' = (`between_group_`g'' / `diff_`g'') * 100
//
// }
//
// post `decompresults' ///
//     ("within group protein_q4") ///
//     (`within_group_1') (`within_group_2') (`within_group_3')
//
// post `decompresults' ///
//     ("between group protein_q4") ///
//     (`between_group_1') (`between_group_2') (`between_group_3')
//
// post `decompresults' ///
//     ("pct explained protein_q4") ///
//     (`pct_group_1') (`pct_group_2') (`pct_group_3')
//
//
// postclose `decompresults'
//
// use `decompresultsfile', clear
//
//
// *------------------------------------------------------------
// * Format results for LaTeX table
// *------------------------------------------------------------
//
// gen order = .
//
// replace order = 1 if quantity == "gaps"
// replace order = 3 if quantity == "within group protein_q4"
// replace order = 4 if quantity == "between group protein_q4"
// replace order = 5 if quantity == "pct explained protein_q4"
//
// gen str120 rowlabel = ""
//
// replace rowlabel = "percentage point difference in prepregnancy underweight" ///
//     if quantity == "gaps"
//
// replace rowlabel = "pp difference within protein consumption category" ///
//     if quantity == "within group protein_q4"
//
// replace rowlabel = "pp difference across protein consumption category" ///
//     if quantity == "between group protein_q4"
//
// replace rowlabel = "\% explained by protein consumption" ///
//     if quantity == "pct explained protein_q4"
//
//
// * Format numeric columns as strings
// gen str20 adivasi = string(adivasigap, "%9.1f")
// gen str20 dalit   = string(dalitgap,   "%9.1f")
// gen str20 obc     = string(obcgap,     "%9.1f")
//
//
// * Add panel header row
// local oldN = _N
// set obs `=`oldN' + 1'
//
// replace order = 2 in `=`oldN' + 1'
// replace rowlabel = "\textbf{Decomposition by protein consumption}" ///
//     in `=`oldN' + 1'
//
// gen panelheader = order == 2
//
// replace adivasi = "" if panelheader
// replace dalit   = "" if panelheader
// replace obc     = "" if panelheader
//
//
// * Add blank row before panel header
// expand 2 if panelheader, gen(blankrow)
//
// replace order = order - .5 if blankrow
//
// replace rowlabel = "" if blankrow
// replace adivasi  = "" if blankrow
// replace dalit    = "" if blankrow
// replace obc      = "" if blankrow
//
//
// sort order
//
// keep rowlabel adivasi dalit obc
//
//
// *------------------------------------------------------------
// * Export with listtex
// *------------------------------------------------------------
//
// #delimit ;
//
// listtex rowlabel adivasi dalit obc
//     using "tables/table2 kitagawa decomposition protein.tex",
//     replace
//     rstyle(tabular)
//     head(
//         "\begin{tabular}{lccc}"
//         "\toprule"
//         " & Adivasi-Forward & Dalit-Forward & OBC-Forward \\"
//         "\midrule"
//     )
//     foot(
//         "\bottomrule"
//         "\end{tabular}"
//     )
// ;
//
// #delimit cr
