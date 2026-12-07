# Price Protection and Load Shifting in Shandong’s Retail Electricity Market

**Peng Guan** · Stata coding sample · Study period June 2026

When a customer moves electricity use from an evening peak to a cheaper hour, how much does the monthly bill fall? Under the four representative retail schedules examined here, the same change in consumption can also change the customer’s price-protection benchmark. The scripts calculate both amounts on the customer's hourly load profile and compare the final bill before and after the shift.

This repository contains the Stata code and a self-contained billing example. The full June analysis also uses customer records, market series and configuration files held separately.

## Where to start

| File | What to look for |
| --- | --- |
| [Monthly bills](code/stata/02_bills.do) | Each customer’s hourly charges are summed over the month. The code then takes the lower of the contractual charge and that customer's benchmark and reconciles the result with the recorded bill. |
| [Load-shifting scenarios](code/stata/03_scenarios.do) | Move a specified share of each day’s peak consumption, check that daily MWh are conserved, and recalculate both sides of the monthly cap. Aggregate savings per MWh moved are total savings divided by total MWh moved. |
| [Two-hour example](code/stata/00_tests.do) | Five assertions illustrate the monthly billing rule, a changing cap benchmark and a negative charge. The script constructs its own inputs. |

## Run the two-hour example

Open a fresh Stata 17 or later session, set the working directory to the folder containing this README, and run the command below. The example uses built-in Stata commands.

```stata
do "code/stata/00_tests.do"
```

The example assigns one MWh to each of two hours. Contract prices are 10 and 30 yuan/MWh, and benchmark prices are 30 and 10. Both monthly totals equal 40 yuan, so the capped charge is **40 yuan**. Taking the lower price separately in each hour would produce **20 yuan**. This is the distinction that the billing script checks. A successful run prints `Monthly minimum, moving benchmark, and negative-price fixtures passed`.

## Inputs to the full study

| Files expected by the scripts | Unit and role |
| --- | --- |
| `data/input/usage_hourly.dta` and `cohort.dta` in the same folder | Customer-hour electricity use in MWh, plus customer-level billing totals, contract codes and sample flags. The input audit checks for 24 hours per day and 720 hours per customer. |
| `data/input/market_15min.dta` | Spot prices in yuan/MWh and system load, wind and solar output in MW. Four quarter-hour observations form one hourly diagnostic series. |
| `data/input/reference_hourly.dta` | Official hourly retail and medium- and long-term reference prices. The retail reference series enters the cap calculation. |
| `data/input/contracts.csv`, `fees.csv` and `tou_hours.csv` in the same folder | The four representative schedules, fee components and time-of-use periods used in the billing calculations. |
| `config/numerical_settings.csv` and `config/scenarios.csv` | Numerical tolerances and move sizes used by the analysis, plus the share shifted and the rule for selecting receiving hours. |

## Full analysis workflow

With the original inputs in place, run `do master.do` from the project root in Stata 17 or later. The [master script](master.do) calls the modules below in order and writes the run log, tables and figures under `outputs/stata/`.

| Stage | Implementation |
| --- | --- |
| Validate inputs and check the cap arithmetic | [Input audit](code/stata/00_input_audit.do) and [billing checks](code/stata/00_tests.do) |
| Combine customer use, official hourly prices and system conditions | [Panel construction](code/stata/01_prepare.do) |
| Calculate baseline bills, simulate shifts and compare incentives with system conditions | [Bills](code/stata/02_bills.do), [scenarios](code/stata/03_scenarios.do) and [market alignment](code/stata/04_alignment.do) |
| Plot hourly contractual prices and savings for a 5% peak shift | [Baseline figures](code/stata/05_figures.do) |
| Compare bills with and without the cap, then vary how much electricity receiving hours can absorb | [Policy scenarios](code/stata/06_policy_counterfactuals.do) |
| Estimate price–net load associations with hour and date fixed effects and standard errors clustered by date | [Market regressions](code/stata/07_market_associations.do) |
| Plot the effect of the cap on savings and the sensitivity to receiving-hour capacity | [Policy figures](code/stata/08_policy_figures.do) |

## Reading the outputs

- `contract_summary.csv` reports monthly energy use, charges and the number of customers for whom the cap binds, by sample and contract.
- `scenario_summary.csv` reports energy moved, bill savings in yuan and savings per MWh moved. `scenario_conservation.csv` records the largest daily energy-balance error in each scenario.
- `cap_shift_summary.csv` compares savings under the same schedule with and without price protection. `market_associations.csv` reports regressions with one observation per market hour.

The load shifts are hypothetical and hold observed prices fixed. They measure the bill savings available under each schedule. The scenario that selects the cheapest eligible hours uses realized prices, so its savings are a hindsight comparison.
