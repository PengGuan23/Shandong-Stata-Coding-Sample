* Fixed-price rule counterfactuals. No behavioural treatment effect is claimed.
use "outputs/stata/baseline_bills.dta",clear
keep client_id contract q_mwh raw_cost cap_cost final_cost cap_binding sample_*
rename (raw_cost final_cost) (uncapped_bill capped_bill)
generate double cap_relief=uncapped_bill-capped_bill
assert cap_relief>=-0.0000001
assert abs(cap_relief-max(uncapped_bill-cap_cost,0))<0.000001
export delimited using "outputs/stata/cap_counterfactual_results.csv",replace
tempfile caprows capsumm
save `caprows'
local first=1
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    use `caprows',clear
    keep if sample_`sm'==1
    collapse (count) n_clients=capped_bill (sum) total_mwh=q_mwh uncapped_bill capped_bill cap_relief n_binding=cap_binding (mean) mean_relief=cap_relief (median) median_relief=cap_relief,by(contract)
    generate double relief_per_mwh=cap_relief/total_mwh
    generate str24 sample="`sm'"
    if `first'==0 append using `capsumm'
    save `capsumm',replace
    local first=0
}
export delimited using "outputs/stata/cap_counterfactual_summary.csv",replace
use "outputs/stata/scenario_results.dta",clear
keep client_id contract scenario q_mwh moved_mwh base_raw base_cap base_final raw_cost cap_cost final_cost raw_saved saved sample_*
rename (raw_saved saved) (uncapped_saving capped_saving)
generate double cap_effect_on_saving=capped_saving-uncapped_saving
generate double unit_effect=cap_effect_on_saving/moved_mwh if moved_mwh>0
generate byte before_binding=base_raw>base_cap+0.00000001
generate byte after_binding=raw_cost>cap_cost+0.00000001
generate str3 transition=string(before_binding,"%1.0f")+"_"+string(after_binding,"%1.0f")
export delimited using "outputs/stata/cap_shift_results.csv",replace
foreach tr in 0_0 0_1 1_0 1_1 {
    generate byte n_`tr'=transition=="`tr'"
}
tempfile shiftrows shiftsumm
save `shiftrows'
local first=1
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    use `shiftrows',clear
    keep if sample_`sm'==1
    collapse (count) n_clients=capped_saving (sum) moved_mwh capped_saving uncapped_saving cap_effect_on_saving n_0_0 n_0_1 n_1_0 n_1_1,by(scenario contract)
    generate double unit_capped=capped_saving/moved_mwh if moved_mwh>0
    generate double unit_uncapped=uncapped_saving/moved_mwh if moved_mwh>0
    generate double unit_effect=cap_effect_on_saving/moved_mwh if moved_mwh>0
    assert n_0_0+n_0_1+n_1_0+n_1_1==n_clients
    generate str24 sample="`sm'"
    if `first'==0 append using `shiftsumm'
    save `shiftsumm',replace
    local first=0
}
export delimited using "outputs/stata/cap_shift_summary.csv",replace
* Assumed receiver headroom is kappa times that hour's observed MWh.
* It is a sensitivity parameter, not a measured production or equipment limit.
tempfile allcapacity
local first=1
foreach kap in 0.10 0.25 0.50 {
    use "outputs/stata/panel.dta",clear
    keep if sample_expanded==1
    assert !missing(q_mwh,cap_price,p_A,p_B,p_C,p_D)
    bysort client_id trade_date: egen double peakq=total(q_mwh*fixed_peak)
    bysort client_id trade_date: egen double valleyq=total(q_mwh*fixed_valley)
    generate double requested_day=0.05*peakq
    generate double moved_day=min(requested_day,`kap'*valleyq)
    generate double removed_rate=cond(peakq>0,moved_day/peakq,0)
    generate double added_rate=cond(valleyq>0,moved_day/valleyq,0)
    generate double delta=-q_mwh*fixed_peak*removed_rate+q_mwh*fixed_valley*added_rate
    generate double q_new=q_mwh+delta
    assert q_new>=-0.000000000001
    assert delta<=`kap'*q_mwh*fixed_valley+0.000000001
    bysort client_id trade_date: egen double delta_day=total(delta)
    assert abs(delta_day)<0.000000001
    generate double requested_piece=0.05*q_mwh*fixed_peak
    generate double moved_piece=max(delta,0)
    generate double cap_amount=q_new*cap_price
    foreach k in A B C D {
        generate double raw_`k'=q_new*p_`k'
    }
    collapse (sum) q_mwh requested_mwh=requested_piece moved_mwh=moved_piece cap_cost=cap_amount raw_A raw_B raw_C raw_D,by(client_id)
    replace raw_B=cap_cost
    foreach k in A B C D {
        generate double final_`k'=min(raw_`k',cap_cost)
    }
    keep client_id q_mwh requested_mwh moved_mwh final_*
    reshape long final_,i(client_id) j(contract) string
    rename final_ final_cost
    tempfile shifted base
    save `shifted'
    use "outputs/stata/baseline_bills.dta",clear
    keep client_id contract final_cost
    rename final_cost base_final
    save `base'
    use `shifted',clear
    merge 1:1 client_id contract using `base',keep(3) assert(2 3) nogen
    generate double saved=base_final-final_cost
    generate double unit_saving=saved/moved_mwh if moved_mwh>0
    generate double kappa=`kap'
    assert moved_mwh<=requested_mwh+0.000000001
    if `first'==0 append using `allcapacity'
    save `allcapacity',replace
    local first=0
}
use `allcapacity',clear
export delimited using "outputs/stata/capacity_results.csv",replace
merge m:1 client_id using "outputs/stata/cohort.dta",keep(3) assert(2 3) nogen keepusing(sample_*)
generate byte zero_receiving=requested_mwh>0 & moved_mwh==0
tempfile capacityrows capacitysumm
save `capacityrows'
local first=1
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    use `capacityrows',clear
    keep if sample_`sm'==1
    collapse (count) n_clients=saved (sum) requested_mwh moved_mwh total_saved=saved n_zero_receiving=zero_receiving,by(kappa contract)
    generate double served_fraction=moved_mwh/requested_mwh if requested_mwh>0
    generate double unit_saving=total_saved/moved_mwh if moved_mwh>0
    generate str24 sample="`sm'"
    if `first'==0 append using `capacitysumm'
    save `capacitysumm',replace
    local first=0
}
export delimited using "outputs/stata/capacity_summary.csv",replace
