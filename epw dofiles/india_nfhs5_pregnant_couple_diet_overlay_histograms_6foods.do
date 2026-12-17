********************************************************************************
* india_nfhs5_pregnant_couple_diet_overlay_histograms.do
*
* PURPOSE
*   Create overlaid, survey-weighted frequency-distribution bar charts for
*   husbands and currently pregnant wives living together in India.
*
*   X axis:
*       Never
*       Occasionally
*       Weekly
*       Daily
*
*   Y axis:
*       Percent of husbands / wives reporting each frequency
*
*   Men's and women's bars occupy the SAME x positions and are translucent,
*   so overlap is visible and differences in the distributions are easy to see.
*
* SAMPLE
*   - man currently married
*   - exactly one wife
*   - wife listed in the same household
*   - exact wife match in women's IR
*   - both spouses usual household residents (mv135==1 and v135==1)
*   - wife currently pregnant
*   - men's state-module sample (smsmod==1)
*   - valid smweight, PSU, and strata
*
* SURVEY DESIGN
*   Weight:  smweight
*   PSU:     mv021
*   Strata:  mv022
*
* OUTPUTS
*   Individual graphs:
*       diet_overlay_milk.png
*       ...
*       diet_overlay_aerated.png
*
*   Combined 2-row figure (3 panels per row):
*       diet_overlay_all_foods.png
*       diet_overlay_all_foods.pdf
*       diet_overlay_all_foods.gph
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 0. FILE PATHS
********************************************************************************

global mr ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5mr/IAMR7EFL.DTA"

global ir ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA"

global outdir ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

capture mkdir "$outdir"

********************************************************************************
* 1. PREPARE WOMEN'S FILE
********************************************************************************

use "$ir", clear

keep ///
    v000 v001 v002 v003 v135 v213 ///
    s731a s731b s731c s731d s731e ///
    s731f s731g s731h s731i

rename v003 wife_line
rename v135 wife_usual_resident

rename s731a wraw_milk
rename s731b wraw_pulses
rename s731c wraw_leafy
rename s731d wraw_fruit
rename s731e wraw_eggs
rename s731f wraw_fish
rename s731g wraw_meat
rename s731h wraw_fried
rename s731i wraw_aerated

isid v000 v001 v002 wife_line

tempfile wives
save `wives', replace

********************************************************************************
* 2. PREPARE MEN'S FILE AND LINK WIFE
********************************************************************************

use "$mr", clear

keep ///
    mv000 mv001 mv002 mv034_1 mv035 mv501 mv135 ///
    mv021 mv022 smsmod smweight ///
    sm630a sm630b sm630c sm630d sm630e ///
    sm630f sm630g sm630h sm630i

gen byte married_one_wife = mv501==1 & mv035==1
gen byte wife_listed_in_hh = mv034_1>0 & mv034_1<.
gen byte husband_usual_resident = mv135==1

rename mv000 v000
rename mv001 v001
rename mv002 v002
rename mv034_1 wife_line

rename sm630a hraw_milk
rename sm630b hraw_pulses
rename sm630c hraw_leafy
rename sm630d hraw_fruit
rename sm630e hraw_eggs
rename sm630f hraw_fish
rename sm630g hraw_meat
rename sm630h hraw_fried
rename sm630i hraw_aerated

merge m:1 v000 v001 v002 wife_line using `wives', ///
    keep(master match) gen(_merge_wife)

gen byte wife_matched = _merge_wife==3
gen byte wife_usual_resident2 = wife_usual_resident==1 if wife_matched==1

********************************************************************************
* 3. ANALYTIC SAMPLE
********************************************************************************

gen double couple_weight = smweight/1000000 ///
    if smsmod==1 & smweight>0 & smweight<.

gen byte couple_linked = ///
    married_one_wife==1 ///
    & wife_listed_in_hh==1 ///
    & wife_matched==1

gen byte pregnant_resident_couple = ///
    couple_linked==1 ///
    & husband_usual_resident==1 ///
    & wife_usual_resident2==1 ///
    & v213==1 ///
    & smsmod==1 ///
    & couple_weight>0 & couple_weight<. ///
    & !missing(mv021,mv022)

quietly count if pregnant_resident_couple==1
display as result ///
    "Pregnant resident linked couples before food-specific missingness: " ///
    %9.0fc r(N)

********************************************************************************
* 4. RECODE FOOD FREQUENCIES TO MONOTONIC SCALE
*
* Original:
*   0 Never
*   1 Daily
*   2 Weekly
*   3 Occasionally
*
* Recode:
*   0 Never
*   1 Occasionally
*   2 Weekly
*   3 Daily
********************************************************************************

local foods milk eggs fish meat fruit pulses

foreach food of local foods {

    replace hraw_`food' = . if !inrange(hraw_`food',0,3)
    replace wraw_`food' = . if !inrange(wraw_`food',0,3)

    gen byte hfreq_`food' = .
    replace hfreq_`food' = 0 if hraw_`food'==0
    replace hfreq_`food' = 1 if hraw_`food'==3
    replace hfreq_`food' = 2 if hraw_`food'==2
    replace hfreq_`food' = 3 if hraw_`food'==1

    gen byte wfreq_`food' = .
    replace wfreq_`food' = 0 if wraw_`food'==0
    replace wfreq_`food' = 1 if wraw_`food'==3
    replace wfreq_`food' = 2 if wraw_`food'==2
    replace wfreq_`food' = 3 if wraw_`food'==1

    gen byte subpop_`food' = ///
        pregnant_resident_couple==1 ///
        & !missing(hfreq_`food',wfreq_`food')

    forvalues k=0/3 {
        gen byte hcat`k'_`food' = ///
            hfreq_`food'==`k' if !missing(hfreq_`food')

        gen byte wcat`k'_`food' = ///
            wfreq_`food'==`k' if !missing(wfreq_`food')
    }
}

********************************************************************************
* 5. SURVEY SETUP
********************************************************************************

svyset mv021 [pw=couple_weight], ///
    strata(mv022) ///
    vce(linearized) ///
    singleunit(centered)

********************************************************************************
* 6. CALCULATE SURVEY-WEIGHTED DISTRIBUTIONS
********************************************************************************

tempname posth
tempfile plotdata

postfile `posth' ///
    str20 food ///
    byte freq_level ///
    double women_percent ///
    double men_percent ///
    long n_couples ///
    using `plotdata', replace

foreach food of local foods {

    quietly count if subpop_`food'==1
    local N = r(N)

    quietly svy, subpop(subpop_`food'): mean ///
        wcat0_`food' wcat1_`food' wcat2_`food' wcat3_`food' ///
        hcat0_`food' hcat1_`food' hcat2_`food' hcat3_`food'

    matrix T = r(table)

    forvalues k=0/3 {

        local wcol = `k' + 1
        local hcol = `k' + 5

        local wpct = 100*T[1,`wcol']
        local hpct = 100*T[1,`hcol']

        post `posth' ///
            ("`food'") ///
            (`k') ///
            (`wpct') ///
            (`hpct') ///
            (`N')
    }
}

postclose `posth'

use `plotdata', clear

label define freqlab ///
    0 "Never" ///
    1 "Occasionally" ///
    2 "Weekly" ///
    3 "Daily"

label values freq_level freqlab

save ///
    "$outdir/india_nfhs5_pregnant_couple_diet_overlay_plotdata.dta", ///
    replace

export delimited using ///
    "$outdir/india_nfhs5_pregnant_couple_diet_overlay_plotdata.csv", ///
    replace

********************************************************************************
* 7. CREATE ONE OVERLAID BAR CHART PER FOOD
*
* Exact same x positions for men and women.
* %55 opacity lets the overlap show.
********************************************************************************

local graphnames ""

foreach food of local foods {

    local foodtitle "`food'"
    if "`food'"=="milk"    local foodtitle "Milk"
    if "`food'"=="pulses"  local foodtitle "Pulses"
    if "`food'"=="leafy"   local foodtitle "Leafy vegetables"
    if "`food'"=="fruit"   local foodtitle "Fruit"
    if "`food'"=="eggs"    local foodtitle "Eggs"
    if "`food'"=="fish"    local foodtitle "Fish"
    if "`food'"=="meat"    local foodtitle "Meat"

    preserve

        keep if food=="`food'"

        quietly summarize women_percent
        local ymax_w = r(max)

        quietly summarize men_percent
        local ymax_m = r(max)

        local ymax = max(`ymax_w',`ymax_m')
        local ymax = ceil((`ymax'+5)/10)*10
        if `ymax'<40 local ymax = 40
        if `ymax'>100 local ymax = 100

        twoway ///
            (bar women_percent freq_level, ///
                barwidth(.72) ///
                color(maroon%55) ///
                lcolor(maroon%75)) ///
            (bar men_percent freq_level, ///
                barwidth(.72) ///
                color(navy%55) ///
                lcolor(navy%75)), ///
            xlabel( ///
                0 "Never" ///
                1 "Occasionally" ///
                2 "Weekly" ///
                3 "Daily", ///
                angle(35) ///
                labsize(small) ///
                noticks) ///
            xscale(range(-0.55 3.55)) ///
            ylabel(0(10)`ymax', ///
                angle(horizontal) ///
                labsize(small) ///
                nogrid) ///
            yscale(range(0 `ymax')) ///
            xtitle("") ///
            ytitle("Percent") ///
            title("`foodtitle'", size(medsmall)) ///
            legend( ///
                order(1 "Women" 2 "Men") ///
                rows(1) ///
                size(small) ///
                region(lcolor(none))) ///
            graphregion(margin(small)) ///
            plotregion(margin(small)) ///
            name(g_`food', replace)

        graph export ///
            "$outdir/diet_overlay_`food'.png", ///
            width(1800) replace

    restore

    local graphnames "`graphnames' g_`food'"
}

********************************************************************************
* 8. COMBINE SIX FOODS
********************************************************************************

* grc1leg is a user-written command. Install once if needed:
capture which grc1leg
if _rc {
    display as text "Installing grc1leg from SSC..."
    ssc install grc1leg
}

grc1leg ///
    `graphnames', ///
    cols(3) ///
    ycommon ///
    imargin(small) ///
    xsize(10.5) ///
    ysize(7.0) ///
    legendfrom(g_milk) ///
    position(6) ///
    ring(1) ///
    title( ///
        "Food-consumption frequency among pregnant women and husbands", ///
        size(medsmall)) ///
    note( ///
        "Sample restricted to linked couples in which both spouses are usual household residents.", ///
        size(vsmall)) ///
    graphregion(margin(small)) ///
    name(diet_overlay_all_foods, replace)

graph save ///
    "$outdir/diet_overlay_all_foods.gph", ///
    replace

graph export ///
    "$outdir/diet_overlay_all_foods.png", ///
    width(3600) replace

graph export ///
    "$outdir/diet_overlay_all_foods.pdf", ///
    replace

display _newline
display as result "============================================================"
display as result "OVERLAID DIET FREQUENCY FIGURES CREATED"
display as result "============================================================"
display as text "$outdir/diet_overlay_all_foods.png"
display as text "$outdir/diet_overlay_all_foods.pdf"
display as text "$outdir/diet_overlay_all_foods.gph"
********************************************************************************
