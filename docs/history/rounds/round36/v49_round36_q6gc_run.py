#!/usr/bin/env python3
import sys, time, subprocess, os
sys.stdout.reconfigure(line_buffering=True)
KO="/opt/p60snd/p60q6gc.ko"
args=sys.argv[1:]
def mods(): return [l.split()[0] for l in open("/proc/modules") if l.split()[0].startswith("p60q6")]
print("DATE",time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime()),"UPTIME",open("/proc/uptime").read().split()[0])
print("STATE_PRE",open("/sys/class/remoteproc/remoteproc0/state").read().strip(),"TAINT_PRE",open("/proc/sys/kernel/tainted").read().strip())
for f in ["/proc/asound/card0/pcm2c/sub0/status","/proc/asound/card0/pcm3c/sub0/status"]: print("PCM_PRE",f,open(f).read().strip().replace("\n"," / "))
print("OWN_DIAG_PRE",mods())
if mods() or open("/sys/class/remoteproc/remoteproc0/state").read().strip()!="running": print("PRECONDITION_FAIL"); sys.exit(9)
g=[]
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: g.append(int(p[0],16))
if len(g)!=1 or not g[0]: print("GAPM_FAIL"); sys.exit(8)
print("GAPM",hex(g[0]),"MODULE_ARGS",args)
def dlines(): return subprocess.run(["dmesg"],stdout=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()
base=len(dlines())
r=subprocess.run(["insmod",KO,"gapm=0x%x"%g[0]]+args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=30)
print("Q6GC_INSMOD_RC",r.returncode,r.stderr.strip()[:500])
time.sleep(0.5)
seen=dlines()[base:]
got=[l for l in seen if "p60q6gc" in l]
for l in got: print("GC_DMESG",l)
print("GC_DMESG_LINES",len(got))
loaded="p60q6gc" in mods()
timeout_keep=any("TIMEOUT_KEEP_PORT_LOADED" in l for l in got)
print("GC_LOADED_AFTER_INIT",loaded,"TIMEOUT_KEEP",timeout_keep)
if loaded and not timeout_keep:
    rr=subprocess.run(["rmmod","p60q6gc"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    print("Q6GC_RMMOD_RC",rr.returncode,rr.stderr.strip()[:500])
    time.sleep(0.2)
    for l in dlines()[base:]:
        if "p60q6gc" in l and l not in got: print("GC_DMESG_AFTER_RMMOD",l)
elif timeout_keep: print("GC_UNLOAD_SKIPPED_TIMEOUT_KEEP")
print("OWN_DIAG_POST",mods())
print("STATE_POST",open("/sys/class/remoteproc/remoteproc0/state").read().strip(),"TAINT_POST",open("/proc/sys/kernel/tainted").read().strip())
for f in ["/proc/asound/card0/pcm2c/sub0/status","/proc/asound/card0/pcm3c/sub0/status"]: print("PCM_POST",f,open(f).read().strip().replace("\n"," / "))
print("Q6GC_RUN_DONE")
