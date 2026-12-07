* Anonymous June 2026 contract replication. Stata 17 or later. No add-ons.
version 17.0
clear all
set more off
set varabbrev off
set type double
args project_root
if `"`project_root'"' != "" {
    cd `"`project_root'"'
}
confirm file "data/input/usage_hourly.dta"
capture mkdir outputs
capture mkdir outputs/stata
* Remove the previous completion receipt before any new calculation starts.
* A failed/partial rerun must not look like a completed independent replication.
capture erase "outputs/stata/run_status.csv"
capture log close _all
log using "outputs/stata/run.log", text replace
display "Running independent Stata calculations from anonymous base data"
do "code/stata/00_input_audit.do"
do "code/stata/00_tests.do"
do "code/stata/01_prepare.do"
do "code/stata/02_bills.do"
do "code/stata/03_scenarios.do"
do "code/stata/04_alignment.do"
do "code/stata/05_figures.do"
do "code/stata/06_policy_counterfactuals.do"
do "code/stata/07_market_associations.do"
do "code/stata/08_policy_figures.do"
clear
set obs 1
generate byte completed=1
generate byte comparison_schema_version=3
generate byte expected_table_count=22
generate str40 completed_at=c(current_date)+" "+c(current_time)
export delimited using "outputs/stata/run_status.csv",replace
display "Stata calculations finished. Run Python code/python/compare_stata.py next."
log close
