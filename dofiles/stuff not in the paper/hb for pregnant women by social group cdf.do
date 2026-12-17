*******************************************************
* Weighted CDF of hemoglobin among pregnant women
* Overlaid by social group
* Displayed Hb range: 6.5 to 11.5 g/dL
*******************************************************

preserve

*******************************************************
* 1. Restrict and clean analytical sample
*******************************************************

keep if preg == 1
keep if inlist(group, 1, 2, 3, 4, 5)
keep if v455 == 0

* Altitude-adjusted hemoglobin in g/dL
gen double hb = v456 / 10 if v456 < 994
drop if missing(hb)

label variable hb "Hemoglobin (g/dL)"

* NFHS sampling weight
gen double wt = v005 / 1000000
drop if missing(wt) | wt <= 0

*******************************************************
* 2. Construct weighted empirical CDF
*******************************************************

* Sum weights for observations with the same Hb value
collapse (sum) wt, by(group hb)

sort group hb

* Total weight within each social group
by group: egen double total_wt = total(wt)

* Weighted cumulative proportion
by group (hb): gen double cdf = sum(wt) / total_wt

label variable cdf "Cumulative proportion"

*******************************************************
* 3. Overlay social-group CDFs
*    Display only Hb values from 6.5 to 11.5 g/dL
*******************************************************

twoway ///
    (line cdf hb if group == 1 & inrange(hb, 6.5, 11.5), ///
        sort lcolor(navy) lwidth(medthick)) ///
    (line cdf hb if group == 2 & inrange(hb, 6.5, 11.5), ///
        sort lcolor(cranberry) lwidth(medthick)) ///
    (line cdf hb if group == 3 & inrange(hb, 6.5, 11.5), ///
        sort lcolor(forest_green) lwidth(medthick)) ///
    (line cdf hb if group == 4 & inrange(hb, 6.5, 11.5), ///
        sort lcolor(orange) lwidth(medthick)) ///
    (line cdf hb if group == 5 & inrange(hb, 6.5, 11.5), ///
        sort lcolor(purple) lwidth(medthick)), ///
    title("Hemoglobin distribution among pregnant women") ///
    xtitle("Hemoglobin, g/dL") ///
    ytitle("Cumulative proportion") ///
    xscale(range(6.5 11.5)) ///
    xlabel(6.5(.5)11.5, format(%3.1f)) ///
    ylabel(0(.1)1, format(%3.1f) angle(horizontal)) ///
    xline(7 10 11, ///
        lcolor(gs10) lpattern(dash) lwidth(thin)) ///
    legend( ///
        order(1 "Adivasi" ///
              2 "Dalit" ///
              3 "OBC" ///
              4 "Forward" ///
              5 "Muslim") ///
        rows(1) ///
        position(6)) ///
    graphregion(color(white)) ///
    plotregion(color(white)) ///
    name(hb_cdf_social_group, replace)

restore
