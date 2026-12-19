do "$paths"
set more off

local decompvars parity_bs v190 psu_od_besideshh_q4

tempfile groupdata decompdata results

*============================================================
* 1. Prepare overall group estimates
*============================================================

use "data/results/bootstrap_grouplevel_all_800.dta", clear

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
assert _N==801

save `groupdata'


*============================================================
* 2. Prepare decomposition inputs
*============================================================

use "data/results/bootstrap_decomplevel_all_800.dta", clear

keep if inrange(grouplevel,1,4)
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

        assert _N==801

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
assert _N==801*3*3

save "data/results/kitagawa_iterations.dta", replace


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

drop if component=="gap" & decompvar!="parity_bs"

tab n_bootstrap

list decompvar grouplevel component n_bootstrap ///
    if n_bootstrap<1000, noobs

assert !missing(point_estimate,ci_ll,ci_ul)

save "data/results/kitagawa_results_with_ci.dta", replace


*============================================================
* 5. Format LaTeX table
*============================================================

gen double order = .
gen str200 rowlabel = ""

replace order = 1 if component=="gap"

replace rowlabel = ///
    "percentage point difference in prepregnancy underweight" ///
    if component=="gap"


* Panel A: Parity and birth spacing

replace order = 3 if decompvar=="parity_bs" & component=="within"
replace order = 4 if decompvar=="parity_bs" & component=="between"
replace order = 5 if decompvar=="parity_bs" & component=="pct"

replace rowlabel = ///
    "pp difference within parity + birthspacing category" if order==3

replace rowlabel = ///
    "pp difference across parity + birthspacing category" if order==4

replace rowlabel = ///
    "\% explained by parity + birthspacing" if order==5


* Panel B: Wealth

replace order = 7 if decompvar=="v190" & component=="within"
replace order = 8 if decompvar=="v190" & component=="between"
replace order = 9 if decompvar=="v190" & component=="pct"

replace rowlabel = "pp difference within wealth quintile" if order==7
replace rowlabel = "pp difference across wealth quintile" if order==8
replace rowlabel = "\% explained by wealth" if order==9


* Panel C: Open defecation

replace order = 11 if decompvar=="psu_od_besideshh_q4" & component=="within"
replace order = 12 if decompvar=="psu_od_besideshh_q4" & component=="between"
replace order = 13 if decompvar=="psu_od_besideshh_q4" & component=="pct"

replace rowlabel = ///
    "pp difference within quartile of share of nearby households that defecate in the open" ///
    if order==11

replace rowlabel = ///
    "pp difference across quartile of share of nearby households that defecate in the open" ///
    if order==12

replace rowlabel = "\% explained by PSU open defecation" if order==13


* Format point estimates and confidence intervals

gen str120 value = ///
    "\shortstack[c]{" ///
    + strtrim(string(point_estimate,"%9.1f")) ///
    + " " + char(92) + char(92) + "[2pt] {\footnotesize [" ///
    + strtrim(string(ci_ll,"%9.1f")) ///
    + ", " + strtrim(string(ci_ul,"%9.1f")) ///
    + "]}}"


keep order rowlabel grouplevel value

reshape wide value, i(order rowlabel) j(grouplevel)

rename value1 adivasi
rename value2 dalit
rename value3 obc


* Add panel headers

local N = _N
set obs `=`N'+3'

replace order = 2  in `=`N'+1'
replace order = 6  in `=`N'+2'
replace order = 10 in `=`N'+3'

replace rowlabel = ///
    "\textbf{Panel A: Decomposition by 10 parity + birthspacing}" ///
    if order==2

replace rowlabel = ///
    "\textbf{Panel B: Decomposition by wealth}" ///
    if order==6

replace rowlabel = ///
    "\textbf{Panel C: Decomposition by local open defecation prevalence}" ///
    if order==10


* Add blank rows before panel headers

expand 2 if inlist(order,2,6,10), gen(blankrow)

replace order = order-.5 if blankrow
replace rowlabel = "" if blankrow

sort order

keep rowlabel adivasi dalit obc

list rowlabel adivasi dalit obc, noobs clean


*============================================================
* 6. Export LaTeX table
*============================================================

#delimit ;

listtex rowlabel adivasi dalit obc
    using "tables/table2 kitagawa decomposition NEW.tex",
    replace
    rstyle(tabular)
    head(
        "\begingroup"
        "\renewcommand{\arraystretch}{1.3}"
        "\begin{tabular}{lccc}"
        "\toprule"
        " & Adivasi-Forward & Dalit-Forward & OBC-Forward \\"
        "\midrule"
    )
    foot(
        "\bottomrule"
        "\end{tabular}"
        "\endgroup"
    )
;

#delimit cr
