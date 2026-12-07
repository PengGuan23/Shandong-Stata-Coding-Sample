* Exploratory associations only. One observation per market hour.
* Hour/date fixed effects, date-clustered CR1 standard errors, t(G-1) inference.
tempname rp
tempfile regressions
postfile `rp' str24 outcome str24 sample_hours double(coef se t p ci_low ci_high n n_clusters df rank) using `regressions',replace
foreach label in all no_negative_solar {
    foreach outcome in retail_reference spot_mean4 {
        use "outputs/stata/market_hourly.dta",clear
        if "`label'"=="no_negative_solar" keep if solar_negative_any==0
        generate double day=daily(trade_date,"YMD")
        generate double net_load_gw=net_load_mw/1000
        local y="`outcome'"
        if "`outcome'"=="retail_reference" local y="retail_reference_yuan_mwh"
        assert !missing(`y',net_load_gw,hour,day)
        isid trade_date hour
        quietly regress `y' c.net_load_gw i.hour i.day,vce(cluster day)
        scalar beta=_b[net_load_gw]
        scalar se_beta=_se[net_load_gw]
        scalar t_beta=beta/se_beta
        scalar p_beta=2*ttail(e(df_r),abs(t_beta))
        scalar crit=invttail(e(df_r),0.025)
        post `rp' ("`outcome'") ("`label'") (beta) (se_beta) (t_beta) (p_beta) (beta-crit*se_beta) (beta+crit*se_beta) (e(N)) (e(N_clust)) (e(df_r)) (e(rank))
    }
}
postclose `rp'
use `regressions',clear
export delimited using "outputs/stata/market_associations.csv",replace
