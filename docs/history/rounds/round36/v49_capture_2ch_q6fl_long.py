#!/usr/bin/env python3
import ctypes, sys, time, math, os, subprocess
sys.stdout.reconfigure(line_buffering=True)
ch=2; lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p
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
r=subprocess.run(["insmod","/opt/p60snd/p60q6fl.ko","gapm=0x%x"%gapm,"cardaddr=0xffff00002d3a5880"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
log("Q6FL_INSMOD_RC",r.returncode,r.stderr.strip()[:300])
def dump_fl():
    dm=subprocess.run(["dmesg"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=10).stdout.splitlines()[base:]
    for l in dm:
        if "p60q6fl" in l: log("FL_DMESG",l)
log("FLUSH_RETURNED_AT",round(time.monotonic()-T0,3)); dump_fl()
time.sleep(0.2)
frames=960; buf=(ctypes.c_short*(frames*ch))(); total=0; reads=0; peaks=[0]*ch; nzs=[0]*ch; sums=[0.0]*ch
obs_start=time.monotonic(); last_report=obs_start; deadline=obs_start+15.0
while time.monotonic()<deadline:
    av=lib.snd_pcm_avail_update(pcm)
    if av<0: log("AVAIL_ERR",av,err(av)); break
    if av>0:
        want=min(av,frames)
        n=lib.snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),want)
        if n<0: log("READ_ERR",n,err(n)); break
        if n==0: continue
        reads+=1; total+=n
        rp=[]
        for k in range(ch):
            mx=0; nz=0; s=0
            for j in range(k,n*ch,ch):
                v=buf[j]; s+=v*v; avv=abs(v); mx=max(mx,avv); nz+=(v!=0)
            peaks[k]=max(peaks[k],mx); nzs[k]+=nz; sums[k]+=s
            rp.append((mx,nz))
        if (rp[0][1] or rp[1][1]) and reads<=200: log("NONZERO_READ",reads,"n",n,"channel_peak_nonzero",rp)
    else:
        w=lib.snd_pcm_wait(pcm,100)
        if w<0: log("WAIT_ERR",w,err(w)); break
    now=time.monotonic()
    if now-last_report>=0.5:
        rms=[int(math.sqrt(x/total)) if total else 0 for x in sums]
        log("PROGRESS","t",round(now-obs_start,3),"total",total,"reads",reads,"avail_last",av,"peaks",peaks,"nonzero",nzs,"rms",rms)
        last_report=now
rms=[int(math.sqrt(x/total)) if total else 0 for x in sums]
log("FINAL_OBSERVED_SEC",round(time.monotonic()-obs_start,3),"TOTAL_FRAMES",total,"READS",reads,"PEAKS",peaks,"NONZERO",nzs,"RMS",rms)
r=subprocess.run(["rmmod","p60q6fl"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
log("Q6FL_RMMOD_RC",r.returncode,r.stderr.strip()[:300]); dump_fl()
rc=lib.snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
rc=lib.snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("STEREO_CAPTURE_TEST_DONE")
