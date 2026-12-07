use "outputs/stata/panel.dta",clear
preserve
use "outputs/stata/market_hourly.dta",clear
quietly summarize retail_reference_yuan_mwh,meanonly
scalar common_reference_mean=r(mean)
restore
generate double cap_amount=q_mwh*cap_price
generate double ref_amount=q_mwh*retail_reference_yuan_mwh
foreach k in A B C D {
    generate double raw_`k'=q_mwh*p_`k'
}
collapse (sum) q_mwh raw_A raw_B raw_C raw_D cap_cost=cap_amount ref_cost=ref_amount,by(client_id)
* B and the cap benchmark use the identical declared price schedule.
replace raw_B=cap_cost
merge 1:1 client_id using "outputs/stata/cohort.dta",keep(3) assert(2 3) nogen
foreach k in A B C D {
    generate double final_`k'=min(raw_`k',cap_cost)
    generate double adj_`k'=final_`k'-raw_`k'
    generate double avg_`k'=final_`k'/q_mwh
    generate byte bind_`k'=raw_`k'>cap_cost+0.00000001
}
assert final_A<=final_B+0.0000001
assert abs(final_C-final_B-addon_C*q_mwh)<0.000001
assert abs(final_D-final_B-addon_D*q_mwh)<0.000001
save "outputs/stata/baseline_wide.dta",replace
reshape long raw_ final_ adj_ avg_ bind_,i(client_id) j(contract) string
rename (raw_ final_ adj_ avg_ bind_) (raw_cost final_cost cap_adjustment avg_price cap_binding)
generate byte pooled_estimate=single_point==0
generate double common_reference=common_reference_mean
generate double timing_component=ref_cost/q_mwh-common_reference
generate double fee_component=fee
generate double uplift_component=uplift
generate double contract_component=(raw_cost-ref_cost)/q_mwh-fee_component-uplift_component
generate double cap_component=cap_adjustment/q_mwh
assert abs(common_reference+timing_component+fee_component+uplift_component+contract_component+cap_component-avg_price)<0.00000001
sort client_id contract
save "outputs/stata/baseline_bills.dta",replace
export delimited using "outputs/stata/baseline_bills.csv",replace
preserve
keep if contract==contract_obs
generate double energy_residual=raw_cost-bill_energy
generate double cap_residual=cap_adjustment-bill_cap_adj
generate double final_residual=final_cost-bill_energy-bill_penalty-bill_cap_adj
generate byte within_five_cents=abs(energy_residual)<=bill_display_diagnostic
generate str24 reconciliation_scope=cond(single_point==1,"single_point_curve","pooled_point_estimate")
export delimited using "outputs/stata/bill_reconciliation.csv",replace
restore
tempfile summaries
local first=1
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    preserve
    keep if sample_`sm'==1
    collapse (count) n_clients=final_cost (sum) total_mwh=q_mwh total_final=final_cost total_raw=raw_cost total_cap_adjustment=cap_adjustment n_cap_binding=cap_binding (mean) mean_price=avg_price (median) median_price=avg_price,by(contract)
    generate double weighted_price=total_final/total_mwh
    generate str24 sample="`sm'"
    if `first'==0 {
        append using `summaries'
    }
    save `summaries',replace
    local first=0
    restore
}
use `summaries',clear
sort sample contract
export delimited using "outputs/stata/contract_summary.csv",replace
