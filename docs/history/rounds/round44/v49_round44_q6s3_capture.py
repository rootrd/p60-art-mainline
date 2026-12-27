#!/usr/bin/env python3
# round44: manual hw_params (NOT snd_pcm_set_params) gives a controlled window
# before snd_pcm_prepare. Load p60q6s3 there to set RD_SHARED_MEM media format,
# unload it, then allow the unchanged q6apm_dai_prepare to run.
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
lib=ctypes.CDLL("libasound.so.2"); V=ctypes.c_void_p; U=ctypes.c_uint; I=ctypes.c_int; L=ctypes.c_ulong
def sig(name,args,res=I):
    fn=getattr(lib,name); fn.argtypes=args; fn.restype=res; return fn
snd_pcm_open=sig('snd_pcm_open',[ctypes.POINTER(V),ctypes.c_char_p,I,I])
snd_pcm_set_params=sig('snd_pcm_set_params',[V,I,I,U,U,I,U]) # kept only in case diagnostics need signature
snd_pcm_start=sig('snd_pcm_start',[V])
snd_pcm_prepare=sig('snd_pcm_prepare',[V])
snd_pcm_drop=sig('snd_pcm_drop',[V])
snd_pcm_close=sig('snd_pcm_close',[V])
snd_pcm_wait=sig('snd_pcm_wait',[V,I])
snd_pcm_readi=sig('snd_pcm_readi',[V,V,L],ctypes.c_long)
snd_pcm_avail_update=sig('snd_pcm_avail_update',[V],ctypes.c_long)
snd_pcm_hw_params_malloc=sig('snd_pcm_hw_params_malloc',[ctypes.POINTER(V)])
snd_pcm_hw_params_free=sig('snd_pcm_hw_params_free',[V],None)
snd_pcm_hw_params_any=sig('snd_pcm_hw_params_any',[V,V])
snd_pcm_hw_params_set_access=sig('snd_pcm_hw_params_set_access',[V,V,I])
snd_pcm_hw_params_set_format=sig('snd_pcm_hw_params_set_format',[V,V,I])
snd_pcm_hw_params_set_channels=sig('snd_pcm_hw_params_set_channels',[V,V,U])
snd_pcm_hw_params_set_rate_near=sig('snd_pcm_hw_params_set_rate_near',[V,V,ctypes.POINTER(U),ctypes.POINTER(I)])
snd_pcm_hw_params_set_buffer_size_near=sig('snd_pcm_hw_params_set_buffer_size_near',[V,V,ctypes.POINTER(L)])
snd_pcm_hw_params_set_period_size_near=sig('snd_pcm_hw_params_set_period_size_near',[V,V,ctypes.POINTER(L),ctypes.POINTER(I)])
snd_pcm_hw_params=sig('snd_pcm_hw_params',[V,V])
snd_pcm_hw_params_get_period_size=sig('snd_pcm_hw_params_get_period_size',[V,V,ctypes.POINTER(L),ctypes.POINTER(I)])
snd_pcm_hw_params_get_buffer_size=sig('snd_pcm_hw_params_get_buffer_size',[V,V,ctypes.POINTER(L)])
pcm=V(); opened=False; loaded=False; started=False; params=V(); have_params=False
base=len(dm())
try:
    rc=snd_pcm_open(ctypes.byref(pcm),b"hw:0,2",1,0); log("OPEN_RC",rc,err(rc))
    if rc<0: sys.exit(1)
    opened=True
    log("AFTER_OPEN_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
    rc=snd_pcm_hw_params_malloc(ctypes.byref(params)); log("HWMALLOC_RC",rc,err(rc))
    if rc<0: params=V()
    else: have_params=True
    if not have_params: sys.exit(2)
    for nm,rc in [('HWM_ANY',snd_pcm_hw_params_any(pcm,params)), ('HWM_ACCESS_RW_INTERLEAVED',snd_pcm_hw_params_set_access(pcm,params,3)), ('HWM_FMT_S16_LE',snd_pcm_hw_params_set_format(pcm,params,2)), ('HWM_CHANNELS_2',snd_pcm_hw_params_set_channels(pcm,params,2))]:
        log(nm,rc,err(rc))
        if rc<0: raise RuntimeError(nm)
    rr=U(48000); dr=I(0); rc=snd_pcm_hw_params_set_rate_near(pcm,params,ctypes.byref(rr),ctypes.byref(dr)); log('HWM_RATE_NEAR',rc,err(rc),'rate',rr.value,'dir',dr.value)
    if rc<0: raise RuntimeError('rate')
    bs=L(24000); rc=snd_pcm_hw_params_set_buffer_size_near(pcm,params,ctypes.byref(bs)); log('HWM_BUFFER_NEAR',rc,err(rc),'frames',bs.value)
    if rc<0: raise RuntimeError('buffer')
    ps=L(12000); dr=I(0); rc=snd_pcm_hw_params_set_period_size_near(pcm,params,ctypes.byref(ps),ctypes.byref(dr)); log('HWM_PERIOD_NEAR',rc,err(rc),'frames',ps.value,'dir',dr.value)
    if rc<0: raise RuntimeError('period')
    rc=snd_pcm_hw_params(pcm,params); log('HW_PARAMS_RC',rc,err(rc))
    if rc<0: raise RuntimeError('hw_params')
    ps2=L(0); dr=I(0); r1=snd_pcm_hw_params_get_period_size(pcm,params,ctypes.byref(ps2),ctypes.byref(dr)); bs2=L(0); r2=snd_pcm_hw_params_get_buffer_size(pcm,params,ctypes.byref(bs2))
    log('HW_PARAMS_FINAL','period_size',ps2.value,'buffer_size',bs2.value,'getrc',r1,r2)
    log("AFTER_HW_PARAMS_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
    log("AFTER_HW_PARAMS_HW",proc("/proc/asound/card0/pcm2c/sub0/hw_params").replace("\n"," | ")[:1000])
    snd_pcm_hw_params_free(params); have_params=False; params=V()
    # runtime is now SETUP; prtd->state is still IDLE. Send SHMEM format BEFORE prepare.
    r=subprocess.run(["insmod","/opt/p60snd/p60q6s3.ko","gapm=0x%x"%gapm,"cardaddr=0xffff00002d3a5880"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20)
    loaded=(r.returncode==0)
    log("Q6S3_INSMOD_RC",r.returncode,r.stdout.strip()[:200],r.stderr.strip()[:500])
    if loaded:
        rc=snd_pcm_prepare(pcm); log("PREPARE_RC",rc,err(rc))
        log("AFTER_PREPARE_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
        if rc==0:
            rc=snd_pcm_start(pcm); log("START_RC",rc,err(rc))
            if rc==0:
                started=True
                log("AFTER_START_STATUS",proc("/proc/asound/card0/pcm2c/sub0/status").replace("\n"," | "))
                time.sleep(0.2)
                frames=12000; ch=2; buf=(ctypes.c_short*(frames*ch))(); total=0; peaks=[0]*ch; nzs=[0]*ch
                for i in range(12):
                    w=snd_pcm_wait(pcm,1000); av=snd_pcm_avail_update(pcm)
                    log("WAIT_AVAIL",i,"wait",w,err(w),"avail",av,err(av))
                    if w<0: break
                    if av>0:
                        want=min(av,frames)
                        n=snd_pcm_readi(pcm,ctypes.cast(buf,ctypes.c_void_p),want); log("READ",i,n,err(n) if n<0 else "")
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
finally:
    if have_params: snd_pcm_hw_params_free(params)
    if loaded:
        r=subprocess.run(["rmmod","p60q6s3"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=20); log("Q6S3_RMMOD_RC",r.returncode,r.stderr.strip()[:300])
    for l in dm()[base:]:
        if "p60q6s3" in l or "q6apm" in l: log("DMESG",l)
    if opened:
        rc=snd_pcm_drop(pcm); log("DROP_RC",rc,err(rc))
        rc=snd_pcm_close(pcm); log("CLOSE_RC",rc,err(rc))
log("ROUND44_TEST_DONE started=%s"%started)
