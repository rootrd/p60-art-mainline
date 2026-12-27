#!/usr/bin/env python3
import ctypes, sys, time, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
T0=time.monotonic()
def log(*a): print("%.3f"%(time.monotonic()-T0),*a,flush=True)
def err(rc): return os.strerror(-rc) if rc<0 else ""
def proc(path):
    try: return open(path).read().strip()
    except Exception as e: return "ERR:"+repr(e)
def dm():
    try: return subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()
    except Exception as e: log("DMESG_ERR",repr(e)); return []
gapm=None
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: gapm=int(p[0],16)
if not gapm: log("G_APM_NOT_FOUND"); sys.exit(4)
log("G_APM",hex(gapm))
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
lib.snd_pcm_open.argtypes=[ctypes.POINTER(V),ctypes.c_char_p,ctypes.c_int,ctypes.c_int]; lib.snd_pcm_open.restype=ctypes.c_int
lib.snd_pcm_set_params.argtypes=[V,ctypes.c_int,ctypes.c_int,ctypes.c_uint,ctypes.c_uint,ctypes.c_int,ctypes.c_uint]; lib.snd_pcm_set_params.restype=ctypes.c_int
lib.snd_pcm_start.argtypes=[V]; lib.snd_pcm_start.restype=ctypes.c_int
lib.snd_pcm_drop.argtypes=[V]; lib.snd_pcm_drop.restype=ctypes.c_int
lib.snd_pcm_close.argtypes=[V]; lib.snd_pcm_close.restype=ctypes.c_int
lib.snd_pcm_wait.argtypes=[V,ctypes.c_int]; lib.snd_pcm_wait.restype=ctypes.c_int
lib.snd_pcm_readi.argtypes=[V,ctypes.c_void_p,ctypes.c_ulong]; lib.snd_pcm_readi.restype=ctypes.c_long
lib.snd_pcm_avail_update.argtypes=[V]; lib.snd_pcm_avail_update.restype=ctypes.c_long
pcm=V(); opened=False; loaded=False; started=False
base=len(dm())
try:
    rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,2",1,0); log("OPEN_RC",rc,err(rc))
    if rc<0: sys.exit(1)
    opened=True
    log("AFTER_OPEN_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
    # OPEN only: graph exists, runtime private_data is live, no hw_params/prepare yet.
    r=subprocess.run(["insmod","/opt/p60snd/p60q6s6.ko","gapm=0x%x"%gapm,"cardaddr=0xffff00002d3a5880"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    loaded=(r.returncode==0)
    sent=loaded
    log("Q6S6_INSMOD_RC",r.returncode,r.stdout.strip()[:200],r.stderr.strip()[:500])
    if loaded:
        r=subprocess.run(["rmmod","p60q6s6"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
        log("Q6S6_RMMOD_PRE_RC",r.returncode,r.stderr.strip()[:300])
        if r.returncode==0: loaded=False
    if sent and not loaded:
        rc=lib.snd_pcm_set_params(pcm,2,3,2,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc))
        if rc<0: sys.exit(2)
        log("AFTER_PREPARE_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
        rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc))
        if rc==0:
            started=True
            log("AFTER_START_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
            time.sleep(0.2)
            frames=960; ch=2; buf=(ctypes.c_short*(frames*ch))(); total=0; peaks=[0]*ch; nzs=[0]*ch
            for i in range(12):
                w=lib.snd_pcm_wait(pcm,1000); av=lib.snd_pcm_avail_update(pcm)
                log("WAIT_AVAIL",i,"wait",w,err(w),"avail",av,err(av))
                if w<0: break
                if av>0:
                    want=min(av,frames)
                    n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),want); log("READ",i,n,err(n) if n<0 else "")
                    if n<0: break
                    if n>0:
                        for k in range(ch):
                            mx=0; nz=0
                            for j in range(k,n*ch,ch):
                                v=buf[j]; avv=abs(v); mx=max(mx,avv); nz+=(v!=0)
                            peaks[k]=max(peaks[k],mx); nzs[k]+=nz
                            log("STATS",i,"ch",k,"n",n,"peak",mx,"nonzero",nz)
                        total+=n
            log("TOTAL_FRAMES",total,"CHANNELS",ch,"PEAKS",peaks,"NONZERO",nzs)
            log("END_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
    else:
        log("SKIP_SET_PARAMS_AFTER_CONFIG_REJECTION_OR_UNLOAD_FAILURE")
finally:
    if loaded:
        r=subprocess.run(["rmmod","p60q6s6"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20); log("Q6S6_RMMOD_RC",r.returncode,r.stderr.strip()[:300])
    for l in dm()[base:]:
        if "p60q6s6" in l or "q6apm" in l: log("DMESG",l)
    if opened:
        rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("ROUND47_TEST_DONE started=%s"%started)
