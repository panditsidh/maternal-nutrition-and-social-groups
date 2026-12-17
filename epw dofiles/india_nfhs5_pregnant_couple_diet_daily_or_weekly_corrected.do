********************************************************************************
* india_nfhs5_pregnant_couple_diet_daily_or_weekly_corrected.do
*
* PURPOSE
*   Compare DAILY-OR-WEEKLY consumption between husbands and currently pregnant wives
*   in linked India NFHS-5 couples.
*
*   Output is printed to the Stata console only.
*
* COUPLE LINKAGE
*   Men's MR:
*       mv000 mv001 mv002 mv034_1
*
*   Women's IR:
*       v000  v001  v002  v003
*
* SAMPLE
*   - currently married man
*   - exactly one wife/partner
*   - wife listed in household
*   - exact wife match in IR
*   - wife currently pregnant: v213 == 1
*   - household selected for men's state module
*
* SURVEY DESIGN
*   Weight:  smweight
*   PSU:     mv021
*   Strata:  mv022
*
* IMPORTANT CORRECTION
*   sm630a-sm630i are men's state-module diet variables, so this version uses
*   the state-module weight smweight and requires smsmod==1. It does NOT use
*   the general men's individual weight mv005.
*
* DIET RESPONSE CODES
*   0 = Never
*   1 = Daily
*   2 = Weekly
*   3 = Occasionally
*
* MAIN OUTCOME
*   Frequent consumption = DAILY OR WEEKLY = response code 1 or 2.
*   Occasionally (3) and never (0) are coded as not frequent.
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 1. FILE PATHS
********************************************************************************

global mr ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5mr/IAMR7EFL.DTA"

global ir ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA"

********************************************************************************
* 2. PREPARE WOMEN'S FILE
********************************************************************************

use "$ir", clear

foreach required in v000 v001 v002 v003 v213 ///
                    s731a s731b s731c s731d s731e ///
                    s731f s731g s731h s731i {
    capture confirm variable `required'
    if _rc {
        display as error "Required women's variable `required' not found."
        exit 111
    }
}

keep v000 v001 v002 v003 v213 ///
    s731a s731b s731c s731d s731e ///
    s731f s731g s731h s731i

rename v003 wife_line

rename s731a w_milk
rename s731b w_pulses
rename s731c w_leafy
rename s731d w_fruit
rename s731e w_eggs
rename s731f w_fish
rename s731g w_meat
rename s731h w_fried
rename s731i w_aerated

isid v000 v001 v002 wife_line

tempfile wives
save `wives', replace

********************************************************************************
* 3. PREPARE MEN'S FILE AND MERGE WIFE
********************************************************************************

use "$mr", clear

foreach required in mv000 mv001 mv002 mv034_1 mv035 mv501 ///
                    mv021 mv022 smweight smsmod ///
                    sm630a sm630b sm630c sm630d sm630e ///
                    sm630f sm630g sm630h sm630i {
    capture confirm variable `required'
    if _rc {
        display as error "Required men's variable `required' not found."
        exit 111
    }
}

gen byte married_one_wife = mv501==1 & mv035==1
gen byte wife_in_household = mv034_1>0 & mv034_1<.

rename mv000 v000
rename mv001 v001
rename mv002 v002
rename mv034_1 wife_line

rename sm630a h_milk
rename sm630b h_pulses
rename sm630c h_leafy
rename sm630d h_fruit
rename sm630e h_eggs
rename sm630f h_fish
rename sm630g h_meat
rename sm630h h_fried
rename sm630i h_aerated

merge m:1 v000 v001 v002 wife_line using `wives', ///
    keep(master match) gen(_merge_wife)

gen byte wife_matched = _merge_wife==3

gen byte couple_base = ///
    married_one_wife==1 ///
    & wife_in_household==1 ///
    & wife_matched==1

gen double couple_weight = smweight/1000000 ///
    if smsmod==1 & smweight>0 & smweight<.

gen byte pregnant_couple = ///
    couple_base==1 ///
    & v213==1 ///
    & smsmod==1 ///
    & couple_weight>0 & couple_weight<. ///
    & !missing(mv021,mv022)

********************************************************************************
* 4. LINKAGE AUDIT
********************************************************************************

display _newline
display as result "============================================================"
display as result "INDIA NFHS-5: PREGNANT COUPLES, DAILY OR WEEKLY CONSUMPTION"
display as result "============================================================"

quietly count
local n_men=r(N)

quietly count if mv501==1
local n_married=r(N)

quietly count if married_one_wife==1
local n_onewife=r(N)

quietly count if married_one_wife==1 & wife_in_household==1
local n_wife_home=r(N)

quietly count if couple_base==1
local n_matched=r(N)

quietly count if pregnant_couple==1
local n_preg_couples=r(N)

display as text "All interviewed men:                    `n_men'"
display as text "Currently married men:                  `n_married'"
display as text "Currently married, exactly one wife:    `n_onewife'"
display as text "Wife listed in household:               `n_wife_home'"
display as text "Successfully linked couples:            `n_matched'"
display as result "Pregnant linked couples in state module: `n_preg_couples'"

********************************************************************************
* 5. CLEAN VARIABLES AND DEFINE DAILY-OR-WEEKLY CONSUMPTION
********************************************************************************

local foods milk pulses leafy fruit eggs fish meat fried aerated

foreach food of local foods {

    replace h_`food'=. if !inrange(h_`food',0,3)
    replace w_`food'=. if !inrange(w_`food',0,3)

    gen byte hfreq_`food' = ///
        inlist(h_`food',1,2) if !missing(h_`food')

    gen byte wfreq_`food' = ///
        inlist(w_`food',1,2) if !missing(w_`food')

    gen double gap_`food' = ///
        hfreq_`food'-wfreq_`food' ///
        if !missing(hfreq_`food',wfreq_`food')

    gen byte both_`food' = ///
        hfreq_`food'==1 & wfreq_`food'==1 ///
        if !missing(hfreq_`food',wfreq_`food')

    gen byte husbandonly_`food' = ///
        hfreq_`food'==1 & wfreq_`food'==0 ///
        if !missing(hfreq_`food',wfreq_`food')

    gen byte wifeonly_`food' = ///
        hfreq_`food'==0 & wfreq_`food'==1 ///
        if !missing(hfreq_`food',wfreq_`food')

    gen byte neither_`food' = ///
        hfreq_`food'==0 & wfreq_`food'==0 ///
        if !missing(hfreq_`food',wfreq_`food')
}

********************************************************************************
* 6. DAILY-OR-WEEKLY COMBINED SCORES
********************************************************************************

* Number of nutritious foods consumed daily or weekly:
* milk, pulses, leafy vegetables, fruit, eggs, fish, meat.
egen h_nutritious_freq = rowtotal( ///
    hfreq_milk hfreq_pulses hfreq_leafy hfreq_fruit ///
    hfreq_eggs hfreq_fish hfreq_meat), missing

egen w_nutritious_freq = rowtotal( ///
    wfreq_milk wfreq_pulses wfreq_leafy wfreq_fruit ///
    wfreq_eggs wfreq_fish wfreq_meat), missing

egen h_nutritious_nonmiss = rownonmiss( ///
    hfreq_milk hfreq_pulses hfreq_leafy hfreq_fruit ///
    hfreq_eggs hfreq_fish hfreq_meat)

egen w_nutritious_nonmiss = rownonmiss( ///
    wfreq_milk wfreq_pulses wfreq_leafy wfreq_fruit ///
    wfreq_eggs wfreq_fish wfreq_meat)

replace h_nutritious_freq=. if h_nutritious_nonmiss<7
replace w_nutritious_freq=. if w_nutritious_nonmiss<7

gen double gap_nutritious_freq = ///
    h_nutritious_freq-w_nutritious_freq ///
    if !missing(h_nutritious_freq,w_nutritious_freq)

* Number of animal-source foods consumed daily or weekly:
* milk, eggs, fish, meat.
egen h_animal_freq = rowtotal( ///
    hfreq_milk hfreq_eggs hfreq_fish hfreq_meat), missing

egen w_animal_freq = rowtotal( ///
    wfreq_milk wfreq_eggs wfreq_fish wfreq_meat), missing

egen h_animal_nonmiss = rownonmiss( ///
    hfreq_milk hfreq_eggs hfreq_fish hfreq_meat)

egen w_animal_nonmiss = rownonmiss( ///
    wfreq_milk wfreq_eggs wfreq_fish wfreq_meat)

replace h_animal_freq=. if h_animal_nonmiss<4
replace w_animal_freq=. if w_animal_nonmiss<4

gen double gap_animal_freq = ///
    h_animal_freq-w_animal_freq ///
    if !missing(h_animal_freq,w_animal_freq)

* Number of unhealthy items consumed daily or weekly:
* fried food and aerated drinks.
egen h_unhealthy_freq = rowtotal( ///
    hfreq_fried hfreq_aerated), missing

egen w_unhealthy_freq = rowtotal( ///
    wfreq_fried wfreq_aerated), missing

egen h_unhealthy_nonmiss = rownonmiss( ///
    hfreq_fried hfreq_aerated)

egen w_unhealthy_nonmiss = rownonmiss( ///
    wfreq_fried wfreq_aerated)

replace h_unhealthy_freq=. if h_unhealthy_nonmiss<2
replace w_unhealthy_freq=. if w_unhealthy_nonmiss<2

gen double gap_unhealthy_freq = ///
    h_unhealthy_freq-w_unhealthy_freq ///
    if !missing(h_unhealthy_freq,w_unhealthy_freq)

********************************************************************************
* 7. SURVEY SETUP
********************************************************************************

svyset mv021 [pw=couple_weight], ///
    strata(mv022) ///
    vce(linearized) ///
    singleunit(centered)

********************************************************************************
* 8. SIMPLE INDIVIDUAL FOOD RESULTS
********************************************************************************

display _newline
display as result "============================================================"
display as result "DAILY OR WEEKLY CONSUMPTION: INDIVIDUAL FOOD GAPS"
display as result "Gap = husband minus wife, percentage points"
display as result "============================================================"

foreach food of local foods {

    gen byte subpop_`food' = ///
        pregnant_couple==1 ///
        & !missing(hfreq_`food',wfreq_`food')

    quietly count if subpop_`food'==1
    local N=r(N)

    quietly svy, subpop(subpop_`food'): mean ///
        wfreq_`food' hfreq_`food' gap_`food'

    matrix T=r(table)

    local wife    = 100*T[1,1]
    local husband = 100*T[1,2]
    local gap     = 100*T[1,3]
    local gap_ll  = 100*T[5,3]
    local gap_ul  = 100*T[6,3]

    display as result upper("`food'") "   N=`N'"
    display as text ///
        "  Wife daily/weekly: " %5.1f `wife' "%" ///
        "   Husband daily/weekly: " %5.1f `husband' "%" ///
        "   Gap: " %5.1f `gap' ///
        " pp [" %5.1f `gap_ll' ", " %5.1f `gap_ul' "]"

    quietly svy, subpop(subpop_`food'): mean ///
        husbandonly_`food' wifeonly_`food' both_`food' neither_`food'

    matrix P=r(table)

    local honly   = 100*P[1,1]
    local wonly   = 100*P[1,2]
    local both    = 100*P[1,3]
    local neither = 100*P[1,4]

    display as text ///
        "  Wife only: " %5.1f `wonly' "%" ///
        "   Husband only: " %5.1f `honly' "%" ///
        "   Both: " %5.1f `both' "%" ///
        "   Neither: " %5.1f `neither' "%"
}

********************************************************************************
* 9. SIMPLE COMBINED DAILY-SCORE RESULTS
********************************************************************************

gen byte subpop_combined = ///
    pregnant_couple==1 ///
    & !missing(h_nutritious_freq,w_nutritious_freq) ///
    & !missing(h_animal_freq,w_animal_freq) ///
    & !missing(h_unhealthy_freq,w_unhealthy_freq)

quietly count if subpop_combined==1
local N_combined=r(N)

display _newline
display as result "============================================================"
display as result "DAILY OR WEEKLY CONSUMPTION: COMBINED SCORES"
display as result "N = `N_combined'"
display as result "============================================================"

foreach outcome in nutritious_freq animal_freq unhealthy_freq {

    quietly svy, subpop(subpop_combined): mean ///
        w_`outcome' h_`outcome' gap_`outcome'

    matrix T=r(table)

    local wife    = T[1,1]
    local husband = T[1,2]
    local gap     = T[1,3]
    local gap_ll  = T[5,3]
    local gap_ul  = T[6,3]

    display _newline
    display as result upper("`outcome'")
    display as text "Wife mean:      " %6.3f `wife'
    display as text "Husband mean:   " %6.3f `husband'
    display as text "Husband-wife:   " %6.3f `gap' ///
        "  [" %6.3f `gap_ll' ", " %6.3f `gap_ul' "]"
}

display _newline
display as result "Completed daily-or-weekly consumption comparison."
********************************************************************************
