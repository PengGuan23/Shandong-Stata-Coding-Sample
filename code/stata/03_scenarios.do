import delimited using "config/scenarios.csv",clear varnames(1) case(preserve) asdouble
local nsc=_N
forvalues j=1/`nsc' {
    local sc`j'=scenario[`j']
    local frac`j'=shift_fraction[`j']
    local target`j'=target_kind[`j']
}
tempfile allsc allprofiles
tempname conservation_post
tempfile conservation
postfile `conservation_post' str24 scenario double(daily_conservation_max_mwh minimum_shifted_mwh) using `conservation',replace
local first=1
forvalues j=1/`nsc' {
    local sc="`sc`j''"
    local frac=`frac`j''
    use "outputs/stata/panel.dta",clear
    keep if sample_expanded==1
    bysort client_id trade_date: egen double peak_mwh=total(cond(fixed_peak==1,q_mwh,0))
    generate byte target=fixed_valley
    if "`target`j''"=="hindsight" {
        replace target=hindsight_target
    }
    generate double delta=-`frac'*q_mwh*fixed_peak+`frac'*peak_mwh*target/5
    generate double q_new=q_mwh+delta
    assert q_new>=-0.000000000001
    bysort client_id trade_date: egen double sum_delta=total(delta)
    assert abs(sum_delta)<0.000000001
    bysort client_id trade_date: egen double base_day=total(q_mwh)
    bysort client_id trade_date: egen double shifted_day=total(q_new)
    generate double conservation_error=abs(shifted_day-base_day)
    quietly summarize conservation_error,meanonly
    scalar max_conservation_error=r(max)
    assert max_conservation_error<0.000000001
    quietly summarize q_new,meanonly
    post `conservation_post' ("`sc'") (max_conservation_error) (r(min))
    generate double moved=cond(target==1,delta,0)
    * System diagnostics aggregate the actual origin and destination increments.
    preserve
    tempfile thisprofiles
    save `thisprofiles'
    local pf=1
    foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
        use `thisprofiles',clear
        keep if sample_`sm'==1
        collapse (sum) delta_mwh=delta base_mwh=q_mwh,by(trade_date hour)
        generate str24 sample="`sm'"
        generate str24 scenario="`sc'"
        if `first'==0 | `pf'==0 {
            append using `allprofiles'
        }
        save `allprofiles',replace
        local pf=0
    }
    restore
    generate double cap_amount=q_new*cap_price
    foreach k in A B C D {
        generate double raw_`k'=q_new*p_`k'
    }
    drop q_mwh
    collapse (sum) q_mwh=q_new moved_mwh=moved cap_cost=cap_amount raw_A raw_B raw_C raw_D,by(client_id)
    replace raw_B=cap_cost
    merge 1:1 client_id using "outputs/stata/cohort.dta",keep(3) assert(2 3) nogen
    foreach k in A B C D {
        generate double final_`k'=min(raw_`k',cap_cost)
        generate double adj_`k'=final_`k'-raw_`k'
        generate byte bind_`k'=raw_`k'>cap_cost+0.00000001
    }
    reshape long raw_ final_ adj_ bind_,i(client_id) j(contract) string
    rename (raw_ final_ adj_ bind_) (raw_cost final_cost cap_adjustment cap_binding)
    generate str24 scenario="`sc'"
    tempfile shifted
    save `shifted'
    use "outputs/stata/baseline_bills.dta",clear
    keep client_id contract raw_cost final_cost cap_cost
    rename (raw_cost final_cost cap_cost) (base_raw base_final base_cap)
    tempfile base
    save `base'
    use `shifted',clear
    merge m:1 client_id contract using `base',keep(3) assert(2 3) nogen
    generate double raw_saved=base_raw-raw_cost
    generate double saved=base_final-final_cost
    generate double unit_saving=saved/moved_mwh if moved_mwh>0
    if `first'==0 {
        append using `allsc'
    }
    save `allsc',replace
    local first=0
}
postclose `conservation_post'
preserve
use `conservation',clear
export delimited using "outputs/stata/scenario_conservation.csv",replace
restore
use `allsc',clear
sort client_id scenario contract
save "outputs/stata/scenario_results.dta",replace
export delimited using "outputs/stata/scenario_results.csv",replace
generate byte with_peak=moved_mwh>0
generate byte negative_saving=saved< -0.0000001
tempfile summaries
local first=1
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    preserve
    keep if sample_`sm'==1
    collapse (count) n_clients=saved (sum) n_with_peak=with_peak moved_mwh total_saved=saved total_raw_saved=raw_saved n_cap_binding=cap_binding n_negative_saving=negative_saving (mean) mean_unit_saving=unit_saving,by(scenario contract)
    generate double weighted_unit_saving=total_saved/moved_mwh if moved_mwh>0
    generate str24 sample="`sm'"
    if `first'==0 {
        append using `summaries'
    }
    save `summaries',replace
    local first=0
    restore
}
use `summaries',clear
sort sample scenario contract
export delimited using "outputs/stata/scenario_summary.csv",replace
use `allprofiles',clear
sort sample scenario trade_date hour
export delimited using "outputs/stata/shift_hourly_profiles.csv",replace
merge m:1 trade_date hour using "outputs/stata/market_hourly.dta",assert(3) nogen
generate double added=max(delta_mwh,0)
generate double removed=max(-delta_mwh,0)
generate double target_netload=added*net_load_mw
generate double source_netload=removed*net_load_mw
generate double target_renewable=added*renewable_mw
generate double source_renewable=removed*renewable_mw
generate double target_low_netload_share=added*low_netload_25
generate double target_spot_mean4=added*spot_mean4
generate double source_spot_mean4=removed*spot_mean4
collapse (sum) moved_mwh=added target_netload source_netload target_renewable source_renewable target_low_netload_share target_spot_mean4 source_spot_mean4,by(sample scenario)
foreach v in target_netload source_netload target_renewable source_renewable target_low_netload_share target_spot_mean4 source_spot_mean4 {
    replace `v'=`v'/moved_mwh if moved_mwh>0
}
export delimited using "outputs/stata/shift_system_summary.csv",replace
