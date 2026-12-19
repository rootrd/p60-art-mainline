#!/usr/bin/env python3
import ctypes, sys, time, math, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
ch=int(sys.argv[1]) if len(sys.argv)>1 else 2
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
lib.snd_pcm_open.argtypes=[ctypes.POINTER(V),ctypes.c_char_p,ctypes.c_int,ctypes.c_int]; lib.snd_pcm_open.restype=ctypes.c_int
lib.snd_pcm_set_params.argtypes=[V,ctypes.c_int,ctypes.c_int,ctypes.c_uint,ctypes.c_uint,ctypes.c_int,ctypes.c_uint]; lib.snd_pcm_set_params.restype=ctypes.c_int
lib.snd_pcm_start.argtypes=[V]; lib.snd_pcm_start.restype=ctypes.c_int
lib.snd_pcm_drop.argtypes=[V]; lib.snd_pcm_drop.restype=ctypes.c_int
lib.snd_pcm_close.argtypes=[V]; lib.snd_pcm_close.restype=ctypes.c_int
lib.snd_pcm_wait.argtypes=[V,ctypes.c_int]; lib.snd_pcm_wait.restype=ctypes.c_int
lib.snd_pcm_readi.argtypes=[V,ctypes.c_void_p,ctypes.c_ulong]; lib.snd_pcm_readi.restype=ctypes.c_long
lib.snd_pcm_avail_update.argtypes=[V]; lib.snd_pcm_avail_update.restype=ctypes.c_long
def err(rc): return os.strerror(-rc) if rc<0 else ""
T0=time.monotonic()
def log(*a): print("%.3f"%(time.monotonic()-T0),*a,flush=True)
gapm=None
for l in open("/proc/kallsyms"):
    p=l.split()
    if len(p)>=3 and p[2]=="g_apm" and "snd_q6apm" in l: gapm=int(p[0],16)
if not gapm: log("G_APM_NOT_FOUND"); sys.exit(4)
log("G_APM",hex(gapm))
pcm=V(); log("BEFORE_OPEN","channels",ch)
rc=lib.snd_pcm_open(ctypes.byref(pcm),b"hw:0,2",1,0); log("OPEN_RC",rc,err(rc))
if rc<0: sys.exit(1)
rc=lib.snd_pcm_set_params(pcm,2,3,ch,48000,0,500000); log("SET_PARAMS_RC",rc,err(rc),"channels",ch)
if rc<0: lib.snd_pcm_close(pcm); sys.exit(2)
rc=lib.snd_pcm_start(pcm); log("START_RC",rc,err(rc))
if rc<0: lib.snd_pcm_drop(pcm); lib.snd_pcm_close(pcm); sys.exit(3)
base=len(subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines())
r=subprocess.run(["insmod","/opt/p60snd/p60q6gr.ko","gapm=0x%x"%gapm,"cardaddr=0xffff00002d3a5880"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
log("Q6GR_INSMOD_RC",r.returncode,r.stderr.strip()[:300])
time.sleep(0.2)
frames=960; buf=(ctypes.c_short*(frames*ch))(); total=0; peaks=[0]*ch; nzs=[0]*ch; sums=[0.0]*ch
for i in range(5):
    w=lib.snd_pcm_wait(pcm,1000); log("WAIT",i,w,err(w)); log("AVAIL",i,lib.snd_pcm_avail_update(pcm))
    if w<0: break
    if w==0: continue
    n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),frames); log("READ",i,n,err(n) if n<0 else "")
    if n<0: break
    if n==0: continue
    for k in range(ch):
        mx=0; nz=0; s=0
        for j in range(k,n*ch,ch):
            v=buf[j]; s+=v*v; av=abs(v); mx=max(mx,av); nz+=(v!=0)
        peaks[k]=max(peaks[k],mx); nzs[k]+=nz; sums[k]+=s
        log("STATS",i,"ch",k,"n",n,"rms",int(math.sqrt(s/n)) if n else 0,"peak",mx,"nonzero",nz)
    total+=n
log("TOTAL_FRAMES",total,"CHANNELS",ch,"PEAKS",peaks,"NONZERO",nzs)
r=subprocess.run(["rmmod","p60q6gr"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
log("Q6GR_RMMOD_RC",r.returncode,r.stderr.strip()[:300])
try:
    dm=subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()[base:]
    for l in dm:
        if "p60q6gr" in l: log("GR_DMESG",l)
except Exception as e: log("Q6GR_DMESG_ERR",repr(e))
rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("STEREO_CAPTURE_TEST_DONE")
