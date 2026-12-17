*******************************************************
* Hemoglobin among currently pregnant women,
* by social group
*
* Output:
*   Avg. Hb | % below 11 | % below 10 | % below 7 | N
*******************************************************

use "$dataset",clear
preserve

*******************************************************
* 1. Restrict the analytical sample
*******************************************************

* Currently pregnant women
keep if preg == 1

* Five social groups used in the analysis
keep if inlist(group, 1, 2, 3, 4, 5)

* Hemoglobin measurement successfully completed
keep if v455 == 0

*******************************************************
* 2. Clean and construct hemoglobin
*******************************************************

* v456 is hemoglobin adjusted for altitude/smoking,
* recorded in tenths of g/dL.
*
* Values 994–999 are DHS special/missing codes.
gen double hb = v456 / 10 if v456 < 994

label variable hb "Hemoglobin (g/dL)"

* Drop observations without a valid measured Hb value
drop if missing(hb)

* Inspect the retained distribution.
* Do not automatically discard physiologically extreme
* but valid measured values.
summarize hb, detail

*******************************************************
* 3. Construct anemia-threshold indicators
*******************************************************

* Multiplying indicators by 100 makes weighted means percentages
gen double below11 = 100 * (hb < 11)
gen double below10 = 100 * (hb < 10)
gen double below7  = 100 * (hb < 7)

label variable below11 "% below 11 g/dL"
label variable below10 "% below 10 g/dL"
label variable below7  "% below 7 g/dL"

*******************************************************
* 4. Construct survey weight
*******************************************************

gen double wt = v005 / 1000000
label variable wt "NFHS sampling weight"

*******************************************************
* 5. Put social groups in requested display order
*******************************************************

gen byte table_group = .

replace table_group = 1 if group == 2   // Dalit
replace table_group = 2 if group == 1   // Adivasi
replace table_group = 3 if group == 3   // OBC
replace table_group = 4 if group == 4   // Forward
replace table_group = 5 if group == 5   // Muslim

label define table_group_lbl ///
    1 "Dalit"   ///
    2 "Adivasi" ///
    3 "OBC"     ///
    4 "Forward" ///
    5 "Muslim", replace

label values table_group table_group_lbl

*******************************************************
* 6. Save unweighted sample sizes separately
*******************************************************

tempfile analysis counts

save `analysis'

collapse (count) n=hb, by(table_group)
save `counts'

*******************************************************
* 7. Compute weighted means and percentages
*******************************************************

use `analysis', clear

collapse ///
    (mean) ///
        avg_hb       = hb      ///
        pct_below11  = below11 ///
        pct_below10  = below10 ///
        pct_below7   = below7  ///
    [pw=wt], by(table_group)

* Add unweighted analytical sample sizes
merge 1:1 table_group using `counts', nogen assert(match)

sort table_group

*******************************************************
* 8. Format and print table to console
*******************************************************

label variable table_group "Social group"
label variable avg_hb      "Avg. Hb"
label variable pct_below11 "% below 11"
label variable pct_below10 "% below 10"
label variable pct_below7  "% below 7"
label variable n           "N"

format avg_hb %6.2f
format pct_below11 pct_below10 pct_below7 %6.1f
format n %12.0fc

rename table_group group

display as text _newline ///
    "Hemoglobin outcomes among currently pregnant women, by social group"
display as text ///
    "NFHS sampling-weighted estimates; N is unweighted"

list group avg_hb pct_below11 pct_below10 pct_below7 n, ///
    noobs separator(0) abbreviate(20)

restore
