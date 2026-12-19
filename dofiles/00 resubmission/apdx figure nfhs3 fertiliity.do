do "$paths"
use "$nfhs3ir", clear

*============================================================*
* NFHS-3: Distribution of parity and birth spacing
* among pregnant women by social group
*============================================================*

*------------------------------------------------------------*
* 1. Pregnancy duration
*------------------------------------------------------------*

gen moperiod = .

replace moperiod = 1 if inrange(v215,101,128)
replace moperiod = 2 if inrange(v215,129,156)
replace moperiod = 3 if inrange(v215,157,184)
replace moperiod = 4 if inrange(v215,185,198)

replace moperiod = 1 if inrange(v215,201,204)
replace moperiod = 2 if inrange(v215,205,208)
replace moperiod = 3 if inrange(v215,209,213)

forvalues m = 1/11 {
    replace moperiod = `m' if v215 == 300 + `m'
}

gen gestdur = moperiod if v213 == 1
replace gestdur = v214 if missing(moperiod) & v213 == 1

gen preg = v213
replace preg = . if gestdur < 3 & v213 == 1
replace preg = . if missing(gestdur) & v213 == 1


*------------------------------------------------------------*
* 2. Social group
*------------------------------------------------------------*

gen group = .

* Adivasi
replace group = 1 if s46 == 2

* Dalit
replace group = 2 if s46 == 1

* Christian, Sikh, Jain (non-SC/ST)
replace group = 6 if inlist(v130,3,4,6) & missing(group)

* Muslim (non-SC/ST)
replace group = 5 if v130 == 2 & missing(group)

* OBC Hindu
replace group = 3 if v130 == 1 & s46 == 3

* Forward caste Hindu
replace group = 4 if v130 == 1 & inlist(s46,4,8)

cap label drop grouplbl

label define grouplbl ///
    1 "Adivasi" ///
    2 "Dalit" ///
    3 "OBC" ///
    4 "Forward" ///
    5 "Muslim" ///
    6 "Other"

label values group grouplbl


*------------------------------------------------------------*
* 3. Parity
*------------------------------------------------------------*

* v201 = total number of children ever born
* Parity here represents the order of the anticipated birth

gen parity = v201 + 1 if !missing(v201)
replace parity = 4 if parity > 4 & !missing(parity)

cap label drop paritylbl

label define paritylbl ///
    1 "1 (no live births)" ///
    2 "2 (1 live birth)" ///
    3 "3 (2 live births)" ///
    4 "4+ (3+ live births)"

label values parity paritylbl


*------------------------------------------------------------*
* 4. Birth spacing
*------------------------------------------------------------*

* Estimated interval between the most recent live birth
* and the anticipated birth of the current pregnancy

* v008  = interview date (CMC)
* b3_01 = date of most recent live birth (CMC)

gen birth_space = (v008 - b3_01) + (9 - gestdur) ///
    if preg == 1 & v201 > 0 & !missing(v201, b3_01, gestdur)

gen bs = .

replace bs = 1 if birth_space < 24 & !missing(birth_space)
replace bs = 2 if inrange(birth_space,24,36)
replace bs = 3 if birth_space > 36 & !missing(birth_space)

cap label drop bslbl

label define bslbl ///
    1 "under 2 years" ///
    2 "2-3 years" ///
    3 "over 3 years"

label values bs bslbl


*------------------------------------------------------------*
* 5. Sample restrictions
*------------------------------------------------------------*

keep if preg == 1
keep if v501 == 1
keep if inrange(v012,15,49)
keep if inrange(group,1,5)
keep if v005 > 0 & !missing(v005)

* Inspect distributions before producing figures

tab group
tab parity group, col
tab bs group, col


*============================================================*
* 6. Two-panel stacked bar figure
*============================================================*

local panels parity bs

local title_parity "A. Parity"
local title_bs "B. Time since last live birth"

cap mkdir "figures"

local outfile "figures/distribution of parity and birth spacing NFHS3.pdf"

* Same ordered blue palettes as NFHS-5 figure

local colors3 "eltblue%55 ebblue%55 emidblue%55"
local colors4 "eltblue%55 ebblue%55 emidblue%55 navy%55"

local graphlist ""

foreach panel of local panels {

    *--------------------------------------------------------*
    * Reset panel-specific locals
    *--------------------------------------------------------*

    local overvar "`panel'"
    local overtitle "`title_`panel''"

    local over_dummies ""
    local legend_order ""
    local baropts ""

    local vallab : value label `overvar'

    levelsof `overvar' if preg == 1, local(over)

    local n_categories : word count `over'

    if `n_categories' == 3 {
        local colors `colors3'
        local n_legend_cols = 3
    }
    else if `n_categories' == 4 {
        local colors `colors4'
        local n_legend_cols = 2
    }
    else {
        di as error "Unexpected number of categories in `overvar'."
        exit 198
    }

    local i = 1

    foreach level of local over {

        local dummy `overvar'_`level'

        capture drop `dummy'

        gen `dummy' = (`overvar' == `level') * 100 ///
            if !missing(`overvar')

        local over_dummies `over_dummies' `dummy'

        if "`vallab'" != "" {
            local lab : label `vallab' `level'
        }
        else {
            local lab "`level'"
        }

        local lab = subinstr(`"`lab'"', "\%", "%", .)

        local legend_order `legend_order' `i' `"`lab'"'

        local thiscolor : word `i' of `colors'

        local baropts `baropts' ///
            bar(`i', color("`thiscolor'") lcolor(none))

        local ++i
    }

    preserve

        keep if !missing(`overvar')

        count

        local sample_size : display %15.0fc r(N)
        local sample_size = strtrim("`sample_size'")

        local note_parity ///
            "n=`sample_size' (3+ month married pregnant women)"

        local note_bs ///
            "n=`sample_size' (3+ month married pregnant women who have at least 1 live birth)"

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
            note("`note_`overvar''", size(vsmall))
            name(g_nfhs3_`panel', replace);

        #delimit cr

    restore

    local graphlist `graphlist' g_nfhs3_`panel'
}


*------------------------------------------------------------*
* 7. Combine and export panels
*------------------------------------------------------------*

graph combine `graphlist', ///
    cols(1) ///
    xsize(6) ///
    ysize(6) ///
    name(combined_nfhs3, replace)

graph export "`outfile'", replace as(pdf) name(combined_nfhs3)
