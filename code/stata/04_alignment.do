use "outputs/stata/market_hourly.dta",clear
tempfile market coverage
save `market'
local states retail_negative spot_negative_mean spot_negative_any
foreach t in 20 25 30 {
    local states `states' high_renewable_`t' low_netload_`t' low_spot_`t' joint_`t'
}
local first=1
foreach st of local states {
    use `market',clear
    generate byte overlap=`st'==1 & fixed_valley==1
    generate byte one=1
    collapse (sum) n_hours=`st' n_valley_overlap=overlap valley_hours=fixed_valley total_hours=one
    generate double valley_coverage=n_valley_overlap/n_hours if n_hours>0
    generate double valley_precision=n_valley_overlap/valley_hours
    generate str32 state="`st'"
    if `first'==0 {
        append using `coverage'
    }
    save `coverage',replace
    local first=0
}
use `coverage',clear
export delimited using "outputs/stata/valley_coverage.csv",replace
* Client energy exposure includes every complete candidate curve, including holds.
use "outputs/stata/panel.dta",clear
local exposure_vars
foreach st in fixed_valley fixed_peak `states' {
    generate double `st'_share=q_mwh*`st'
    local exposure_vars `exposure_vars' `st'_share
}
collapse (sum) q_mwh `exposure_vars',by(client_id)
foreach v of local exposure_vars {
    replace `v'=`v'/q_mwh
}
merge 1:1 client_id using "outputs/stata/cohort.dta",keep(3) assert(2 3) nogen keepusing(contract_obs core_candidate extended_candidate main_single_point single_point curve_mwh)
keep client_id contract_obs core_candidate extended_candidate main_single_point single_point curve_mwh `exposure_vars'
sort client_id
export delimited using "outputs/stata/client_system_exposure.csv",replace
* Finite monthly-bill derivatives from actual same-day donor mixtures.
use "outputs/stata/panel.dta",clear
keep if sample_main==1
bysort client_id trade_date: egen double peakq=total(cond(fixed_peak==1,q_mwh,0))
foreach k in A B C D {
    generate double donor_`k'=q_mwh*fixed_peak*p_`k'
    bysort client_id trade_date: egen double source_`k'=total(donor_`k')
    replace source_`k'=source_`k'/peakq if peakq>0
    drop donor_`k'
}
generate double donor_cap=q_mwh*fixed_peak*cap_price
bysort client_id trade_date: egen double source_cap=total(donor_cap)
replace source_cap=source_cap/peakq if peakq>0
drop donor_cap
merge m:1 client_id using "outputs/stata/baseline_wide.dta",keep(3) assert(2 3) nogen keepusing(raw_A raw_B raw_C raw_D final_A final_B final_C final_D cap_cost)
keep if fixed_peak==0 & peakq>0
generate double move=min(move_limit,move_peak_fraction*peakq)
tempfile derivative_panel incentives
save `derivative_panel'
local first=1
foreach k in A B C D {
    use `derivative_panel',clear
    generate double gap=raw_`k'-cap_cost
    generate double unit_saving=-min(p_`k'-source_`k'+max(gap,0)/move,cap_price-source_cap+max(-gap,0)/move)
    generate byte positive=unit_saving>0.0000001
    collapse (count) n_clients=unit_saving (mean) mean_unit_saving=unit_saving positive_share=positive (median) median_unit_saving=unit_saving,by(trade_date hour)
    generate str1 contract="`k'"
    if `first'==0 {
        append using `incentives'
    }
    save `incentives',replace
    local first=0
}
use `incentives',clear
merge m:1 trade_date hour using "outputs/stata/market_hourly.dta",keep(3) assert(2 3) nogen keepusing(fixed_valley net_load_mw renewable_mw spot_mean4 retail_reference_yuan_mwh solar_negative_any low_netload_25 high_renewable_25)
rename retail_reference_yuan_mwh retail_reference
sort trade_date hour contract
export delimited using "outputs/stata/hourly_incentives.csv",replace
save `incentives',replace
* Each time-level observation enters once; clients are not independent price shocks.
tempname alignment_post
tempfile alignment
postfile `alignment_post' str1 contract str24 sample_hours double(n_hours mean_unit_saving corr_saving_negative_netload corr_saving_renewable) using `alignment',replace
foreach k in A B C D {
    foreach label in all no_negative_solar outside_valley low_netload {
        use `incentives',clear
        keep if contract=="`k'"
        if "`label'"=="no_negative_solar" keep if solar_negative_any==0
        if "`label'"=="outside_valley" keep if fixed_valley==0
        if "`label'"=="low_netload" keep if low_netload_25==1
        scalar alignment_n=_N
        quietly summarize mean_unit_saving,meanonly
        scalar alignment_mean=r(mean)
        generate double negative_netload=-net_load_mw
        scalar alignment_netload=.
        scalar alignment_renewable=.
        if _N>=2 {
            capture quietly correlate mean_unit_saving negative_netload
            if _rc==0 scalar alignment_netload=r(rho)
            capture quietly correlate mean_unit_saving renewable_mw
            if _rc==0 scalar alignment_renewable=r(rho)
        }
        post `alignment_post' ("`k'") ("`label'") (alignment_n) (alignment_mean) (alignment_netload) (alignment_renewable)
    }
}
postclose `alignment_post'
use `alignment',clear
sort contract sample_hours
export delimited using "outputs/stata/incentive_alignment.csv",replace
display "Independent Stata alignment and finite bill differences completed"
