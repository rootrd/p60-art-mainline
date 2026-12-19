#!/usr/bin/env python3
# Round 39: first look at the actual host DMA buffer while armed, not through
# an ALSA completion.  Write only a host-side canary while PREPARED.
import ctypes, sys, time, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
T0=time.monotonic()
def log(*a): print("%.3f"%(time.monotonic()-T0),*a,flush=True)
def err(rc): return os.strerror(-rc) if rc<0 else ""
def rf(path):
    try: return open(path).read().strip()
    except Exception as e: return "ERR:%r"%e
def proc(): return " ".join(rf("/proc/asound/card0/pcm2c/sub0/status").split())
def dm():
    try: return subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()
    except Exception as e: log("DMESG_ERR",repr(e)); return []
gapm=0
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: gapm=int(p[0],16)
log("G_APM",hex(gapm))
if not gapm: log("G_APM_NOT_FOUND"); sys.exit(4)
CARDADDR=0xffff00002d3a5880  # same boot: q6cf round37 found this ASoC card successfully
log("CARDADDR",hex(CARDADDR))
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
lib.snd_pcm_open.argtypes=[ctypes.POINTER(V),ctypes.c_char_p,ctypes.c_int,ctypes.c_int]; lib.snd_pcm_open.restype=ctypes.c_int
lib.snd_pcm_set_params.argtypes=[V,ctypes.c_int,ctypes.c_int,ctypes.c_uint,ctypes.c_uint,ctypes.c_int,ctypes.c_uint]; lib.snd_pcm_set_params.restype=ctypes.c_int
lib.snd_pcm_start.argtypes=[V]; lib.snd_pcm_start.restype=ctypes.c_int
lib.snd_pcm_drop.argtypes=[V]; lib.snd_pcm_drop.restype=ctypes.c_int
lib.snd_pcm_close.argtypes=[V]; lib.snd_pcm_close.restype=ctypes.c_int
lib.snd_pcm_wait.argtypes=[V,ctypes.c_int]; lib.snd_pcm_wait.restype=ctypes.c_int
lib.snd_pcm_avail_update.argtypes=[V]; lib.snd_pcm_avail_update.restype=ctypes.c_long
lib.snd_pcm_readi.argtypes=[V,ctypes.c_void_p,ctypes.c_ulong]; lib.snd_pcm_readi.restype=ctypes.c_long
pcm=V(); opened=False; loaded=False
def probe(serial, mode):
    global loaded
    r=subprocess.run(["insmod","/opt/p60snd/p60q6buf.ko","cardaddr=0x%x"%CARDADDR,"mode=%d"%mode,"serial=%d"%serial],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    log("Q6BUF_INSMOD",serial,"mode",mode,"rc",r.returncode,r.stdout.strip()[:200],r.stderr.strip()[:500])
    if r.returncode==0: loaded=True
    tag="p60q6buf[%d]:"%serial
    for l in dm():
        if tag in l: log("DMESG",l)
    if loaded:
        rr=subprocess.run(["rmmod","p60q6buf"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        log("Q6BUF_RMMOD",serial,"rc",rr.returncode,rr.stderr.strip()[:500])
        if rr.returncode==0: loaded=False
        else: raise RuntimeError("RMMOD_FAILED while capture open; leave PCM open for safety")
    return r.returncode
def unload_if_needed():
    global loaded
    if loaded:
        r=subprocess.run(["rmmod","p60q6buf"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        log("Q6BUF_FINAL_RMMOD","rc",r.returncode,r.stderr.strip()[:500])
        if r.returncode==0: loaded=False
    return not loaded
try:
    rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,2",1,0); log("OPEN_RC",rc,err(rc)); 
    if rc<0: sys.exit(1)
    opened=True
    rc=lib.snd_pcm_set_params(pcm,2,3,2,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc),"STATUS",proc())
    if rc<0: sys.exit(2)
    log("PRE_CANARY_STATUS",proc())
    rc1=probe(1,1)
    if rc1!=0: log("CANARY_FILL_REFUSED_OR_FAILED",rc1); sys.exit(3)
    rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc),"STATUS",proc())
    if rc<0: sys.exit(5)
    log("POST_START_STATUS",proc())
    probe(2,0)
    log("AFTER_SCAN2_STATUS",proc())
    for i in range(2):
        w=lib.snd_pcm_wait(pcm,1000); log("WAIT",i,w,err(w),"STATUS",proc())
        av=lib.snd_pcm_avail_update(pcm); log("AVAIL",i,av,err(av))
        probe(3+i,0)
        log("AFTER_SCAN_STATUS",3+i,proc(),"AVAIL_NOW",lib.snd_pcm_avail_update(pcm))
    av=lib.snd_pcm_avail_update(pcm); log("FINAL_AVAIL",av)
    if av>0:
        frames=960; ch=2; buf=(ctypes.c_short*(frames*ch))(); n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),frames); log("UNEXPECTED_AVAIL_READ",n,err(n) if n<0 else "")
        if n>0: log("UNEXPECTED_AVAIL_PEAK",max(abs(x) for x in buf[:n*ch]))
finally:
    if not unload_if_needed():
        log("FATAL_MODULE_LEFT_LOADED_NOT_CLOSING_PCM"); os._exit(6)
    if opened:
        rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("ROUND39_BUF_TEST_DONE")
