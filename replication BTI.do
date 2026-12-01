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