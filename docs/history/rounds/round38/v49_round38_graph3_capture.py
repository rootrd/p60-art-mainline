#!/usr/bin/env python3
import ctypes, sys, time, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
T0=time.monotonic()
def log(*a): print("%.3f"%(time.monotonic()-T0),*a,flush=True)
def err(rc): return os.strerror(-rc) if rc<0 else ""
def rf(path):
    try: return open(path).read().strip()
    except Exception as e: return "ERR:%r"%e
def proc():
    s=rf("/proc/asound/card0/pcm3c/sub0/status")
    return " ".join(s.split())
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
lib.snd_pcm_open.argtypes=[ctypes.POINTER(V),ctypes.c_char_p,ctypes.c_int,ctypes.c_int]; lib.snd_pcm_open.restype=ctypes.c_int
lib.snd_pcm_set_params.argtypes=[V,ctypes.c_int,ctypes.c_int,ctypes.c_uint,ctypes.c_uint,ctypes.c_int,ctypes.c_uint]; lib.snd_pcm_set_params.restype=ctypes.c_int
lib.snd_pcm_start.argtypes=[V]; lib.snd_pcm_start.restype=ctypes.c_int
lib.snd_pcm_drop.argtypes=[V]; lib.snd_pcm_drop.restype=ctypes.c_int
lib.snd_pcm_close.argtypes=[V]; lib.snd_pcm_close.restype=ctypes.c_int
lib.snd_pcm_wait.argtypes=[V,ctypes.c_int]; lib.snd_pcm_wait.restype=ctypes.c_int
lib.snd_pcm_readi.argtypes=[V,ctypes.c_void_p,ctypes.c_ulong]; lib.snd_pcm_readi.restype=ctypes.c_long
lib.snd_pcm_avail_update.argtypes=[V]; lib.snd_pcm_avail_update.restype=ctypes.c_long
pcm=V(); opened=False; started=False
try:
    rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,3",1,0); log("OPEN_RC",rc,err(rc))
    if rc<0: sys.exit(1)
    opened=True
    rc=lib.snd_pcm_set_params(pcm,2,3,2,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc),"STATUS",proc())
    if rc<0: sys.exit(2)
    log("PRE_STATUS",proc())
    rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc))
    if rc==0:
        started=True
        time.sleep(0.05)
        log("STARTED_STATUS",proc())
        frames=960; ch=2; buf=(ctypes.c_short*(frames*ch))(); total=0; peaks=[0]*ch; nzs=[0]*ch; sumq=[0]*ch
        for i in range(8):
            w=lib.snd_pcm_wait(pcm,1000); log("WAIT",i,w,err(w),"STATUS",proc())
            av=lib.snd_pcm_avail_update(pcm); log("AVAIL",i,av,err(av))
            if w<0: break
            if w==0: continue
            n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),frames); log("READ",i,n,err(n) if n<0 else "")
            if n<0: break
            if n==0: continue
            for k in range(ch):
                mx=0; nz=0; sq=0
                for j in range(k,n*ch,ch):
                    v=buf[j]; av2=abs(v); mx=max(mx,av2); nz+=(v!=0); sq+=v*v
                peaks[k]=max(peaks[k],mx); nzs[k]+=nz; sumq[k]+=sq
                log("STATS",i,"ch",k,"n",n,"peak",mx,"nonzero",nz,"sumsq",sq)
            total+=n
        log("FINAL_STATUS",proc())
        log("TOTAL_FRAMES",total,"CHANNELS",ch,"PEAKS",peaks,"NONZERO",nzs,"SUMSQ",sumq)
finally:
    if opened:
        rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("ROUND38_GRAPH3_TEST_DONE started=%s"%started)