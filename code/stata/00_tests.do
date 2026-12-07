* Hand-specified synthetic unit tests only. They never enter research tables.
clear
set obs 2
generate double q=1
generate double p=10 in 1
replace p=30 in 2
generate double cap_p=30 in 1
replace cap_p=10 in 2
generate double raw=q*p
generate double cap=q*cap_p
quietly summarize raw, meanonly
scalar fixture_raw=r(sum)
quietly summarize cap, meanonly
scalar fixture_cap=r(sum)
assert min(fixture_raw,fixture_cap)==40
generate double wrong=q*min(p,cap_p)
quietly summarize wrong,meanonly
assert r(sum)==20
assert min(100,20)==20
assert min(100,30)==30
assert min(-20,10)==-20
display "Monthly minimum, moving benchmark, and negative-price fixtures passed"
