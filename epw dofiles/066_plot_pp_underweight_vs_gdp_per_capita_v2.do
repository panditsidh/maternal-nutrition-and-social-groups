********************************************************************************
* 066_plot_pp_underweight_vs_gdp_per_capita.do
*
* PURPOSE
*   Merge survey-specific prepregnancy-underweight estimates with World Bank
*   GDP per capita (current US$) for the corresponding survey year and create:
*
*       1. Linear GDP-per-capita x-axis graph
*       2. Log GDP-per-capita x-axis graph
*
*   Each point is a survey-country estimate of prepregnancy underweight.
*   Vertical whiskers show the bootstrap 95% CI for prepregnancy underweight.
*   Country/year labels identify each point.
*
* GDP SOURCE
*   World Bank World Development Indicators:
*       Indicator: NY.GDP.PCAP.CD
*       GDP per capita (current US$)
*
* SPECIAL CASE: INDIA
*   NFHS-5 spans 2019-21. The prepregnancy-underweight results file stores the
*   survey year as 2021, but this script uses the MEAN GDP per capita across
*   2019, 2020, and 2021 for India's survey-specific GDP measure.
*
* ALL OTHER SURVEYS
*   GDP per capita is taken from the single survey_year stored in the
*   prepregnancy-underweight results file.
*
* INPUTS
*   $outdir/prepregnancy_underweight_all_countries_bootstrap_ci.csv
*
*   World Bank download:
*   $gdpfile
*
* OUTPUTS
*   pp_underweight_vs_gdp_linear.png/.pdf/.gph
*   pp_underweight_vs_gdp_log.png/.pdf/.gph
*
*   Also saves the merged analytic dataset:
*   pp_underweight_with_gdp.csv/.dta
********************************************************************************

clear all
set more off
version 17

********************************************************************************
* 0. PATHS
********************************************************************************

global outdir ///
"/Users/sidhpandit/Desktop/data/clean underweight outputs"

global ppfile ///
"$outdir/prepregnancy_underweight_all_countries_bootstrap_ci.csv"

* EDIT THIS ONLY IF YOU SAVED THE WORLD BANK FILE ELSEWHERE.
global gdpfile ///
"/Users/sidhpandit/Desktop/data/API_NY.GDP.PCAP.CD_DS2_en_csv_v2_33610.csv"

********************************************************************************
* 1. LOAD PREPREGNANCY-UNDERWEIGHT RESULTS
********************************************************************************

import delimited using "$ppfile", clear varnames(1)

foreach v in ///
    country ///
    survey_year ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high {

    capture confirm variable `v'
    if _rc {
        display as error "Required PP-underweight variable `v' not found."
        exit 111
    }
}

* Keep surveys with usable point estimate and confidence interval.
keep if ///
    !missing(prepregnancy_underweight_percent) ///
    & !missing(prepregnancy_underweight_ci_low) ///
    & !missing(prepregnancy_underweight_ci_high)

********************************************************************************
* 2. ASSIGN WORLD BANK ISO3 COUNTRY CODES
*
* Using ISO3 codes avoids fragile country-name matching:
*   e.g. DR Congo vs Congo, Dem. Rep.
********************************************************************************

gen str3 wb_code = ""

replace wb_code = "AGO" if country=="Angola"
replace wb_code = "BGD" if country=="Bangladesh"
replace wb_code = "BEN" if country=="Benin"
replace wb_code = "BFA" if country=="Burkina Faso"
replace wb_code = "BDI" if country=="Burundi"
replace wb_code = "CMR" if country=="Cameroon"
replace wb_code = "CIV" if country=="Cote d'Ivoire"
replace wb_code = "COD" if country=="DR Congo"
replace wb_code = "ETH" if country=="Ethiopia"
replace wb_code = "GAB" if country=="Gabon"
replace wb_code = "GMB" if country=="Gambia"
replace wb_code = "GHA" if country=="Ghana"
replace wb_code = "GIN" if country=="Guinea"
replace wb_code = "IND" if country=="India"
replace wb_code = "KEN" if country=="Kenya"
replace wb_code = "LSO" if country=="Lesotho"
replace wb_code = "LBR" if country=="Liberia"
replace wb_code = "MDG" if country=="Madagascar"
replace wb_code = "MWI" if country=="Malawi"
replace wb_code = "MLI" if country=="Mali"
replace wb_code = "MRT" if country=="Mauritania"
replace wb_code = "MOZ" if country=="Mozambique"
replace wb_code = "NPL" if country=="Nepal"
replace wb_code = "NGA" if country=="Nigeria"
replace wb_code = "RWA" if country=="Rwanda"
replace wb_code = "SEN" if country=="Senegal"
replace wb_code = "SLE" if country=="Sierra Leone"
replace wb_code = "ZAF" if country=="South Africa"
replace wb_code = "TZA" if country=="Tanzania"
replace wb_code = "UGA" if country=="Uganda"
replace wb_code = "ZMB" if country=="Zambia"

count if wb_code==""
if r(N)>0 {
    display as error "Some PP-underweight countries have no World Bank code:"
    list country survey_year if wb_code=="", noobs
    exit 459
}

* Graph label: include year because several countries appear in multiple rounds.
gen str45 point_label = country + " " + string(survey_year)

* Make India's spanning survey explicit.
replace point_label = "India 2019-21" if country=="India" & survey_year==2021

tempfile pp
save `pp', replace

********************************************************************************
* 3. IMPORT WORLD BANK GDP-PER-CAPITA FILE
*
* IMPORTANT:
*   Stata does NOT preserve numeric year headers as names like v2014 here.
*   In this World Bank file it imports the year columns positionally:
*
*       1960 = v5
*       1961 = v6
*       ...
*       2014 = v59
*       2024 = v69
*       2025 = v70
*
*   (A trailing empty CSV column may also appear as v71.)
*
* We therefore rename the positional v# variables to explicit yYYYY names
* before reshaping. This makes the code robust and easy to audit.
********************************************************************************

import delimited using "$gdpfile", ///
    clear ///
    varnames(5) ///
    case(lower)

* Accommodate either "countrycode" or an already-renamed "wb_code".
capture confirm variable countrycode
if !_rc {
    rename countrycode wb_code
}

foreach v in wb_code indicatorcode {
    capture confirm variable `v'
    if _rc {
        display as error ///
            "Expected World Bank variable `v' not found. Check import structure."
        describe
        exit 111
    }
}

* Verify that this is the intended World Bank indicator.
keep if indicatorcode=="NY.GDP.PCAP.CD"

* Rename positional year variables:
* year 1960 corresponds to v5, hence v# = year - 1955.
forvalues year=1960/2025 {
    local col = `year' - 1955

    capture confirm variable v`col'
    if !_rc {
        rename v`col' y`year'
    }
}

* Verify the years this analysis needs.
foreach year in 2014 2015 2016 2017 2018 2019 2020 2021 2022 2023 2024 {
    capture confirm variable y`year'
    if _rc {
        display as error "World Bank year `year' was not imported as expected."
        describe
        exit 111
    }
}

keep wb_code y2014-y2024

********************************************************************************
* 4. RESHAPE WORLD BANK GDP DATA TO COUNTRY-YEAR FORMAT
********************************************************************************

reshape long y, i(wb_code) j(gdp_year)

rename y gdp_per_capita_current_usd

* Some World Bank CSV imports can leave numeric values as strings.
capture confirm numeric variable gdp_per_capita_current_usd
if _rc {
    destring gdp_per_capita_current_usd, replace force
}

drop if missing(gdp_per_capita_current_usd)

tempfile gdp_long
save `gdp_long', replace

********************************************************************************
* 5. CREATE GDP LOOKUP FOR ORDINARY SINGLE-YEAR SURVEYS
********************************************************************************

use `gdp_long', clear

rename gdp_year survey_year

keep wb_code survey_year gdp_per_capita_current_usd

tempfile gdp_single_year
save `gdp_single_year', replace

********************************************************************************
* 6. CREATE INDIA 2019-21 MEAN GDP PER CAPITA
********************************************************************************

use `gdp_long', clear

keep if wb_code=="IND" & inrange(gdp_year,2019,2021)

quietly count
if r(N)!=3 {
    display as error ///
        "Expected three annual India GDP values for 2019-2021; found " r(N) "."
    list
    exit 459
}

quietly summarize gdp_per_capita_current_usd, meanonly
local india_gdp_2019_21 = r(mean)

display as text ///
    "India 2019-21 mean GDP per capita (current US$): " ///
    %12.2fc `india_gdp_2019_21'

********************************************************************************
* 7. MERGE GDP ONTO PP-UNDERWEIGHT RESULTS
********************************************************************************

use `pp', clear

merge m:1 wb_code survey_year using `gdp_single_year', ///
    keep(master match) gen(_merge_gdp)

* NFHS-5 spans 2019-21, so replace India's single-year 2021 GDP with the
* arithmetic mean of World Bank GDP per capita for 2019, 2020, and 2021.
replace gdp_per_capita_current_usd = `india_gdp_2019_21' ///
    if country=="India" & survey_year==2021

count if missing(gdp_per_capita_current_usd)
if r(N)>0 {
    display as error ///
        "GDP per capita is missing for some survey-country observations:"
    list country survey_year wb_code if missing(gdp_per_capita_current_usd), noobs
}

drop if missing(gdp_per_capita_current_usd)

drop _merge_gdp

********************************************************************************
* 8. LOG GDP PER CAPITA AND ANALYTIC DATASET
********************************************************************************

gen double ln_gdp_pc = ln(gdp_per_capita_current_usd)

label variable gdp_per_capita_current_usd ///
    "GDP per capita (current US$)"

label variable ln_gdp_pc ///
    "Log GDP per capita (current US$)"

format gdp_per_capita_current_usd %12.0fc
format prepregnancy_underweight_percent %6.2f
format prepregnancy_underweight_ci_low %6.2f
format prepregnancy_underweight_ci_high %6.2f

sort gdp_per_capita_current_usd

save "$outdir/pp_underweight_with_gdp.dta", replace

export delimited using ///
    "$outdir/pp_underweight_with_gdp.csv", ///
    replace

********************************************************************************
* 9. LINEAR GDP-PER-CAPITA GRAPH
*
* - Equal-sized points.
* - Light/translucent CIs.
* - Subtle fitted line is descriptive only.
* - Labels include survey year to distinguish repeated countries.
********************************************************************************

twoway ///
    (rcap ///
        prepregnancy_underweight_ci_high ///
        prepregnancy_underweight_ci_low ///
        gdp_per_capita_current_usd, ///
        lcolor(gs8%35) ///
        lwidth(vthin)) ///
    (lfit ///
        prepregnancy_underweight_percent ///
        gdp_per_capita_current_usd, ///
        lcolor(gs8%55) ///
        lwidth(thin)) ///
    (scatter ///
        prepregnancy_underweight_percent ///
        gdp_per_capita_current_usd, ///
        msymbol(O) ///
        msize(small) ///
        mcolor(navy%80) ///
        mlabel(point_label) ///
        mlabcolor(black%75) ///
        mlabsize(tiny) ///
        mlabposition(3)), ///
    ytitle("Estimated prepregnancy underweight (%)") ///
    xtitle("GDP per capita (current US$)") ///
    xlabel(, ///
        format(%12.0fc) ///
        angle(35) ///
        labsize(small) ///
        nogrid) ///
    ylabel(, ///
        angle(horizontal) ///
        labsize(small) ///
        nogrid) ///
    title( ///
        "Prepregnancy underweight and GDP per capita", ///
        size(medsmall)) ///
    subtitle( ///
        "Survey-year GDP per capita; vertical lines are bootstrap 95% CIs", ///
        size(small)) ///
    legend(off) ///
    graphregion(margin(medsmall)) ///
    plotregion(margin(r+8 t+2)) ///
    name(pp_gdp_linear, replace)

graph save ///
    "$outdir/pp_underweight_vs_gdp_linear.gph", ///
    replace

graph export ///
    "$outdir/pp_underweight_vs_gdp_linear.png", ///
    width(3200) replace

graph export ///
    "$outdir/pp_underweight_vs_gdp_linear.pdf", ///
    replace

********************************************************************************
* 10. LOG GDP-PER-CAPITA GRAPH
*
* Natural log is used internally, but tick labels are shown as actual
* dollar amounts so the graph remains intuitive.
********************************************************************************

twoway ///
    (rcap ///
        prepregnancy_underweight_ci_high ///
        prepregnancy_underweight_ci_low ///
        ln_gdp_pc, ///
        lcolor(gs8%35) ///
        lwidth(vthin)) ///
    (lfit ///
        prepregnancy_underweight_percent ///
        ln_gdp_pc, ///
        lcolor(gs8%55) ///
        lwidth(thin)) ///
    (scatter ///
        prepregnancy_underweight_percent ///
        ln_gdp_pc, ///
        msymbol(O) ///
        msize(small) ///
        mcolor(navy%80) ///
        mlabel(point_label) ///
        mlabcolor(black%75) ///
        mlabsize(tiny) ///
        mlabposition(3)), ///
    ytitle("Estimated prepregnancy underweight (%)") ///
    xtitle("GDP per capita (current US$, log scale)") ///
    xlabel( ///
        6.214608 "$500" ///
        6.907755 "$1,000" ///
        7.600902 "$2,000" ///
        8.517193 "$5,000" ///
        9.210340 "$10,000", ///
        labsize(small) ///
        nogrid) ///
    ylabel(, ///
        angle(horizontal) ///
        labsize(small) ///
        nogrid) ///
    title( ///
        "Prepregnancy underweight and GDP per capita", ///
        size(medsmall)) ///
    subtitle( ///
        "Log GDP per capita; vertical lines are bootstrap 95% CIs", ///
        size(small)) ///
    legend(off) ///
    graphregion(margin(medsmall)) ///
    plotregion(margin(r+8 t+2)) ///
    name(pp_gdp_log, replace)

graph save ///
    "$outdir/pp_underweight_vs_gdp_log.gph", ///
    replace

graph export ///
    "$outdir/pp_underweight_vs_gdp_log.png", ///
    width(3200) replace

graph export ///
    "$outdir/pp_underweight_vs_gdp_log.pdf", ///
    replace

********************************************************************************
* 11. DISPLAY MERGE / GDP AUDIT
********************************************************************************

display _newline
display as result "============================================================"
display as result "PP UNDERWEIGHT × GDP GRAPHS COMPLETE"
display as result "============================================================"

list ///
    point_label ///
    gdp_per_capita_current_usd ///
    prepregnancy_underweight_percent ///
    prepregnancy_underweight_ci_low ///
    prepregnancy_underweight_ci_high, ///
    noobs abbreviate(30)

display _newline
display as result "Linear GDP graph:"
display as text "$outdir/pp_underweight_vs_gdp_linear.png"

display as result "Log GDP graph:"
display as text "$outdir/pp_underweight_vs_gdp_log.png"

display as result "Merged analytic data:"
display as text "$outdir/pp_underweight_with_gdp.csv"

********************************************************************************
