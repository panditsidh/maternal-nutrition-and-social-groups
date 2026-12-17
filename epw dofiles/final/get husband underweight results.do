
********************************************************************************
* HUSBAND UNDERWEIGHT AMONG HUSBANDS OF CURRENTLY PREGNANT WOMEN
*
* Countries with usable direct wife -> husband linkage:
*   Angola 2023
*   DR Congo 2023
*   Gabon 2019
*   Ghana 2022
*   Kenya 2022
*   Sierra Leone 2019
*   Tanzania 2022
*   Uganda 2016
*   India 2019-21
*   Nepal 2016
*
* Basic logic:
*   - pregnant wives: v213==1
*   - husband link: wife v000 v001 v002 v034
*                   man  hv000 hv001 hv002 hvidx
*   - keep full male HMR sample for svy variance estimation
*   - mark matched husbands as subpopulation
*   - estimate BMI<18.5 with svy
*
* SSA:
*   PSU = hv021
*   strata = hv022
*   weight = hv028
*
* India:
*   PSU = hv021
*   strata = hv022
*   weight = shmweight
*
* Nepal 2016:
*   PSU = hv021
*   strata = hv022
*   weight = hv005
********************************************************************************


clear all
set maxvar 32767
set more off
version 17

global outdir "/Users/sidhpandit/Desktop/data/clean underweight outputs"

tempfile results
tempname post

postfile `post' ///
    str30 country ///
    str12 survey_year ///
    double husband_underweight_pct ///
    double husband_underweight_ci_low ///
    double husband_underweight_ci_high ///
    long husband_n ///
    using `results', replace


********************************************************************************
* 1. SSA COUNTRIES
********************************************************************************

tempfile manifest

clear
input ///
    str30 country ///
    str12 survey_year ///
    str244 ir ///
    str244 hmr

"Angola"       "2023" "/Users/sidhpandit/Desktop/data/ssa individual recodes/AOIR81DT - angola 2023 IR/AOIR81FL.DTA"       "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/AOPR81DT - angola 2023 hmr/AOPR81FL.DTA"
"DR Congo"     "2023" "/Users/sidhpandit/Desktop/data/ssa individual recodes/CDIR81DT - congo dr 2023/CDIR81FL.DTA"        "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/CDPR81DT - drc 2023 hmr/CDPR81FL.DTA"
"Gabon"        "2019" "/Users/sidhpandit/Desktop/data/ssa individual recodes/GAIR71DT - gabon 2019/GAIR71FL.DTA"           "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/GAPR71DT - gabon 2019 hmr/GAPR71FL.DTA"
"Ghana"        "2022" "/Users/sidhpandit/Desktop/data/ssa individual recodes/GHIR8CDT - ghana 2022/GHIR8CFL.DTA"           "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/GHPR8CDT - ghana 2022 hmr/GHPR8CFL.DTA"
"Kenya"        "2022" "/Users/sidhpandit/Desktop/data/ssa individual recodes/KEIR8CDT - kenya 2022/KEIR8CFL.DTA"           "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/KEPR8CDT - kenya 2022 hmr/KEPR8CFL.DTA"
"Sierra Leone" "2019" "/Users/sidhpandit/Desktop/data/ssa individual recodes/SLIR7ADT - sierra leone 2019/SLIR7AFL.DTA"    "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/SLPR7ADT - sierra leone 2019 hmr/SLPR7AFL.DTA"
"Tanzania"     "2022" "/Users/sidhpandit/Desktop/data/ssa individual recodes/TZIR82DT - tanzania 2022/TZIR82FL.DTA"         "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/TZPR82DT - tanzania 2022 hmr/TZPR82FL.DTA"
"Uganda"       "2016" "/Users/sidhpandit/Desktop/data/ssa individual recodes/UGIR7BDT - uganda 2016 ir/UGIR7BFL.DTA"       "/Users/sidhpandit/Desktop/data/ssa hmr/countries for men's underweight/UGPR7BDT - uganda 2016 hmr/UGPR7BFL.DTA"
end

save `manifest', replace

quietly count
local n = r(N)

forvalues i=1/`n' {

    use `manifest', clear

    local country = country[`i']
    local year = survey_year[`i']
    local ir = ir[`i']
    local hmr = hmr[`i']

    display _newline
    display as result "============================================================"
    display as result "`country' `year'"
    display as result "============================================================"

    **************************************************************************
    * pregnant wives
    **************************************************************************

    use `"`ir'"', clear

    keep if v213==1 // married
    keep if v034>0 & v034<. // nonmissing husband line number

    keep v000 v001 v002 v034

    * within each unique husband ID, keep only the first pregnant wife record.
    bysort v000 v001 v002 v034: keep if _n==1

    gen husband_of_pregnant_woman = 1

    tempfile wives
    save `wives', replace


    **************************************************************************
    * male HMR
    **************************************************************************

    use `"`hmr'"', clear

    keep if hv104==1 // keep men

    * men's BMI
    gen male_weight_kg = hb2/10 if hb2<9994 & hb2<.
    gen male_height_m = hb3/1000 if hb3<9994 & hb3<.

    gen husband_bmi = male_weight_kg/(male_height_m^2) ///
        if !missing(male_weight_kg,male_height_m)

    replace husband_bmi = . if husband_bmi<10 | husband_bmi>70

    gen husband_underweight = husband_bmi<18.5 if !missing(husband_bmi)

    * male sample weight
    gen husband_weight = hv028/1000000 if hv028>0 & hv028<.

    * make merge IDs match wives
    rename hv000 v000
    rename hv001 v001
    rename hv002 v002
    rename hvidx v034

    merge 1:1 v000 v001 v002 v034 using `wives', nogen

    replace husband_of_pregnant_woman = 0 ///
        if missing(husband_of_pregnant_woman)

    gen husband_analysis = ///
        husband_of_pregnant_woman==1 & ///
        !missing(husband_underweight) & ///
        husband_weight>0 & husband_weight<.

    count if husband_analysis==1
    local N = r(N)

    svyset hv021 [pw=husband_weight], ///
        strata(hv022) singleunit(centered)

    svy, subpop(husband_analysis): mean husband_underweight

    matrix M = r(table)

    local mean = 100*M[1,1]
    local ll   = 100*M[5,1]
    local ul   = 100*M[6,1]

    display as result ///
        "Husband underweight: " %5.2f `mean' ///
        " [" %5.2f `ll' ", " %5.2f `ul' "]   N=" `N'

    post `post' ///
        ("`country'") ("`year'") ///
        (`mean') (`ll') (`ul') (`N')
}


********************************************************************************
* 2. INDIA NFHS-5
********************************************************************************

display _newline
display as result "============================================================"
display as result "India 2019-21"
display as result "============================================================"

* pregnant wives
use "/Users/sidhpandit/Desktop/data/nfhs/nfhs5ir/IAIR7EFL.DTA", clear

keep if v213==1
keep if v034>0 & v034<.

keep v000 v001 v002 v034
bysort v000 v001 v002 v034: keep if _n==1

gen husband_of_pregnant_woman = 1

tempfile india_wives
save `india_wives', replace


* male HMR
use "/Users/sidhpandit/Desktop/data/nfhs/nfhs5hmr/IAPR7EFL.DTA", clear

keep if hv104==1

gen husband_bmi = hb40/100 ///
    if !inlist(hb40,9996,9997,9998,9999) & hb40<.

replace husband_bmi = . if husband_bmi<10 | husband_bmi>70

gen husband_underweight = husband_bmi<18.5 if !missing(husband_bmi)

gen husband_weight = shmweight/1000000 ///
    if shmweight>0 & shmweight<.

rename hv000 v000
rename hv001 v001
rename hv002 v002
rename hvidx v034

merge 1:1 v000 v001 v002 v034 using `india_wives', nogen

replace husband_of_pregnant_woman = 0 ///
    if missing(husband_of_pregnant_woman)

gen husband_analysis = ///
    husband_of_pregnant_woman==1 & ///
    !missing(husband_underweight) & ///
    husband_weight>0 & husband_weight<.

count if husband_analysis==1
local N = r(N)

svyset hv021 [pw=husband_weight], ///
    strata(hv022) singleunit(centered)

svy, subpop(husband_analysis): mean husband_underweight

matrix M = r(table)

local mean = 100*M[1,1]
local ll   = 100*M[5,1]
local ul   = 100*M[6,1]

display as result ///
    "Husband underweight: " %5.2f `mean' ///
    " [" %5.2f `ll' ", " %5.2f `ul' "]   N=" `N'

post `post' ///
    ("India") ("2019-21") ///
    (`mean') (`ll') (`ul') (`N')


********************************************************************************
* 3. NEPAL 2016
*
* Use 2016 here because this is the usable husband-comparison round.
********************************************************************************

display _newline
display as result "============================================================"
display as result "Nepal 2016"
display as result "============================================================"

* pregnant wives
use "/Users/sidhpandit/Desktop/data/asia individual recodes/NPIR7HDT - nepal 2016 ir/NPIR7HFL.DTA", clear

keep if v213==1
keep if v034>0 & v034<.

keep v001 v002 v034
rename v001 hv001
rename v002 hv002
rename v034 hvidx

bysort hv001 hv002 hvidx: keep if _n==1

gen husband_of_pregnant_woman = 1

tempfile nepal_wives
save `nepal_wives', replace


* male HMR
use "/Users/sidhpandit/Desktop/data/asia hmr/NPPR7HDT - nepal hmr 2016/NPPR7HFL.DTA", clear

gen husband_bmi = hb40/100 ///
    if !inlist(hb40,9996,9997,9998,9999) & hb40<.

replace husband_bmi = . if husband_bmi<10 | husband_bmi>70

gen husband_underweight = husband_bmi<18.5 if !missing(husband_bmi)

gen husband_weight = hv005/1000000 ///
    if hv005>0 & hv005<.

merge 1:1 hv001 hv002 hvidx using `nepal_wives', nogen

replace husband_of_pregnant_woman = 0 ///
    if missing(husband_of_pregnant_woman)

gen husband_analysis = ///
    husband_of_pregnant_woman==1 & ///
    !missing(husband_underweight) & ///
    husband_weight>0 & husband_weight<.

count if husband_analysis==1
local N = r(N)

svyset hv021 [pw=husband_weight], ///
    strata(hv022) singleunit(centered)

svy, subpop(husband_analysis): mean husband_underweight

matrix M = r(table)

local mean = 100*M[1,1]
local ll   = 100*M[5,1]
local ul   = 100*M[6,1]

display as result ///
    "Husband underweight: " %5.2f `mean' ///
    " [" %5.2f `ll' ", " %5.2f `ul' "]   N=" `N'

post `post' ///
    ("Nepal") ("2016") ///
    (`mean') (`ll') (`ul') (`N')


********************************************************************************
* 4. FINAL RESULTS
********************************************************************************

postclose `post'

use `results', clear

format husband_underweight_pct %5.2f
format husband_underweight_ci_low %5.2f
format husband_underweight_ci_high %5.2f

gsort -husband_underweight_pct country

save "$outdir/husband_underweight_figure1_countries.dta", replace

export delimited using ///
    "$outdir/husband_underweight_figure1_countries.csv", replace


********************************************************************************
* FINAL DISPLAY
********************************************************************************

list country survey_year husband_underweight_pct ///
    husband_underweight_ci_low husband_underweight_ci_high husband_n, ///
    noobs clean abbreviate(32)
