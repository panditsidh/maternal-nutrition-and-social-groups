do "$paths"

set more off
clear all

set seed 1231231
local B = 1000
local chunk_size = 100 

cap mkdir "data/bootstrap_chunks"

forvalues chunk_start = 1(`chunk_size')`B' {
    
    local chunk_end = min(`chunk_start' + `chunk_size' - 1, `B')
    
    di as text "=================================="
    di as text "Running chunk `chunk_start' to `chunk_end'"
    di as text "=================================="
    
    tempname grouplevel decomplevel cutofflevel
    
    local group_file  "data/bootstrap_chunks/grouplevel_`chunk_start'_`chunk_end'.dta"
    local decomp_file "data/bootstrap_chunks/decomplevel_`chunk_start'_`chunk_end'.dta"
    local cutoff_file "data/bootstrap_chunks/cutofflevel_`chunk_start'_`chunk_end'.dta"
    
    #delimit ;
    postfile `grouplevel' 
        int         iteration
        str100      estimate_level
        int         level
        double      bmi underweight weight overweight obesity
        using "`group_file'", replace;

    postfile `decomplevel'
        int         iteration
        str100      decompvar
        int         decompvarlevel
        int         grouplevel
        double      underweight proportion
        using "`decomp_file'", replace;

    postfile `cutofflevel'
        int         iteration
        double      cutoff
        int         group
        double      underweight
        using "`cutoff_file'", replace;
    #delimit cr
    
    
    forvalues iteration = `chunk_start'/`chunk_end' {
        
        di "ITERATION `iteration' of `B'"
        
        qui {
            
            use "$dataset", clear
            
			bsample, strata(strata) cluster(psu)

            *------------------------------------------------------------
            * Cutoff-level estimates
            *------------------------------------------------------------
            foreach cutoff of numlist 0(0.02)1 {
                
                preserve
                
                keep if pct_psu_higher <= `cutoff'
                
//                 replace strata = 3  if strata == 4
//                 replace strata = 68 if strata == 67
                
//                 bsample, strata(strata) cluster(psu)
                
                global binvars agebin rural less_edu noboy group
                
                do "dofiles/00 resubmission/040 reweighting"
                
                foreach group in 1 2 3 {
                    
                    local underweight = .
					
                    
                    sum underweight [aw=reweightingfxn] if preg==0 & group==`group'
                    if r(N) > 0 {
                        local underweight = r(mean)
                    }
                    
                    post `cutofflevel' (`iteration') (`cutoff') (`group') (`underweight')
                }
                
                restore
            }
            
            
            *------------------------------------------------------------
            * Full-sample bootstrap for main/decomp estimates
            *------------------------------------------------------------
            bsample, strata(strata) cluster(psu)
            
            
            *------------------------------------------------------------
            * India and group-level estimates
            *------------------------------------------------------------
            foreach estimate_level in india group {
                				
                if "`estimate_level'"=="india" {
                    global binvars agebin rural less_edu noboy
                }
                else if "`estimate_level'"=="group" {
                    global binvars agebin rural less_edu noboy group
                }
				
                do "dofiles/00 resubmission/040 reweighting"
                
                levelsof `estimate_level', local(levels)
                
                foreach level in `levels' {
                    
                    local bmi = .
                    local underweight = .
                    local weight = .
                    local overweight = .
                    local obesity = .
                    
                    foreach outcome in bmi underweight weight overweight obesity {
                        
                        sum `outcome' [aw=reweightingfxn] if preg==0 & `estimate_level'==`level'
                        if r(N) > 0 {
                            local `outcome' = r(mean)
                        }
                    }
                    
                    post `grouplevel' (`iteration') ("`estimate_level'") (`level') ///
                        (`bmi') (`underweight') (`weight') (`overweight') (`obesity')
                }
            }
            
            
            *------------------------------------------------------------
            * Decomposition-level estimates
            *------------------------------------------------------------
            foreach estimate_level in v190 parity bs parity_bs protein_q4 psu_od_besideshh_q4 {
                
                global binvars agebin rural less_edu noboy group `estimate_level'
                
                do "dofiles/00 resubmission/040 reweighting"
                
                levelsof `estimate_level', local(levels)
                
                foreach level in . `levels' {
                    
                    foreach group of numlist 1/5 {
                        
                        local underweight = .
						local proportion = .
                        
                        if "`level'" == "." {
                            sum underweight [aw=reweightingfxn] if preg==0 & group==`group'
							local proportion = 1
                        }
                        else {
                            sum underweight [aw=reweightingfxn] if preg==0 & group==`group' & `estimate_level'==`level'
                        }
                        
                        if r(N) > 0 {
                            local underweight = r(mean)
							
							if "`level'" != "." {
							sum `estimate_level'`level' if preg==1 & group==`group' [aw=v005]
							local proportion = r(mean)
							}
                        }
                        
                        post `decomplevel' (`iteration') ("`estimate_level'") ///
                            (`level') (`group') (`underweight') (`proportion')
                    }
                }
            }
        }
    }
    
    postclose `grouplevel'
    postclose `decomplevel'
    postclose `cutofflevel'
    
    di as result "Saved chunk `chunk_start' to `chunk_end'"
}





*============================================================
* 1. Append bootstrap chunks into final bootstrap files
*============================================================
local B = 1000
local chunk_size = 100 
do "$paths"

cap mkdir "data/results"

foreach level in grouplevel decomplevel cutofflevel {
    
    clear
    local first = 1
    
    forvalues chunk_start = 1(`chunk_size')`B' {
        
        local chunk_end = min(`chunk_start' + `chunk_size' - 1, `B')
        local f "data/bootstrap_chunks/`level'_`chunk_start'_`chunk_end'.dta"
        
        capture confirm file "`f'"
        if _rc {
            di as error "Missing file: `f'"
            continue
        }
        
        if `first' {
            use "`f'", clear
            local first = 0
        }
        else {
            append using "`f'"
        }
    }
    
    save "data/results/bootstrap_`level'_all.dta", replace
}



do "dofiles/00 resubmission/051 group level results"
do "dofiles/00 resubmission/052 decomposition level results"
do "dofiles/00 resubmission/053 cutoff level results"
