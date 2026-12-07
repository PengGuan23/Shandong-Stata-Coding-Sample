* Fail before aggregation if a required value is absent.
use "data/input/usage_hourly.dta",clear
isid client_id trade_date hour
assert inrange(hour,1,24) & !missing(hour)
assert !missing(q_mwh) & q_mwh>=0
generate double audit_date=daily(trade_date,"YMD")
assert inrange(audit_date,td(01jun2026),td(30jun2026))
bysort client_id: assert _N==720
bysort client_id trade_date: assert _N==24
use "data/input/reference_hourly.dta",clear
isid trade_date hour
assert _N==720
assert !missing(retail_reference_yuan_mwh,midterm_reference_yuan_mwh)
assert inrange(hour,1,24)
use "data/input/cohort.dta",clear
isid client_id
* N and O are documented unknown/other schedules in the union inventory.
assert inlist(contract_obs,"A","B","C","D","N","O","")
assert !missing(curve_mwh,bill_mwh,bill_energy,bill_cap_adj,bill_penalty) if main_single_point==1
assert n_points==1 & q_match==1 & has_complete==1 if main_single_point==1
import delimited using "data/input/contracts.csv",clear varnames(1) case(preserve) asdouble
isid contract
assert _N==4
assert cap_enabled==1 & deviation_penalty==0
assert !missing(fixed_adj)
assert effective_start<="2026-06-01" & effective_end>="2026-06-30"
import delimited using "data/input/fees.csv",clear varnames(1) case(preserve) asdouble
assert _N==1
assert !missing(fee_yuan_mwh,uplift_yuan_mwh)
display "Required inputs, frozen June grid, representative terms and primary-sample flags checked"
