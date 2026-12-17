
********************************************************************************
* FIGURE 3: PREPREGNANCY UNDERWEIGHT AMONG WOMEN VS HUSBANDS
*            BY REGION OF INDIA
*
* India NFHS-5, 2019-21
*
* UPDATED TO MATCH THE CURRENT COUNTRY ANALYSIS:
*
* WOMEN:
*   - currently pregnant = v213==1
*   - no >=3 month gestation restriction
*   - BMI = v445/100; underweight = BMI <18.5
*   - reweighting variables:
*         agebin2 + parity_bs + rural + less_edu + inunion + c_user
*   - region is also included in the matching cell so women are reweighted
*     only to pregnant women within the same geographic group
*   - original-sample point estimates
*   - 1,000 PSU-within-strata bootstrap replications
*   - percentile 95% CIs
*
* HUSBANDS:
*   - husbands of currently pregnant women linked with v034/hvidx
*   - BMI = hb40/100; underweight = BMI <18.5
*   - weight = shmweight
*   - PSU = hv021
*   - strata = hv022
*   - svy, subpop(): mean
*
* REGIONAL GROUPS:
*   1 Central
*   2 East
*   3 West
*   4 North
*   5 South
*   6 Northeast
*   7 Uttar Pradesh
*   8 Bihar
*
* FIGURE STYLE:
*   Same paired-dot + CI format as the updated country Figure 1.
*   Sample sizes are saved in the results file but not displayed on the graph.
********************************************************************************

clear all
set more off
version 17
set maxvar 32767

********************************************************************************
* 0. PATHS / SETTINGS
********************************************************************************

global nfhs5ir ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA"

global nfhs5hmr ///
"/Users/sidhpandit/Desktop/data/nfhs/nfhs5pr/IAPR7EFL.DTA"

global out ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

local B = 1000
local seed0 = 839271

capture mkdir "$out"


********************************************************************************
* 1. HELPER: DEFINE THE 8 GEOGRAPHIC GROUPS
********************************************************************************

capture program drop make_geo
program define make_geo

    capture drop geo_id geo_name

    gen byte geo_id = .

    replace geo_id = 1 if inlist(state_id,22,23)
    replace geo_id = 2 if inlist(state_id,19,20,21)
    replace geo_id = 3 if inlist(state_id,24,27,30)
    replace geo_id = 4 if inlist(state_id,1,2,3,5,6,8)
    replace geo_id = 5 if inlist(state_id,28,29,32,33,36)
    replace geo_id = 6 if inlist(state_id,11,12,13,14,15,16,17,18)
    replace geo_id = 7 if state_id==9
    replace geo_id = 8 if state_id==10

    gen str20 geo_name = ""

    replace geo_name = "Central"       if geo_id==1
    replace geo_name = "East"          if geo_id==2
    replace geo_name = "West"          if geo_id==3
    replace geo_name = "North"         if geo_id==4
    replace geo_name = "South"         if geo_id==5
    replace geo_name = "Northeast"     if geo_id==6
    replace geo_name = "Uttar Pradesh" if geo_id==7
    replace geo_name = "Bihar"         if geo_id==8

end


********************************************************************************
* 2. HELPER: REBUILD CURRENT REWEIGHTING CELLS
********************************************************************************

capture program drop pp_reweight_regions
program define pp_reweight_regions

    capture drop ///
        n_nonmissing complete bin ///
        pregweight nonpregweight ///
        transferpreg transfernonpreg ///
        supported reweightingfxn

    * Same current complete-case definition as the country analysis.
    egen byte n_nonmissing = rownonmiss( ///
        bmi agebin2 parity_bs rural less_edu inunion c_user)

    gen byte complete = n_nonmissing==7

    * Region is inside the matching cell.
    egen long bin = group( ///
        geo_id agebin2 parity_bs rural less_edu inunion c_user) ///
        if complete

    egen double pregweight = total(v005) ///
        if preg==1 & complete, by(bin)

    egen double nonpregweight = total(v005) ///
        if preg==0 & complete, by(bin)

    egen double transferpreg = mean(pregweight), by(bin)
    egen double transfernonpreg = mean(nonpregweight), by(bin)

    gen byte supported = ///
        complete ///
        & transferpreg>0 ///
        & transfernonpreg>0 ///
        & !missing(transferpreg,transfernonpreg)

    gen double reweightingfxn = ///
        v005*transferpreg/transfernonpreg ///
        if preg==0 & supported

end


********************************************************************************
* 3. CLEAN WOMEN'S NFHS-5 FILE
********************************************************************************

use ///
    v000 v001 v002 v005 ///
    v008 v012 v024 v025 v106 v201 v213 v214 v445 ///
    v501 v312 v313 vcal_1 b3_01 ///
    using "$nfhs5ir", clear

keep if inrange(v012,15,49)

rename v024 state_id

********************************************************************************
* 3A. INDIA BOOTSTRAP DESIGN
*
* Build on the full India file BEFORE dropping excluded states, matching the
* national India bootstrap setup.
********************************************************************************

egen long strata = group(v000 state_id v025)

* Same India-specific correction used in the current national bootstrap.
replace strata = 7 if strata==8

egen long psu = group(v000 v001 state_id v025)

make_geo

* Keep only the eight requested geographic groups.
keep if !missing(geo_id)


********************************************************************************
* 3B. PREGNANCY
********************************************************************************

gen byte preg = .

replace preg = 0 if v213==0
replace preg = 1 if v213==1

keep if inlist(preg,0,1)


********************************************************************************
* 3C. BMI / UNDERWEIGHT
********************************************************************************

gen double bmi = v445/100 ///
    if !missing(v445) & !inlist(v445,9998,9999)

replace bmi = . if bmi<10 | bmi>70

gen byte underweight = ///
    bmi<18.5 if !missing(bmi)


********************************************************************************
* 3D. AGE
********************************************************************************

gen byte agebin2 = .

replace agebin2 = 1 if inrange(v012,15,19)
replace agebin2 = 2 if inrange(v012,20,24)
replace agebin2 = 3 if inrange(v012,25,29)
replace agebin2 = 4 if inrange(v012,30,34)
replace agebin2 = 5 if inrange(v012,35,49)


********************************************************************************
* 3E. RURAL RESIDENCE
********************************************************************************

gen byte rural = .

replace rural = 0 if v025==1
replace rural = 1 if v025==2


********************************************************************************
* 3F. EDUCATION
********************************************************************************

gen byte less_edu = .

replace less_edu = 1 if inlist(v106,0,1)
replace less_edu = 0 if inlist(v106,2,3)


********************************************************************************
* 3G. MARRIED / IN UNION
********************************************************************************

gen byte inunion = .

replace inunion = 1 if inlist(v501,1,2)
replace inunion = 0 if !missing(v501) & !inlist(v501,1,2)


********************************************************************************
* 3H. PARITY + BIRTH SPACING
********************************************************************************

gen byte parity = .

replace parity = 1 if v201==0
replace parity = 2 if v201==1
replace parity = 3 if v201==2
replace parity = 4 if v201>=3 & !missing(v201)

gen double birth_space = .

* Nonpregnant women: months from last birth to interview.
replace birth_space = (v008-b3_01)+9 ///
    if preg==0 & !missing(v008,b3_01)

* Pregnant women: approximate months from last birth to conception.
replace birth_space = (v008-b3_01)+(9-v214) ///
    if preg==1 & !missing(v008,b3_01,v214)

gen byte bs = .

replace bs = 1 if birth_space<24 & !missing(birth_space)
replace bs = 2 if inrange(birth_space,24,36)
replace bs = 3 if birth_space>36 & !missing(birth_space)

gen byte parity_bs = .

* Parity 0.
replace parity_bs = 1 if parity==1

* Parity 1 / 2 / 3+ crossed with birth spacing.
local category = 2

foreach p of numlist 2/4 {
    foreach b of numlist 1/3 {

        replace parity_bs = `category' ///
            if parity==`p' & bs==`b'

        local category = `category' + 1
    }
}


********************************************************************************
* 3I. MODERN CONTRACEPTIVE USE
*
* Nonpregnant women: current contraceptive use.
* Pregnant women: contraceptive use in the month before conception.
********************************************************************************

gen byte c_user = .

gen byte modernmethod = .

replace modernmethod = (v313==3) ///
    if preg==0 & !missing(v313)

gen double precon_pos = ///
    indexnot(trim(vcal_1),"P") ///
    if preg==1 & trim(vcal_1)!=""

gen str1 precon_code = ///
    substr(trim(vcal_1),precon_pos,1) ///
    if preg==1 & precon_pos>0 & !missing(precon_pos)

replace modernmethod = 0 ///
    if preg==1 & precon_code!="" & precon_code!="?"

replace modernmethod = 1 ///
    if preg==1 & ///
    inlist(precon_code,"1","2","3","4","5","6","7")

replace modernmethod = 1 ///
    if preg==1 & ///
    inlist(precon_code,"N","L","C","F","E","S","M")

gen byte female_ster = .
gen byte male_ster   = .
gen byte sterilized  = .

replace female_ster = (v312==6) ///
    if preg==0 & !missing(v312)

replace male_ster = (v312==7) ///
    if preg==0 & !missing(v312)

replace female_ster = (precon_code=="6") ///
    if preg==1 & precon_code!=""

replace male_ster = (precon_code=="7") ///
    if preg==1 & precon_code!=""

replace sterilized = 1 ///
    if female_ster==1 | male_ster==1

replace sterilized = 0 ///
    if female_ster==0 & male_ster==0

replace c_user = 1 ///
    if sterilized==1 | modernmethod==1

replace c_user = 0 ///
    if modernmethod==0 & ///
    (sterilized==0 | missing(sterilized))

* Current cross-country rule: if >10% is missing, disable this matching variable.
quietly count
local n_all = r(N)

quietly count if missing(c_user)
local n_cmiss = r(N)

local pct_cmiss = 100*`n_cmiss'/`n_all'

if `pct_cmiss'>10 {
    replace c_user = 0
    display as text ///
        "c_user missing for >10%; set c_user=0 for all observations."
}

keep ///
    geo_id geo_name preg bmi underweight ///
    agebin2 parity_bs rural less_edu inunion c_user ///
    v005 psu strata

compress

tempfile women_clean
save `women_clean', replace


********************************************************************************
* 4. ORIGINAL-SAMPLE WOMEN'S REGIONAL ESTIMATES
********************************************************************************

use `women_clean', clear

quietly pp_reweight_regions

tempname wpointpost
tempfile women_points

postfile `wpointpost' ///
    byte geo_id ///
    str20 geography ///
    double women_pct ///
    long women_n_preg ///
    long women_n_nonpreg ///
    long women_n_preg_dropped ///
    double women_pct_preg_dropped ///
    using `women_points', replace

forvalues g=1/8 {

    quietly levelsof geo_name if geo_id==`g', local(gname)
    local gname : subinstr local gname `"""' "", all

    * Point estimate.
    quietly summarize underweight [aw=reweightingfxn] ///
        if geo_id==`g' & preg==0 & supported

    local point = .
    if r(N)>0 {
        local point = 100*r(mean)
    }

    * Complete pregnant denominator, matching current country diagnostics.
    quietly count ///
        if geo_id==`g' & preg==1 & complete
    local np = r(N)

    quietly count ///
        if geo_id==`g' & preg==0 & complete
    local nnp = r(N)

    * Pregnant complete cases with no donor cell.
    quietly count ///
        if geo_id==`g' & preg==1 & complete & !supported
    local ndrop = r(N)

    local pdrop = .
    if `np'>0 {
        local pdrop = 100*`ndrop'/`np'
    }

    display as result ///
        "`gname': women = " %6.2f `point' ///
        "% | N pregnant complete = " `np' ///
        " | dropped = " %6.2f `pdrop' "%"

    post `wpointpost' ///
        (`g') ///
        ("`gname'") ///
        (`point') ///
        (`np') ///
        (`nnp') ///
        (`ndrop') ///
        (`pdrop')
}

postclose `wpointpost'


********************************************************************************
* 5. WOMEN'S 1,000-REPLICATION BOOTSTRAP
*
* One national PSU-within-stratum draw per iteration.
* Matching cells and all eight regional estimates are rebuilt each time.
********************************************************************************

tempname bootpost
tempfile women_boot

postfile `bootpost' ///
    int iteration ///
    byte geo_id ///
    double pp_underweight ///
    using `women_boot', replace

forvalues iteration=1/`B' {

    noisily display as text ///
        "India regions bootstrap `iteration' / `B'"

    use `women_clean', clear

    set seed `=`seed0'+`iteration''

    bsample, strata(strata) cluster(psu)

    quietly pp_reweight_regions

    forvalues g=1/8 {

        local boot_est = .

        capture quietly summarize underweight [aw=reweightingfxn] ///
            if geo_id==`g' & preg==0 & supported

        if _rc==0 & r(N)>0 {
            local boot_est = 100*r(mean)
        }

        post `bootpost' ///
            (`iteration') ///
            (`g') ///
            (`boot_est')
    }
}

postclose `bootpost'


********************************************************************************
* 6. WOMEN'S PERCENTILE 95% CIs
********************************************************************************

use `women_boot', clear

tempname cipost
tempfile women_ci

postfile `cipost' ///
    byte geo_id ///
    double women_ci_low ///
    double women_ci_high ///
    int n_boot_success ///
    using `women_ci', replace

forvalues g=1/8 {

    quietly count ///
        if geo_id==`g' & !missing(pp_underweight)

    local nsuccess = r(N)

    local ll = .
    local ul = .

    if `nsuccess'>=2 {

        quietly centile pp_underweight ///
            if geo_id==`g' & !missing(pp_underweight), ///
            centile(2.5 97.5)

        local ll = r(c_1)
        local ul = r(c_2)
    }

    post `cipost' ///
        (`g') ///
        (`ll') ///
        (`ul') ///
        (`nsuccess')
}

postclose `cipost'

use `women_points', clear

merge 1:1 geo_id using `women_ci', ///
    assert(3) nogen

tempfile women_results
save `women_results', replace


********************************************************************************
* 7. BUILD UNIQUE HUSBAND KEYS FROM CURRENTLY PREGNANT WOMEN
********************************************************************************

use ///
    v000 v001 v002 v024 v034 v213 ///
    using "$nfhs5ir", clear

keep if v213==1
keep if v034>0 & v034<.

rename v024 state_id

make_geo

keep if !missing(geo_id)

keep ///
    v000 v001 v002 v034 ///
    geo_id geo_name

bysort v000 v001 v002 v034: ///
    keep if _n==1

gen byte husband_of_pregnant_woman = 1

tempfile husband_keys
save `husband_keys', replace


********************************************************************************
* 8. FULL MALE HMR SAMPLE
********************************************************************************

use "$nfhs5hmr", clear

foreach required in ///
    hv000 hv001 hv002 hvidx hv104 ///
    hb40 hv021 hv022 shmweight {

    capture confirm variable `required'

    if _rc {
        display as error ///
            "Required HMR variable `required' not found."
        exit 111
    }
}

keep if hv104==1

gen double husband_bmi = hb40/100 ///
    if !inlist(hb40,9996,9997,9998,9999) ///
    & hb40<.

replace husband_bmi = . ///
    if husband_bmi<10 | husband_bmi>70

gen byte husband_underweight = ///
    husband_bmi<18.5 ///
    if !missing(husband_bmi)

gen double husband_sample_weight = ///
    shmweight/1000000 ///
    if shmweight>0 & shmweight<.

rename hv000 v000
rename hv001 v001
rename hv002 v002
rename hvidx v034

isid v000 v001 v002 v034

merge 1:1 ///
    v000 v001 v002 v034 ///
    using `husband_keys', ///
    gen(_merge_husband)

replace husband_of_pregnant_woman = 0 ///
    if missing(husband_of_pregnant_woman)

gen byte husband_analysis = ///
    husband_of_pregnant_woman==1 ///
    & !missing(geo_id) ///
    & !missing(husband_underweight) ///
    & husband_sample_weight>0 ///
    & husband_sample_weight<. ///
    & !missing(hv021,hv022)

svyset hv021 [pw=husband_sample_weight], ///
    strata(hv022) ///
    vce(linearized) ///
    singleunit(centered)

tempfile husbands_clean
save `husbands_clean', replace


********************************************************************************
* 9. HUSBAND REGIONAL ESTIMATES
********************************************************************************

tempname hpost
tempfile husband_results

postfile `hpost' ///
    byte geo_id ///
    double husband_pct ///
    double husband_ci_low ///
    double husband_ci_high ///
    long husband_n ///
    using `husband_results', replace

forvalues g=1/8 {

    use `husbands_clean', clear

    gen byte sub = ///
        husband_analysis==1 & geo_id==`g'

    quietly count if sub==1
    local N = r(N)

    local mean = .
    local ll = .
    local ul = .

    capture quietly ///
        svy, subpop(sub): mean husband_underweight

    if _rc==0 {

        matrix T = r(table)

        local mean = 100*T[1,1]
        local ll   = 100*T[5,1]
        local ul   = 100*T[6,1]
    }

    post `hpost' ///
        (`g') ///
        (`mean') ///
        (`ll') ///
        (`ul') ///
        (`N')
}

postclose `hpost'


********************************************************************************
* 10. MERGE WOMEN + HUSBANDS
********************************************************************************

use `women_results', clear

merge 1:1 geo_id using `husband_results', ///
    assert(3) nogen

order ///
    geo_id geography ///
    women_pct women_ci_low women_ci_high ///
    husband_pct husband_ci_low husband_ci_high ///
    women_n_preg husband_n ///
    women_n_nonpreg ///
    women_n_preg_dropped women_pct_preg_dropped ///
    n_boot_success

format ///
    women_pct women_ci_low women_ci_high ///
    husband_pct husband_ci_low husband_ci_high ///
    women_pct_preg_dropped ///
    %6.2f

sort geo_id

save ///
    "$out/india_nfhs5_region_women_husbands_underweight_UPDATED.dta", ///
    replace

export delimited using ///
    "$out/india_nfhs5_region_women_husbands_underweight_UPDATED.csv", ///
    replace


********************************************************************************
* 11. DISPLAY RESULTS
********************************************************************************

display _newline
display as result ///
    "============================================================"
display as result ///
    "UPDATED INDIA REGIONAL RESULTS"
display as result ///
    "============================================================"

list ///
    geography ///
    women_pct women_ci_low women_ci_high ///
    husband_pct husband_ci_low husband_ci_high ///
    women_n_preg husband_n ///
    n_boot_success, ///
    noobs abbreviate(24)


********************************************************************************
* 12. FIGURE
*
* Same visual formatting as updated country Figure 1:
*   maroon women
*   navy husbands
*   point labels
*   95% CIs
*   compact legend
********************************************************************************

* Keep the substantive geographic order.
gen byte plot_order = geo_id

gen double x_women = plot_order - 0.07
gen double x_men   = plot_order + 0.07

gen str8 women_label = ///
    trim(string(round(women_pct,1), "%9.0f")) + "%"

gen str8 men_label = ///
    trim(string(round(husband_pct,1), "%9.0f")) + "%"

twoway ///
    (rcap women_ci_high women_ci_low x_women, ///
        lcolor(maroon) ///
        lwidth(medthin)) ///
    (scatter women_pct x_women, ///
        mcolor(maroon) ///
        msymbol(O) ///
        msize(medium) ///
        mlabel(women_label) ///
        mlabcolor(maroon) ///
        mlabposition(11) ///
        mlabsize(vsmall)) ///
    (rcap husband_ci_high husband_ci_low x_men, ///
        lcolor(navy) ///
        lwidth(medthin)) ///
    (scatter husband_pct x_men, ///
        mcolor(navy) ///
        msymbol(D) ///
        msize(medium) ///
        mlabel(men_label) ///
        mlabcolor(navy) ///
        mlabposition(1) ///
        mlabsize(vsmall)), ///
    xlabel( ///
        1 "Central" ///
        2 "East" ///
        3 "West" ///
        4 "North" ///
        5 "South" ///
        6 "Northeast" ///
        7 "Uttar Pradesh" ///
        8 "Bihar", ///
        angle(45) ///
        labsize(small) ///
        noticks) ///
    xscale(range(0.55 8.45)) ///
    ylabel(0(5)30, ///
        angle(horizontal) ///
        format(%3.0f) ///
        labsize(small) ///
        nogrid) ///
    yscale(range(0 30)) ///
    xtitle("") ///
    ytitle("Underweight (%)") ///
    subtitle("Underweight among prepregnant women and husbands of pregnant women") ///
    legend( ///
        order(2 "Prepregnant women" 4 "Husbands of pregnant women") ///
        rows(1) ///
        position(6)) ///
    graphregion(margin(l+2 r+3 b+3)) ///
    plotregion(margin(t+2)) ///
    name(india_region_underweight, replace)


********************************************************************************
* 13. EXPORT FIGURE
********************************************************************************

graph save ///
    "$out/figure_india_regions_women_husbands_underweight_UPDATED.gph", ///
    replace

graph export ///
    "$out/figure_india_regions_women_husbands_underweight_UPDATED.png", ///
    width(3200) replace

graph export ///
    "$out/figure_india_regions_women_husbands_underweight_UPDATED.pdf", ///
    replace


********************************************************************************
* DONE
********************************************************************************

display _newline
display as result "DONE"
display as text ///
    "$out/india_nfhs5_region_women_husbands_underweight_UPDATED.csv"
display as text ///
    "$out/figure_india_regions_women_husbands_underweight_UPDATED.png"

********************************************************************************
* END
********************************************************************************
