import importlib.util, subprocess, sys, os, signal, tempfile, json, io, contextlib
from pathlib import Path
from unittest.mock import patch
module_path=Path(sys.argv[1]); spec=importlib.util.spec_from_file_location("wire",module_path);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Process:
 def __init__(self,code=0): self.pid=99999999;self.code=code;self.stdin=io.BytesIO();self.stdout=io.BytesIO()
 def wait(self,timeout=None):return self.code
 def communicate(self,timeout=None):return (b'{"result":"PASS","check_count":13,"limits":[]}',None)
 @property
 def returncode(self):return self.code
with tempfile.TemporaryDirectory() as directory:
 evidence=Path(directory)/"evidence"
 def popen(args,**kwargs):
  if isinstance(args,list) and "--serve-apple-native" in args:
   evidence.joinpath("public-config.json").write_text(json.dumps({"application_base":"http://127.0.0.1:18785/","session_cookie_name":"fixture","fixture_mode":"signed-loopback-v1","fixture_subject":"native.fixture.player","fixture_kid":"fixtureAppleRSA"}))
   evidence.joinpath("backend.json").write_text(json.dumps({"backend_effects":{"balance":499,"grants":[{"amount":500,"balance_after":500}],"careers":[{"version":1}]},"source":{"sha256":{}}}))
   return Process(9)
  return Process()
 output=io.StringIO()
 with patch.object(sys,"argv",[str(module_path),"--backend",directory,"--evidence",str(evidence)]),patch.object(m.subprocess,"Popen",side_effect=popen),patch.object(m.subprocess,"check_output",return_value="synthetic-test-revision"),patch.object(m,"read_line",side_effect=[b"A"*512,b'{"event":"native-apple-fixture-ready"}',b'{"event":"native-apple-fixture-snapshot"}']),patch.object(m.os,"killpg"),contextlib.redirect_stdout(output):
  result=m.main()
 assert result==1 and '"result": "PASS"' not in output.getvalue() and 'fixture-shutdown' in output.getvalue()
 print("PASS nonzero fixture shutdown prevents overall PASS (mocked lifecycle oracle)")
leader=subprocess.Popen([sys.executable,"-c","import subprocess,sys; p=subprocess.Popen([sys.executable,'-c','import time;time.sleep(.2);print(\"ready\",flush=True);time.sleep(60)']); print(p.pid,flush=True)"],stdout=subprocess.PIPE,text=True,start_new_session=True)
child=int(leader.stdout.readline());leader.wait(timeout=5)
assert leader.stdout.readline().strip()=="ready"
m.clean_process_group(leader)
import selectors
with selectors.DefaultSelector() as selector:
 selector.register(leader.stdout,selectors.EVENT_READ)
 assert selector.select(3),"descendant still holds output pipe"
 assert leader.stdout.read()=="","unexpected output"
print("PASS exited leader descendant is terminated (actual isolated process group, output pipe closes)")
