* Native Stata graphs are separate from the Python figures.
use "outputs/stata/market_hourly.dta",clear
collapse (mean) p_A p_B p_C p_D,by(hour)
twoway (line p_A hour,lcolor(navy)) (line p_B hour,lcolor(teal)) (line p_C hour,lcolor(orange)) (line p_D hour,lcolor(cranberry)), title("Contractual energy prices") subtitle("Clock-hour means, June 2026; before monthly cap") xtitle("Interval-end hour") ytitle("Yuan/MWh") legend(order(1 "A" 2 "B" 3 "C" 4 "D")) graphregion(color(white))
graph export "outputs/stata/contract_prices.png",replace width(1800)
graph export "outputs/stata/contract_prices.pdf",replace
import delimited using "outputs/stata/scenario_summary.csv",clear varnames(1) case(preserve) asdouble
keep if sample=="main" & scenario=="clock_05"
graph bar weighted_unit_saving,over(contract) title("Five-percent peak-energy shift") subtitle("Primary sample; monthly cap recomputed") ytitle("Yuan saved per moved MWh") graphregion(color(white))
graph export "outputs/stata/clock_shift.png",replace width(1800)
graph export "outputs/stata/clock_shift.pdf",replace
