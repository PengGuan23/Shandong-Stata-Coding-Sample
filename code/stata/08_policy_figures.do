import delimited using "outputs/stata/cap_shift_summary.csv",clear varnames(1) case(preserve) asdouble
keep if sample=="main" & contract=="A"
graph bar unit_uncapped unit_capped,over(scenario) title("Monthly cap and timing incentives") ytitle("Yuan per moved MWh") legend(order(1 "Without cap" 2 "With cap")) graphregion(color(white))
graph export "outputs/stata/cap_and_incentives.png",replace width(2000)
graph export "outputs/stata/cap_and_incentives.pdf",replace
import delimited using "outputs/stata/capacity_summary.csv",clear varnames(1) case(preserve) asdouble
keep if sample=="main" & inlist(contract,"A","B")
twoway (connected unit_saving kappa if contract=="A") (connected unit_saving kappa if contract=="B"),title("Assumed receiver headroom sensitivity") xtitle("Headroom as fraction of observed receiver MWh") ytitle("Yuan per moved MWh") legend(order(1 "A" 2 "B")) graphregion(color(white))
graph export "outputs/stata/headroom_sensitivity.png",replace width(2000)
graph export "outputs/stata/headroom_sensitivity.pdf",replace
