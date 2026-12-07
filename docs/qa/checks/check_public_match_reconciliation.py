"""QA pure public-data oracle checks; no HTTP/database/command execution."""
import copy
import importlib.util
import sys
from pathlib import Path
spec=importlib.util.spec_from_file_location("session_oracle",Path(sys.argv[1]))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
before={"career":{"id":1,"version":3}}
command={"fixture_index":-4,"starting":list(range(11)),"bench":list(range(11,16)),"tactics":{"positioning":"stay-back"},"formation":"4-4-2"}
fixture={"date":"2026-01-01","home_club":"Home","away_club":"Away","competition":"Pre-season friendly"}
report={"fixture_index":-4,"fixture_date":fixture["date"],"home_club":"Home","away_club":"Away","competition":fixture["competition"],"live_management":{"lineup":command["starting"],"bench":command["bench"],"tactics":command["tactics"],"formation":command["formation"]},"engine_version":"synthetic-test","final_seed":12,"home_goals":1,"away_goals":0,"timeline":[{"action_id":"synthetic-1","outcome":"goal","side":"home"}]}
saved={"career":{"id":1,"version":4},"state":{"football":{"calendar":{"friendly_match_reports":[report]}}}}
positive=m.public_match_reconciliation(before,command,fixture,saved)
assert positive["state"]=="specific_match_result_observed" and positive["explicit_acknowledgement_required"] and not positive["automatic_retry_allowed"]
cases={"failed_read":None}
for name,value in [("same_version",3),("ambiguous_version",5)]:
 row=copy.deepcopy(saved);row["career"]["version"]=value;cases[name]=row
row=copy.deepcopy(saved);row["career"]["id"]=2;cases["wrong_career"]=row
for name,field,value in [("wrong_fixture","fixture_index",-3),("wrong_date","fixture_date","other"),("wrong_club","home_club","Other"),("wrong_score","home_goals",2),("no_actions","timeline",[]),("duplicate_actions","timeline",[report["timeline"][0]]*2),("boolean_seed","final_seed",True)]:
 row=copy.deepcopy(saved);row["state"]["football"]["calendar"]["friendly_match_reports"][0][field]=value;cases[name]=row
row=copy.deepcopy(saved);row["state"]["football"]["calendar"]["friendly_match_reports"]=[];cases["absent_report_after_advance"]=row
for name,field,value in [("wrong_lineup","lineup",[]),("wrong_tactics","tactics",{}),("wrong_bench","bench",[])]:
 row=copy.deepcopy(saved);row["state"]["football"]["calendar"]["friendly_match_reports"][0]["live_management"][field]=value;cases[name]=row
for name,row in cases.items():
 result=m.public_match_reconciliation(before,command,fixture,row)
 assert result=={"state":"unresolved","automatic_retry_allowed":False},(name,result)
print(f"PASS public-only reconciliation: one observed-result + {len(cases)} unresolved cases; no command/HTTP/database execution")
