#!/usr/bin/env python3
import ctypes, sys, time, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
T0=time.monotonic()
def log(*a): print("%.3f"%(time.monotonic()-T0),*a,flush=True)
def err(rc): return os.strerror(-rc) if rc<0 else ""
def rf(path):
    try: return open(path).read().strip()
    except Exception as e: return "ERR:%r"%e
def st(): return " ".join(x for x in rf("/proc/asound/card0/pcm3c/sub0/status").split() if x in ("state:","RUNNING","PREPARED","SETUP","hw_ptr","avail","appl_ptr") or x.isdigit())
def snap_dapm(tag):
    root="/sys/kernel/debug/asoc/SM8450-HDK"
    for p in [root+"/MultiMedia4 Capture/state",root+"/MultiMedia3 Capture/state"]:
        log(tag,"LINKSTATE",p[len(root)+1:],repr(rf(p)))
    on=[]
    for dp,dn,fn in os.walk(root):
        if "/dapm" not in dp: continue
        for f in fn:
            p=os.path.join(dp,f); s=rf(p)
            first=s.splitlines()[0] if s else ""
            if ": On" in first: on.append(p[len(root)+1:]+" :: "+first[:200])
    log(tag,"ON_COUNT",len(on))
    for x in on: log(tag,"ON",x)
def dmesg_since(base,tag):
    try: lines=subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()
    except Exception as e: log(tag,"DMESG_ERR",repr(e)); return
    for l in lines[base:]: log(tag,"DMESG",l[:500])
    return len(lines)
gapm=None
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: gapm=int(p[0],16)
if not gapm: log("G_APM_NOT_FOUND"); sys.exit(4)
log("G_APM",hex(gapm))
base=len(subprocess.run(["dmesg"],stdout=subprocess.PIPE,text=True,timeout=10).stdout.splitlines())
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
lib.snd_pcm_open.argtypes=[ctypes.POINTER(V),ctypes.c_char_p,ctypes.c_int,ctypes.c_int]; lib.snd_pcm_open.restype=ctypes.c_int
lib.snd_pcm_set_params.argtypes=[V,ctypes.c_int,ctypes.c_int,ctypes.c_uint,ctypes.c_uint,ctypes.c_int,ctypes.c_uint]; lib.snd_pcm_set_params.restype=ctypes.c_int
lib.snd_pcm_start.argtypes=[V]; lib.snd_pcm_start.restype=ctypes.c_int
lib.snd_pcm_drop.argtypes=[V]; lib.snd_pcm_drop.restype=ctypes.c_int
lib.snd_pcm_close.argtypes=[V]; lib.snd_pcm_close.restype=ctypes.c_int
lib.snd_pcm_wait.argtypes=[V,ctypes.c_int]; lib.snd_pcm_wait.restype=ctypes.c_int
lib.snd_pcm_avail_update.argtypes=[V]; lib.snd_pcm_avail_update.restype=ctypes.c_long
pcm=V(); opened=False; loaded=False
try:
    rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,3",1,0); log("OPEN_RC",rc,err(rc))
    if rc<0: sys.exit(1)
    opened=True
    rc=lib.snd_pcm_set_params(pcm,2,3,2,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc)); log("PRE",st())
    if rc<0: sys.exit(2)
    rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc))
    if rc==0:
        time.sleep(0.1); log("LIVE",st())
        snap_dapm("LIVE")
        r=subprocess.run(["insmod","/opt/p60snd/p60q6gr.ko","gapm=0x%x"%gapm,"cardaddr=0xffff00002d3a5880"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        loaded=(r.returncode==0); log("Q6GR_INSMOD_RC",r.returncode,r.stderr.strip()[:500]); dmesg_since(base,"Q6GR")
        for i in range(2):
            w=lib.snd_pcm_wait(pcm,1000); av=lib.snd_pcm_avail_update(pcm); log("WAIT_AVAIL",i,w,av,st())
finally:
    if loaded:
        r=subprocess.run(["rmmod","p60q6gr"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20); log("Q6GR_RMMOD_RC",r.returncode,r.stderr.strip()[:300])
        loaded=False
    if opened:
        rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
        time.sleep(0.1); snap_dapm("POSTCLOSE")
    log("ROUND38_ROUTECHECK_DONE loaded=%s"%loaded)