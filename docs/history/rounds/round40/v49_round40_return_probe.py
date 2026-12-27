#!/usr/bin/env python3
# Round 40: after a normal hw:0,2 capture start, call q6apm_read twice more.
# Unlike the stock q6apm_dai_prepare loop, this logs the return value of EACH
# call. The call intentionally queues two additional read requests; the only
# prior writes are the 0xA5 host-side DMA canary. No clock/route changes.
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
CARDADDR=0xffff00002d3a5880
Q6BUF="/opt/p60snd/p60q6buf.ko"
Q6RRET="/opt/p60snd/p60q6rret.ko"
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
pcm=V(); opened=False; loaded=False; loaded_name=None
def probe(serial, module, mode=None):
    global loaded, loaded_name
    ko=Q6BUF if module=="buf" else Q6RRET
    tag="p60q6buf[%d]:"%serial if module=="buf" else "p60q6rret[%d]:"%serial
    args=["insmod",ko,"cardaddr=0x%x"%CARDADDR,"serial=%d"%serial]
    if mode is not None: args.append("mode=%d"%mode)
    r=subprocess.run(args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=25)
    log("INSMOD",module,"serial",serial,"mode",mode,"rc",r.returncode,r.stdout.strip()[:200],r.stderr.strip()[:500])
    if r.returncode==0: loaded=True; loaded_name=module
    if loaded:
        rr=subprocess.run(["rmmod","p60q6buf" if module=="buf" else "p60q6rret"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        log("RMMOD",module,"serial",serial,"rc",rr.returncode,rr.stderr.strip()[:500])
        if rr.returncode==0: loaded=False; loaded_name=None
        else: raise RuntimeError("RMMOD_FAILED while capture open; leave PCM open for safety")
    for l in dm():
        if tag in l: log("DMESG",l)
    return r.returncode
def unload_if_needed():
    global loaded, loaded_name
    if loaded:
        rr=subprocess.run(["rmmod","p60q6buf" if loaded_name=="buf" else "p60q6rret"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        log("FINAL_RMMOD",loaded_name,"rc",rr.returncode,rr.stderr.strip()[:500])
        if rr.returncode==0: loaded=False; loaded_name=None
    return not loaded
try:
    rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,2",1,0); log("OPEN_RC",rc,err(rc))
    if rc<0: sys.exit(1)
    opened=True
    rc=lib.snd_pcm_set_params(pcm,2,3,2,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc),"STATUS",proc())
    if rc<0: sys.exit(2)
    log("PRE_CANARY_STATUS",proc())
    rc1=probe(401,"buf",1)
    if rc1!=0: log("CANARY_FILL_REFUSED_OR_FAILED",rc1); sys.exit(3)
    rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc),"STATUS",proc())
    if rc<0: sys.exit(5)
    log("POST_START_STATUS",proc())
    rcr=probe(402,"rret")
    log("RRET_INSMOD_RETURN",rcr,"STATUS",proc())
    probe(403,"buf",0)
    log("AFTER_SCAN403_STATUS",proc(),"AVAIL_NOW",lib.snd_pcm_avail_update(pcm))
    for i in range(2):
        w=lib.snd_pcm_wait(pcm,1000); log("WAIT",i,w,err(w),"STATUS",proc())
        av=lib.snd_pcm_avail_update(pcm); log("AVAIL",i,av,err(av))
        probe(404+i,"buf",0)
        log("AFTER_SCAN_STATUS",404+i,proc(),"AVAIL_NOW",lib.snd_pcm_avail_update(pcm))
    av=lib.snd_pcm_avail_update(pcm); log("FINAL_AVAIL",av)
    if av>0:
        for k in range(3):
            av=lib.snd_pcm_avail_update(pcm)
            if av<=0: break
            frames=min(av,960); ch=2; buf=(ctypes.c_short*(frames*ch))()
            n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),frames)
            log("AVAIL_READ",k,n,err(n) if n<0 else "frames="+str(n))
            if n>0:
                vals=buf[:n*ch]; log("AVAIL_READ_PEAK",k,max(abs(x) for x in vals),"NONZERO",sum(1 for x in vals if x),"FIRST32",list(vals[:32]))
finally:
    if not unload_if_needed():
        log("FATAL_MODULE_LEFT_LOADED_NOT_CLOSING_PCM"); os._exit(6)
    if opened:
        rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("ROUND40_RETURN_PROBE_DONE")
