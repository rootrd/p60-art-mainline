#!/usr/bin/env python3
import sys, time, subprocess, os
sys.stdout.reconfigure(line_buffering=True)
KO="/opt/p60snd/p60q6mi.ko"
def out(label, cmd):
    r=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=15)
    print(label, r.returncode, "|", r.stdout.strip().replace("\n"," / ")[:3000], "|ERR|", r.stderr.strip()[:500])
def diag_mods():
    return [l.split()[0] for l in open("/proc/modules") if l.split()[0].startswith("p60q6") or l.split()[0]=="p60q6gr" or l.split()[0]=="p60q6fl" or l.split()[0]=="p60q6sr" or l.split()[0]=="p60q6tp"]
print("DATE",time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime()),"UPTIME",open("/proc/uptime").read().split()[0])
print("STATE",open("/sys/class/remoteproc/remoteproc0/state").read().strip(),"TAINT",open("/proc/sys/kernel/tainted").read().strip())
for f in ["/proc/asound/card0/pcm2c/sub0/status","/proc/asound/card0/pcm3c/sub0/status"]:
    print("PCM_PRE",f,open(f).read().strip().replace("\n"," / "))
print("OWN_DIAG_PRE",diag_mods())
if diag_mods() or open("/sys/class/remoteproc/remoteproc0/state").read().strip()!="running":
    print("PRECONDITION_FAIL"); sys.exit(9)
g=[]
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: g.append(int(p[0],16))
print("GAPM_COUNT",len(g),"GAPM",hex(g[0]) if g else None)
if len(g)!=1 or not g[0]: print("GAPM_FAIL"); sys.exit(8)
base=len(subprocess.run(["dmesg"],stdout=subprocess.PIPE,text=True,timeout=10).stdout.splitlines())
rc=-999
try:
    r=subprocess.run(["insmod",KO,"gapm=0x%x"%g[0]],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    rc=r.returncode; print("Q6MI_INSMOD_RC",rc,r.stderr.strip()[:500])
    time.sleep(0.2)
finally:
    dm=subprocess.run(["dmesg"],stdout=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()[base:]
    got=0
    for l in dm:
        if "p60q6mi" in l: print("MI_DMESG",l); got+=1
    print("MI_DMESG_LINES",got)
    rr=subprocess.run(["rmmod","p60q6mi"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    print("Q6MI_RMMOD_RC",rr.returncode,rr.stderr.strip()[:500])
print("OWN_DIAG_POST",diag_mods())
print("STATE_POST",open("/sys/class/remoteproc/remoteproc0/state").read().strip(),"TAINT_POST",open("/proc/sys/kernel/tainted").read().strip())
for f in ["/proc/asound/card0/pcm2c/sub0/status","/proc/asound/card0/pcm3c/sub0/status"]:
    print("PCM_POST",f,open(f).read().strip().replace("\n"," / "))
print("Q6MI_RUN_DONE")
