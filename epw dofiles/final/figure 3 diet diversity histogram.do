********************************************************************************
* india_nfhs5_pregnant_couple_diet_overlay_histograms_eggs_fish_meat_COMMONSAMPLE.do
*
* PURPOSE
*   Create overlaid, survey-weighted frequency-distribution bar charts for
*   husbands and currently pregnant wives living together in India.
*
*   Foods:
*       - Eggs
*       - Fish
*       - Meat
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
* IMPORTANT SAMPLE CHANGE
*   The SAME analytic sample is used for eggs, fish, and meat.
*   Couples must have valid consumption-frequency responses for BOTH spouses
*   for ALL THREE foods.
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
*   - valid husband and wife responses for eggs, fish, and meat
*
* SURVEY DESIGN
*   Weight:  smweight
*   PSU:     mv021
*   Strata:  mv022
*
* OUTPUTS
*   Data:
*       india_nfhs5_pregnant_couple_diet_overlay_plotdata_eggs_fish_meat.dta
*       india_nfhs5_pregnant_couple_diet_overlay_plotdata_eggs_fish_meat.csv
*
*   Individual graphs:
*       diet_overlay_eggs.gph / .png
*       diet_overlay_fish.gph / .png
*       diet_overlay_meat.gph / .png
*
*   Combined figure:
*       diet_overlay_eggs_fish_meat.gph
*       diet_overlay_eggs_fish_meat.png
*       diet_overlay_eggs_fish_meat.pdf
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
    s731e s731f s731g

rename v003 wife_line
rename v135 wife_usual_resident

rename s731e wraw_eggs
rename s731f wraw_fish
rename s731g wraw_meat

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
    sm630e sm630f sm630g

gen byte married_one_wife = mv501==1 & mv035==1
gen byte wife_listed_in_hh = mv034_1>0 & mv034_1<.
gen byte husband_usual_resident = mv135==1

rename mv000 v000
rename mv001 v001
rename mv002 v002
rename mv034_1 wife_line

rename sm630e hraw_eggs
rename sm630f hraw_fish
rename sm630g hraw_meat

merge m:1 v000 v001 v002 wife_line using `wives', ///
    keep(master match) gen(_merge_wife)

gen byte wife_matched = _merge_wife==3
gen byte wife_usual_resident2 = wife_usual_resident==1 if wife_matched==1

********************************************************************************
* 3. BASE ANALYTIC SAMPLE
********************************************************************************


* use men's weight to represent the couple (since men are the bottleneck for the sample)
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
local N_base = r(N)

display _newline
display as result "============================================================"
display as result "BASE LINKED PREGNANT-COUPLE SAMPLE"
display as result "============================================================"
display as result ///
    "Pregnant resident linked couples before food missingness: " ///
    %9.0fc `N_base'

********************************************************************************
* 4. RECODE FOOD FREQUENCIES
*
* Original coding:
*   0 Never
*   1 Daily
*   2 Weekly
*   3 Occasionally
*
* Recode used for figures:
*   0 Never
*   1 Occasionally
*   2 Weekly
*   3 Daily
********************************************************************************

local foods eggs fish meat

foreach food of local foods {

    * Invalid values -> missing
    replace hraw_`food' = . if !inrange(hraw_`food',0,3)
    replace wraw_`food' = . if !inrange(wraw_`food',0,3)

    * Husband
    gen byte hfreq_`food' = .
    replace hfreq_`food' = 0 if hraw_`food'==0
    replace hfreq_`food' = 1 if hraw_`food'==3
    replace hfreq_`food' = 2 if hraw_`food'==2
    replace hfreq_`food' = 3 if hraw_`food'==1

    * Wife
    gen byte wfreq_`food' = .
    replace wfreq_`food' = 0 if wraw_`food'==0
    replace wfreq_`food' = 1 if wraw_`food'==3
    replace wfreq_`food' = 2 if wraw_`food'==2
    replace wfreq_`food' = 3 if wraw_`food'==1
}

********************************************************************************
* 5. COMMON ANALYTIC SAMPLE FOR ALL THREE FOODS
********************************************************************************

gen byte diet_sample = ///
    pregnant_resident_couple==1 ///
    & !missing( ///
        hfreq_eggs, wfreq_eggs, ///
        hfreq_fish, wfreq_fish, ///
        hfreq_meat, wfreq_meat)

quietly count if diet_sample==1
local diet_N = r(N)

local dropped = `N_base' - `diet_N'
local dropped_pct = 100*`dropped'/`N_base'

display as result ///
    "Complete couples used for ALL THREE foods: " ///
    %9.0fc `diet_N'

display as text ///
    "Dropped because at least one of the six food responses was missing: " ///
    %9.0fc `dropped' ///
    " (" %5.2f `dropped_pct' "%)"

********************************************************************************
* 6. CREATE CATEGORY INDICATORS
********************************************************************************

foreach food of local foods {

    forvalues k=0/3 {

        gen byte hcat`k'_`food' = ///
            hfreq_`food'==`k' if !missing(hfreq_`food')

        gen byte wcat`k'_`food' = ///
            wfreq_`food'==`k' if !missing(wfreq_`food')
    }
}

********************************************************************************
* 7. SURVEY SETUP
********************************************************************************

svyset mv021 [pw=couple_weight], ///
    strata(mv022) ///
    vce(linearized) ///
    singleunit(centered)

********************************************************************************
* 8. CALCULATE SURVEY-WEIGHTED DISTRIBUTIONS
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

    quietly svy, subpop(diet_sample): mean ///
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
            (`diet_N')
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

order food freq_level women_percent men_percent n_couples
sort food freq_level

save ///
    "$outdir/india_nfhs5_pregnant_couple_diet_overlay_plotdata_eggs_fish_meat.dta", ///
    replace

export delimited using ///
    "$outdir/india_nfhs5_pregnant_couple_diet_overlay_plotdata_eggs_fish_meat.csv", ///
    replace

********************************************************************************
* 9. CREATE ONE OVERLAID BAR CHART PER FOOD
*
* Exact same x positions for men and women.
* %55 opacity allows overlap to remain visible.
********************************************************************************

local graphnames ""

foreach food of local foods {

    local foodtitle "`food'"
    if "`food'"=="eggs" local foodtitle "Eggs"
    if "`food'"=="fish" local foodtitle "Fish"
    if "`food'"=="meat" local foodtitle "Meat"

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

        graph save ///
            "$outdir/diet_overlay_`food'.gph", ///
            replace

        graph export ///
            "$outdir/diet_overlay_`food'.png", ///
            width(1800) replace

    restore

    local graphnames "`graphnames' g_`food'"
}

********************************************************************************
* 10. COMBINE EGGS, FISH, AND MEAT
********************************************************************************

* grc1leg is a user-written command. Install once if needed.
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
    ysize(4.2) ///
    legendfrom(g_eggs) ///
    position(6) ///
    ring(1) ///
    title( ///
        "Food-consumption frequency among pregnant women and husbands", ///
        size(medsmall)) ///
    note( ///
        "Sample: `diet_N' linked couples in which the wife is pregnant, both spouses are usual household residents, and both report consumption frequency for eggs, fish, and meat.", ///
        size(vsmall)) ///
    graphregion(margin(small)) ///
    name(diet_overlay_eggs_fish_meat, replace)

graph save ///
    "$outdir/diet_overlay_eggs_fish_meat.gph", ///
    replace

graph export ///
    "$outdir/diet_overlay_eggs_fish_meat.png", ///
    width(3600) replace

graph export ///
    "$outdir/diet_overlay_eggs_fish_meat.pdf", ///
    replace

********************************************************************************
* 11. FINAL DIAGNOSTICS
********************************************************************************

display _newline
display as result "============================================================"
display as result "OVERLAID EGGS / FISH / MEAT FIGURES CREATED"
display as result "============================================================"
display as text "Common analytic sample N = " %9.0fc `diet_N'
display as text "$outdir/diet_overlay_eggs_fish_meat.png"
display as text "$outdir/diet_overlay_eggs_fish_meat.pdf"
display as text "$outdir/diet_overlay_eggs_fish_meat.gph"

********************************************************************************
* END
********************************************************************************
