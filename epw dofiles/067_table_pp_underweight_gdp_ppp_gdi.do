********************************************************************************
* 067_table_pp_underweight_gdp_ppp_gdi.do
*
* PURPOSE
*   Create a country table with:
*       Country
*       Survey year
*       Estimated prepregnancy underweight (%)
*       GDP per capita, PPP (constant 2021 international $)
*       Gender Development Index (GDI), 2023
*
*   One row per country: keep the most recent survey round with a usable
*   prepregnancy-underweight estimate.
*
* GDP SOURCE
*   World Bank World Development Indicators
*   Indicator: NY.GDP.PCAP.PP.KD
*   "GDP per capita, PPP (constant 2021 international $)"
*
* NOTES
*   - For single-year surveys, GDP is taken from that survey year.
*   - India NFHS-5 spans 2019-21, so India's GDP is the mean of the
*     2019, 2020, and 2021 PPP GDP-per-capita values.
*   - The World Bank CSV imports the year columns as v5 = 1960, v6 = 1961,
*     ..., v69 = 2024. We explicitly rename the needed year columns before
*     reshaping.
*   - The UNDP file supplied here is TABLE 4 (Gender Development Index).
*
* OUTPUTS
*   $outdir/table_pp_underweight_gdp_ppp_gdi.dta
*   $outdir/table_pp_underweight_gdp_ppp_gdi.csv
*   $outdir/table_pp_underweight_gdp_ppp_gdi.xlsx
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

global gdpfile ///
"/Users/sidhpandit/Desktop/data/API_NY.GDP.PCAP.PP.KD_DS2_en_csv_v2_33608.csv"

global gdifile ///
"/Users/sidhpandit/Desktop/data/HDR25_Statistical_Annex_GDI_Table.csv"


********************************************************************************
* 1. LOAD PREPREGNANCY-UNDERWEIGHT RESULTS
*    Keep the most recent USABLE survey for each country.
********************************************************************************

import delimited using "$ppfile", clear varnames(1)

foreach v in country survey_year prepregnancy_underweight_percent {
    capture confirm variable `v'
    if _rc {
        display as error "Required PP-underweight variable `v' not found."
        exit 111
    }
}

drop if missing(prepregnancy_underweight_percent)

* If a country has multiple usable rounds, retain the most recent.
sort country survey_year
by country: keep if _n==_N

* Stable ISO3 / World Bank codes.
gen str3 wb_code = ""

replace wb_code = "AGO" if country=="Angola"
replace wb_code = "BGD" if country=="Bangladesh"
replace wb_code = "BEN" if country=="Benin"
replace wb_code = "BFA" if country=="Burkina Faso"
replace wb_code = "BDI" if country=="Burundi"
replace wb_code = "CMR" if country=="Cameroon"
replace wb_code = "CIV" if inlist(country,"Cote d'Ivoire","Côte d’Ivoire","Côte d'Ivoire")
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
    display as error "Some PP-underweight countries have no ISO3 mapping:"
    list country survey_year if wb_code=="", noobs
    exit 459
}

* Publication-style survey labels.
gen str12 survey_label = string(survey_year)

replace survey_label = "2023-24" if country=="Angola"
replace survey_label = "2017-18" if country=="Benin"
replace survey_label = "2016-17" if country=="Burundi"
replace survey_label = "2023-24" if country=="DR Congo"
replace survey_label = "2024-25" if country=="Ethiopia"
replace survey_label = "2019-21" if country=="Gabon"
replace survey_label = "2019-20" if country=="Gambia"
replace survey_label = "2019-21" if country=="India"
replace survey_label = "2023-24" if country=="Lesotho"
replace survey_label = "2019-20" if country=="Liberia"
replace survey_label = "2023-24" if country=="Mali"
replace survey_label = "2019-21" if country=="Mauritania"
replace survey_label = "2022-23" if country=="Mozambique"
replace survey_label = "2019-20" if country=="Rwanda"

tempfile pp
save `pp', replace


********************************************************************************
* 2. IMPORT WORLD BANK GDP PER CAPITA, PPP
*
* File structure:
*   rows 1-4 = metadata
*   row 5    = variable names
*
* Stata imports year headers as:
*   v5 = 1960, v6 = 1961, ..., v69 = 2024
********************************************************************************

import delimited using "$gdpfile", ///
    clear ///
    varnames(5) ///
    case(lower)

foreach v in countrycode indicatorcode {
    capture confirm variable `v'
    if _rc {
        display as error ///
            "Expected World Bank variable `v' not found. Check GDP CSV structure."
        describe
        exit 111
    }
}

* Verify intended indicator.
keep if indicatorcode=="NY.GDP.PCAP.PP.KD"

rename countrycode wb_code

* Keep 2014-2024.
* Since v5=1960, year Y is stored in v(Y-1955):
*   2014 -> v59
*   ...
*   2024 -> v69
keep wb_code v59-v69

* Rename suffixes to actual calendar years before reshape.
forvalues year = 2014/2024 {
    local oldvar = `year' - 1955
    rename v`oldvar' v`year'
}

reshape long v, i(wb_code) j(gdp_year)

rename v gdp_per_capita_ppp_2021_intl

capture confirm numeric variable gdp_per_capita_ppp_2021_intl
if _rc {
    destring gdp_per_capita_ppp_2021_intl, replace force
}

drop if missing(gdp_per_capita_ppp_2021_intl)

tempfile gdp_long
save `gdp_long', replace


********************************************************************************
* 3. GDP LOOKUPS
********************************************************************************

* Ordinary single-year survey lookup.
use `gdp_long', clear

rename gdp_year survey_year
keep wb_code survey_year gdp_per_capita_ppp_2021_intl

tempfile gdp_single_year
save `gdp_single_year', replace


* India: average constant-PPP GDP per capita across 2019, 2020, 2021.
use `gdp_long', clear

keep if wb_code=="IND" & inrange(gdp_year,2019,2021)

quietly count
if r(N)!=3 {
    display as error ///
        "Expected three India PPP-GDP observations for 2019-2021; found " r(N) "."
    list
    exit 459
}

collapse (mean) gdp_per_capita_ppp_2021_intl

gen str3 wb_code = "IND"
gen int survey_year = 2021

tempfile india_gdp
save `india_gdp', replace


********************************************************************************
* 4. MERGE PPP GDP ONTO PP-UNDERWEIGHT DATA
********************************************************************************

use `pp', clear

merge m:1 wb_code survey_year using `gdp_single_year', ///
    keep(master match) gen(_merge_gdp)

* Replace India's ordinary 2021 GDP value with its 2019-21 mean.
replace gdp_per_capita_ppp_2021_intl = . ///
    if country=="India" & survey_year==2021

merge m:1 wb_code survey_year using `india_gdp', ///
    update replace nogen

count if missing(gdp_per_capita_ppp_2021_intl)
if r(N)>0 {
    display as error "PPP GDP per capita missing for:"
    list country survey_year wb_code if missing(gdp_per_capita_ppp_2021_intl), noobs
    exit 459
}

drop _merge_gdp

tempfile pp_gdp
save `pp_gdp', replace


********************************************************************************
* 5. IMPORT UNDP 2023 GENDER DEVELOPMENT INDEX TABLE
*
* The supplied CSV is UNDP Statistical Annex Table 4.
* With varnames(nonames):
*   v2 = country
*   v3 = Gender Development Index value, 2023
*
* Example check from the source table:
*   India -> GDI = 0.874
********************************************************************************

import delimited using "$gdifile", ///
    clear ///
    varnames(nonames) ///
    encoding("utf-8")

capture confirm variable v2
if _rc {
    display as error "Expected country names in column v2 of UNDP GDI file."
    describe
    exit 111
}

capture confirm variable v3
if _rc {
    display as error "Expected GDI values in column v3 of UNDP GDI file."
    describe
    exit 111
}

rename v2 undp_country

capture confirm numeric variable v3
if _rc {
    destring v3, gen(gdi_2023) force
}
else {
    gen double gdi_2023 = v3
}

replace undp_country = ustrtrim(undp_country)

gen str3 wb_code = ""

replace wb_code = "AGO" if undp_country=="Angola"
replace wb_code = "BGD" if undp_country=="Bangladesh"
replace wb_code = "BEN" if undp_country=="Benin"
replace wb_code = "BFA" if undp_country=="Burkina Faso"
replace wb_code = "BDI" if undp_country=="Burundi"
replace wb_code = "CMR" if undp_country=="Cameroon"
replace wb_code = "CIV" if undp_country=="Côte d'Ivoire"
replace wb_code = "COD" if undp_country=="Congo (Democratic Republic of the)"
replace wb_code = "ETH" if undp_country=="Ethiopia"
replace wb_code = "GAB" if undp_country=="Gabon"
replace wb_code = "GMB" if undp_country=="Gambia"
replace wb_code = "GHA" if undp_country=="Ghana"
replace wb_code = "GIN" if undp_country=="Guinea"
replace wb_code = "IND" if undp_country=="India"
replace wb_code = "KEN" if undp_country=="Kenya"
replace wb_code = "LSO" if undp_country=="Lesotho"
replace wb_code = "LBR" if undp_country=="Liberia"
replace wb_code = "MDG" if undp_country=="Madagascar"
replace wb_code = "MWI" if undp_country=="Malawi"
replace wb_code = "MLI" if undp_country=="Mali"
replace wb_code = "MRT" if undp_country=="Mauritania"
replace wb_code = "MOZ" if undp_country=="Mozambique"
replace wb_code = "NPL" if undp_country=="Nepal"
replace wb_code = "NGA" if undp_country=="Nigeria"
replace wb_code = "RWA" if undp_country=="Rwanda"
replace wb_code = "SEN" if undp_country=="Senegal"
replace wb_code = "SLE" if undp_country=="Sierra Leone"
replace wb_code = "ZAF" if undp_country=="South Africa"
replace wb_code = "TZA" if undp_country=="Tanzania (United Republic of)"
replace wb_code = "UGA" if undp_country=="Uganda"
replace wb_code = "ZMB" if undp_country=="Zambia"

keep if wb_code!=""
keep wb_code gdi_2023 undp_country
drop if missing(gdi_2023)

isid wb_code

* Sanity check: the UNDP 2023 GDI value for India should be 0.874.
quietly summarize gdi_2023 if wb_code=="IND", meanonly
if r(N)!=1 | abs(r(mean)-0.874)>.0005 {
    display as error ///
        "GDI import check failed: expected India GDI 2023 = 0.874."
    list undp_country wb_code gdi_2023 if wb_code=="IND", noobs
    exit 459
}

tempfile gdi
save `gdi', replace


********************************************************************************
* 6. MERGE GDI AND BUILD FINAL TABLE
********************************************************************************

use `pp_gdp', clear

merge m:1 wb_code using `gdi', keep(master match) gen(_merge_gdi)

count if missing(gdi_2023)
if r(N)>0 {
    display as error "GDI missing for:"
    list country wb_code if missing(gdi_2023), noobs
    exit 459
}

drop _merge_gdi undp_country

* Highest prepregnancy underweight first.
gsort -prepregnancy_underweight_percent country

rename prepregnancy_underweight_percent pp_underweight_pct

label variable country "Country"
label variable survey_label "Survey year"
label variable pp_underweight_pct "Prepregnancy underweight (%)"
label variable gdp_per_capita_ppp_2021_intl ///
    "GDP per capita, PPP (constant 2021 international $)"
label variable gdi_2023 "GDI (2023)"

format pp_underweight_pct %5.1f
format gdp_per_capita_ppp_2021_intl %12.0fc
format gdi_2023 %5.3f

order country survey_label pp_underweight_pct ///
    gdp_per_capita_ppp_2021_intl gdi_2023

keep country survey_label pp_underweight_pct ///
    gdp_per_capita_ppp_2021_intl gdi_2023

save "$outdir/table_pp_underweight_gdp_ppp_gdi.dta", replace

export delimited using ///
    "$outdir/table_pp_underweight_gdp_ppp_gdi.csv", replace


********************************************************************************
* 7. EXPORT FORMATTED EXCEL TABLE
********************************************************************************

putexcel set "$outdir/table_pp_underweight_gdp_ppp_gdi.xlsx", ///
    replace sheet("Table")

putexcel A1 = ///
    ("Table X. Prepregnancy underweight and development indicators"), ///
    bold

putexcel A3 = ("Country") ///
         B3 = ("Survey year") ///
         C3 = ("Prepregnancy underweight (%)") ///
         D3 = ("GDP per capita, PPP (constant 2021 international $)") ///
         E3 = ("GDI (2023)")

putexcel A3:E3, bold border(bottom)

quietly count
local N = r(N)

forvalues i = 1/`N' {

    local row = `i' + 3

    putexcel A`row' = (country[`i']) ///
             B`row' = (survey_label[`i']) ///
             C`row' = (pp_underweight_pct[`i']) ///
             D`row' = (gdp_per_capita_ppp_2021_intl[`i']) ///
             E`row' = (gdi_2023[`i'])

    if country[`i']=="India" {
        putexcel A`row':E`row', bold
    }
}

local lastrow = `N' + 3

putexcel C4:C`lastrow', nformat("0.0")
putexcel D4:D`lastrow', nformat("#,##0")
putexcel E4:E`lastrow', nformat("0.000")

putexcel A`=`lastrow'+2' = ///
    ("Notes: Prepregnancy underweight is estimated from DHS/NFHS data using the reweighting procedure described in the text. One row per country; the most recent survey with a usable prepregnancy-underweight estimate is retained. GDP per capita is from the World Bank World Development Indicators, measured in purchasing-power-parity-adjusted constant 2021 international dollars and matched to the survey year; India's GDP is averaged over 2019-2021. GDI values are UNDP 2023 values from Statistical Annex Table 4."), ///
    italic

********************************************************************************
* 8. DISPLAY FINAL TABLE IN STATA
********************************************************************************

list country survey_label pp_underweight_pct ///
    gdp_per_capita_ppp_2021_intl gdi_2023, ///
    noobs abbreviate(32)

display as result _newline "Created:"
display as result ///
    "$outdir/table_pp_underweight_gdp_ppp_gdi.dta"
display as result ///
    "$outdir/table_pp_underweight_gdp_ppp_gdi.csv"
display as result ///
    "$outdir/table_pp_underweight_gdp_ppp_gdi.xlsx"

********************************************************************************
* END
********************************************************************************
