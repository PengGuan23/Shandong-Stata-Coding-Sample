* Use official built-in commands and explicit double precision.
import delimited using "config/numerical_settings.csv", clear varnames(1) case(preserve) asdouble
quietly summarize value if setting=="marginal_move_max_mwh",meanonly
scalar move_limit=r(mean)
quietly summarize value if setting=="marginal_move_max_peak_fraction",meanonly
scalar move_peak_fraction=r(mean)
quietly summarize value if setting=="bill_display_diagnostic_yuan",meanonly
scalar bill_display_diagnostic=r(mean)
import delimited using "data/input/fees.csv", clear varnames(1) case(preserve) asdouble
scalar fee=fee_yuan_mwh[1]
scalar uplift=uplift_yuan_mwh[1]
import delimited using "data/input/contracts.csv", clear varnames(1) case(preserve) asdouble
foreach k in B C D {
    quietly summarize fixed_adj if contract=="`k'",meanonly
    assert r(N)==1
    scalar addon_`k'=r(mean)
}
import delimited using "data/input/tou_hours.csv",clear varnames(1) case(preserve) asdouble
tempfile tou
save `tou'
use "data/input/market_15min.dta",clear
isid trade_date slot
assert _N==2880
bysort trade_date: assert _N==96
assert !missing(spot96_yuan_mwh,load_mw,wind_mw,solar_mw,renewable_mw)
assert abs(wind_mw+solar_mw-renewable_mw)<0.000001
generate byte hour=ceil(slot/4)
generate byte neg_quarter=spot96_yuan_mwh<0
generate byte solar_negative_any=solar_mw<0
collapse (mean) spot_mean4=spot96_yuan_mwh neg_quarter_share=neg_quarter load_mw wind_mw solar_mw renewable_mw (max) solar_negative_any,by(trade_date hour)
merge 1:1 trade_date hour using "data/input/reference_hourly.dta",assert(3) nogen
merge m:1 hour using `tou',assert(3) nogen
assert _N==720
assert !missing(retail_reference_yuan_mwh,midterm_reference_yuan_mwh,fixed_tou_price,fixed_peak,fixed_valley)
generate double cap_price=retail_reference_yuan_mwh+fee+uplift
generate double p_A=fixed_tou_price
foreach k in B C D {
    generate double p_`k'=cap_price+addon_`k'
}
generate double net_load_mw=load_mw-renewable_mw
generate byte retail_negative=retail_reference_yuan_mwh<0
generate byte spot_negative_mean=spot_mean4<0
generate byte spot_negative_any=neg_quarter_share>0
tempname cutoff_post
tempfile cutoffs
postfile `cutoff_post' str16 state double(tail_share cutoff observations) using `cutoffs',replace
foreach t in 20 25 30 {
    local lower=`t'/100
    local upper=1-`lower'
    sort renewable_mw trade_date hour
    local j=ceil(_N*`upper')
    scalar cut_renewable=renewable_mw[`j']
    post `cutoff_post' ("high_renewable") (`lower') (cut_renewable) (_N)
    generate byte high_renewable_`t'=renewable_mw>=cut_renewable
    sort net_load_mw trade_date hour
    local j=ceil(_N*`lower')
    scalar cut_netload=net_load_mw[`j']
    post `cutoff_post' ("low_netload") (`lower') (cut_netload) (_N)
    generate byte low_netload_`t'=net_load_mw<=cut_netload
    sort spot_mean4 trade_date hour
    local j=ceil(_N*`lower')
    scalar cut_spot=spot_mean4[`j']
    post `cutoff_post' ("low_spot") (`lower') (cut_spot) (_N)
    generate byte low_spot_`t'=spot_mean4<=cut_spot
    generate byte joint_`t'=high_renewable_`t' & low_netload_`t'
}
postclose `cutoff_post'
preserve
use `cutoffs',clear
generate str16 quantile_rule="nearest_rank"
export delimited using "outputs/stata/state_thresholds.csv",replace
restore
generate byte eligible_target=fixed_peak==0
gsort trade_date -eligible_target retail_reference_yuan_mwh hour
by trade_date: generate byte hindsight_target=eligible_target & _n<=5
drop eligible_target
sort trade_date hour
save "outputs/stata/market_hourly.dta",replace
export delimited using "outputs/stata/market_hourly.csv",replace
use "data/input/cohort.dta",clear
isid client_id
generate byte sample_main=main_single_point==1
generate byte sample_core_all=core_candidate==1
generate byte sample_expanded=core_candidate==1 | extended_candidate==1
generate byte sample_expanded_single=sample_expanded & single_point==1
generate byte sample_main_ge1=sample_main & curve_mwh>=1 & !missing(curve_mwh)
generate byte sample_main_ge10=sample_main & curve_mwh>=10 & !missing(curve_mwh)
generate byte sample_expanded_rel001=core_candidate==1 | (extended_candidate==1 & abs(rel_qty_diff)<=0.001)
save "outputs/stata/cohort.dta",replace
use "data/input/usage_hourly.dta",clear
isid client_id trade_date hour
bysort client_id: assert _N==720
assert q_mwh>=0 & !missing(q_mwh)
merge m:1 client_id using "outputs/stata/cohort.dta",keep(3) assert(2 3) nogen
merge m:1 trade_date hour using "outputs/stata/market_hourly.dta",assert(3) nogen
sort client_id trade_date hour
save "outputs/stata/panel.dta",replace
* Counts refer to included candidate curves, as in the Python array boundary.
preserve
tempname sample_post
tempfile sample_counts
postfile `sample_post' str24 sample double n_clients using `sample_counts',replace
egen byte client_tag=tag(client_id)
foreach sm in main core_all expanded expanded_single main_ge1 main_ge10 expanded_rel001 {
    quietly count if client_tag==1 & sample_`sm'==1
    post `sample_post' ("`sm'") (r(N))
}
postclose `sample_post'
use `sample_counts',clear
export delimited using "outputs/stata/sample_counts.csv",replace
restore
