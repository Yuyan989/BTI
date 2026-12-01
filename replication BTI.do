clear all
version 18


* --------------------------
* Define relative path globals
* "." refers to the current working directory: Replication_Callback
* --------------------------
global root "."
global raw    "$root/raw"
global process "$root/process"
global output "$root/output"

* Create subfolders automatically if missing
foreach folder in raw process output {
    capture mkdir "$root/`folder'"
}


use "raw/policy_time.dta",clear  
merge 1:n bank_name using "raw/bank_data.dta"   
drop if _merge==1
drop _merge
merge n:1 bank_name using  "raw/delete_bank.dta"
drop if _merge==3  
drop _merge
merge 1:1 bank_name year using "raw/CNDRS.dta"
drop if _merge==2
drop _merge
drop if bank_name==""
save "$root/process/combined_date.dta",replace

********************************

*  Data compliance processing  *

********************************


use  "$root/process/combined_date.dta",clear
*  Generate the policy shock variable                                      
gen t=0
replace t=1 if year>=policy_ori & policy_ori<=.
egen treat = max(t), by(bank_name)
gen DID=treat*t

*Samples with missing main variables were deleted
drop if ZSCORE==.
drop if Size==.
drop if CIR==.
drop if CAR==.
drop if Loan_ratio==.
drop if Profit==.
drop if LLP==.
*Provinces with a small number of sample observations are deleted
drop if province=="西藏自治区"
drop if province=="海南省"
*Delete rural banks
drop if strmatch(bank_name, "*村镇*")   //删除村镇银行

*Generation of variables and Data Audit
summarize ZSCORE DID $xlist //to ensure no missing value in panel

gen ownership=1   //SOE
replace ownership=0 if nature=="中外合资企业" | nature=="民营企业" | nature=="公众企业"  //Others

gen above_mark=0
bys year:egen  median_mark=median(marketization)
replace above_mark=1 if marketization>=median_mark

tab ownership above_mark // to ensure 1 + 0 = 3384 obs

egen city1 = group(city)
egen id = group(bank_name)

*Winsorization of main variables
global xlist  "  Size    CIR   CAR   Loan_ratio   LLP  Profit  "

winsor2 ZSCORE  $xlist  , replace cuts(1 99)

save  "$root/process/reg_data.dta",replace

					 *****************************************

                     ******   Empirical analysis   ***********

                     *****************************************

 
use "$root/process/reg_data.dta",clear

cd "$root/output/"

global xlist  "Size CIR CAR Loan_ratio LLP Profit"
summarize ZSCORE DID $xlist

******   Table 1. Summary statistics  ***********

logout,save(Table1.doc) word replace:tabstat  ZSCORE DID  $xlist, stat(count mean sd max min) col(stat)  format(%10.2f)

********   table 2. Analysis of correlation ***********

asdoc pwcorr ZSCORE DID $xlist, star(all) replace   title("Correlation_coefficient") save(Table2.doc)


*********   Table 3. Basic regression  ***********  


reghdfe ZSCORE  DID
outreg2 using Table3.doc,replace tstat bdec(4) tdec(4) rdec(4) ctitle(ZSCORE)  keep(DID $xlist) addtext(bank fe, no, year fe, no, city*year fe, no)

reghdfe ZSCORE  DID ,  absorb( i.year) cluster (i.year#i.city1)
outreg2 using Table3.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle(ZSCORE)  keep(DID $xlist ) addtext(bank fe, no, year fe, yes, city*year fe, no)

reghdfe ZSCORE   DID  ,  absorb( i.year#city1) cluster (i.year#city1 )
outreg2 using Table3.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle(ZSCORE)  keep(DID $xlist ) addtext(bank fe, no, year fe, no, city*year fe, yes)

*********  Add pricise controls ***********  
reghdfe ZSCORE DID $xlist,  absorb( i.year#city1) cluster (i.year#city1)
outreg2 using Table3.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle(ZSCORE)  keep(DID $xlist ) addtext(bank fe, no, year fe, no, city*year fe, yes)

reghdfe ZSCORE  DID $xlist,  absorb(i.id i.year#city1) cluster (i.year#i.city1)
outreg2 using Table3.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle(ZSCORE)  keep(DID $xlist ) addtext(bank fe, yes, year fe, no, city*year fe, yes)


*****   Table 4. Cross-sectional Analysis following Original Method ****** 
reghdfe ZSCORE DID  $xlist if ownership==0, absorb( i.id i.city1#i.year)  cluster (city1#i.year)
outreg2 using Table4.doc,replace tstat bdec(4) tdec(4) rdec(4) ctitle("Private banks")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)
reghdfe ZSCORE DID $xlist if ownership==1, absorb( i.id i.city1#i.year)  cluster (city1#i.year)
outreg2 using Table4.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle("State-owned banks")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)
 
 
reghdfe ZSCORE DID $xlist if listed=="yes", absorb( i.id i.city1#i.year)  cluster (city1#i.year)
outreg2 using Table4.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle("listed")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)
reghdfe ZSCORE DID $xlist if listed=="no", absorb( i.id i.city1#i.year)  cluster (city1#i.year)
outreg2 using Table4.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle("unlisted")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)

reghdfe ZSCORE DID $xlist if above_mark==0, absorb( i.id i.city1#i.year)  cluster (city1#i.year) //inconsistent with original version
outreg2 using Table4.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle("low")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)
reghdfe ZSCORE DID $xlist if above_mark==1, absorb( i.id i.city1#i.year)  cluster (city1#i.year) //inconsistent with original version
outreg2 using Table4.doc,append tstat bdec(4) tdec(4) rdec(4) ctitle("high")  keep(DID  $xlist ) addtext(bank fe, yes,city*year fe, yes)

 *****   Table 5. Cross-sectional Analysis Interaction Method ******

* 1. Ownership
gen DID_state = DID * ownership

reghdfe ZSCORE DID DID_state $xlist, absorb(i.id i.city1#i.year) cluster(city1#i.year)
estimates store pooled_state

lincom DID + DID_state
test DID_state

outreg2 using Table5.doc, replace tstat bdec(4) tdec(4) rdec(4) ctitle("Pooled_state") ///
 keep(DID DID_state $xlist) addtext(bank fe, yes,city*year fe, yes)

* 2. Listed vs Unlisted
gen listed_dum = .
replace listed_dum = 1 if listed == "yes"
replace listed_dum = 0 if listed == "no"
gen DID_listed = DID * listed_dum

reghdfe ZSCORE DID DID_listed $xlist, absorb(i.id i.city1#i.year) cluster(city1#i.year)
estimates store pooled_listed

lincom DID + DID_listed
test DID_listed //insignificant

outreg2 using Table5.doc, append tstat bdec(4) tdec(4) rdec(4) ctitle("Pooled_listed") ///
 keep(DID DID_listed $xlist) addtext(bank fe, yes,city*year fe, yes)

* 3. Above-mark (above_mark == 0 vs == 1)
gen DID_am = DID * above_mark

reghdfe ZSCORE DID DID_am $xlist, absorb(i.id i.city1#i.year) cluster(city1#i.year)
estimates store pooled_am

lincom DID + DID_am
test DID_am //insignificant

outreg2 using Table5.doc, append tstat bdec(4) tdec(4) rdec(4) ctitle("Pooled_am") ///
 keep(DID DID_am $xlist) addtext(bank fe, yes,city*year fe, yes)


********* END *********** 