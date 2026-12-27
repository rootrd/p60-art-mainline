#!/usr/bin/env python3
# Probe Mesa EGL/GLES renderer via surfaceless platform (Adreno/freedreno)
import ctypes, os, sys

EGL_DEFAULT_DISPLAY = ctypes.c_void_p(0)
EGL_NO_DISPLAY = None
EGL_NO_CONTEXT = ctypes.c_void_p(0)
EGL_NO_SURFACE = ctypes.c_void_p(0)
EGL_OPENGL_ES_API = 0x30A0
EGL_PLATFORM_SURFACELESS_MESA = 0x31DD
EGL_NONE = 0x3038
EGL_CONTEXT_MAJOR_VERSION = 0x3098
EGL_CONTEXT_MINOR_VERSION = 0x30FB
EGL_CONTEXT_OPENGL_PROFILE_MASK = 0x30FD
EGL_CONTEXT_OPENGL_ES_PROFILE_BIT = 0x1
EGL_RENDERABLE_TYPE = 0x3040
EGL_OPENGL_ES3_BIT = 0x40
EGL_SURFACE_TYPE = 0x3033
EGL_PBUFFER_BIT = 0x1
EGL_RED_SIZE = 0x3024
EGL_GREEN_SIZE = 0x3023
EGL_BLUE_SIZE = 0x3022
EGL_ALPHA_SIZE = 0x3021
EGL_WIDTH = 0x3057
EGL_HEIGHT = 0x3056

try:
    egl = ctypes.CDLL("libEGL.so.1")
except OSError as e:
    print("libEGL load fail:", e); sys.exit(2)
egl.eglGetProcAddress.restype = ctypes.c_void_p
egl.eglGetProcAddress.argtypes = [ctypes.c_char_p]
egl.eglInitialize.restype = ctypes.c_uint
egl.eglInitialize.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int)]
egl.eglBindAPI.restype = ctypes.c_uint
egl.eglBindAPI.argtypes = [ctypes.c_uint]
egl.eglCreateContext.restype = ctypes.c_void_p
egl.eglCreateContext.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.POINTER(ctypes.c_int)]
egl.eglMakeCurrent.restype = ctypes.c_uint
egl.eglMakeCurrent.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
egl.eglGetError.restype = ctypes.c_int
egl.eglQueryString.restype = ctypes.c_char_p
egl.eglQueryString.argtypes = [ctypes.c_void_p, ctypes.c_int]
egl.eglTerminate.argtypes = [ctypes.c_void_p]

gpd_addr = egl.eglGetProcAddress(b"eglGetPlatformDisplayEXT")
print("EGL client extensions:", (egl.eglQueryString(EGL_NO_DISPLAY, 0x3055) or b"").decode(errors="replace"))
if gpd_addr:
    PFN = ctypes.CFUNCTYPE(ctypes.c_void_p, ctypes.c_uint, ctypes.c_void_p, ctypes.c_void_p)
    get_platform_display = PFN(gpd_addr)
    dpy = get_platform_display(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, None)
else:
    dpy = EGL_NO_DISPLAY
if not dpy:
    egl.eglGetDisplay = getattr(egl, "eglGetDisplay", None)
    dpy = EGL_DEFAULT_DISPLAY
print("display:", hex(dpy or 0))
major = ctypes.c_int(); minor = ctypes.c_int()
if not egl.eglInitialize(dpy, ctypes.byref(major), ctypes.byref(minor)):
    print("eglInitialize failed err=0x%x" % egl.eglGetError()); sys.exit(3)
print("EGL version: %d.%d" % (major.value, minor.value))
print("EGL vendor:", (egl.eglQueryString(dpy, 0x3053) or b"").decode(errors="replace"))
print("EGL extensions:", (egl.eglQueryString(dpy, 0x3055) or b"").decode(errors="replace")[:300])
if not egl.eglBindAPI(EGL_OPENGL_ES_API):
    print("eglBindAPI failed err=0x%x" % egl.eglGetError()); sys.exit(4)
ctx_attrs = (ctypes.c_int * 5)(EGL_CONTEXT_MAJOR_VERSION, 3, EGL_CONTEXT_MINOR_VERSION, 1, EGL_NONE)
ctx = egl.eglCreateContext(dpy, None, EGL_NO_CONTEXT, ctx_attrs)
cfg = ctypes.c_void_p()
if not ctx:
    print("eglCreateContext(no config) failed err=0x%x" % egl.eglGetError())
    # try config-based
    egl.eglChooseConfig.restype = ctypes.c_uint
    egl.eglChooseConfig.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_void_p), ctypes.c_int, ctypes.POINTER(ctypes.c_int)]
    cfg_attrs = (ctypes.c_int * 13)(EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE)
    n = ctypes.c_int()
    if egl.eglChooseConfig(dpy, cfg_attrs, ctypes.byref(cfg), 1, ctypes.byref(n)):
        print("eglChooseConfig count:", n.value)
        if n.value > 0:
            ctx = egl.eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, ctx_attrs)
if not ctx:
    print("eglCreateContext failed err=0x%x" % egl.eglGetError()); sys.exit(5)
if not egl.eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, ctx):
    print("eglMakeCurrent(no surface) failed err=0x%x" % egl.eglGetError())
    if cfg.value:
        egl.eglCreatePbufferSurface.restype = ctypes.c_void_p
        egl.eglCreatePbufferSurface.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.POINTER(ctypes.c_int)]
        pb_attrs = (ctypes.c_int * 5)(EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE)
        surf = egl.eglCreatePbufferSurface(dpy, cfg, pb_attrs)
        if surf and egl.eglMakeCurrent(dpy, surf, surf, ctx):
            print("using pbuffer surface")
        else:
            print("eglMakeCurrent(pbuffer) failed err=0x%x" % egl.eglGetError()); sys.exit(6)
    else:
        sys.exit(6)
try:
    gl = ctypes.CDLL("libGLESv2.so.2")
    gl_getstring = gl.glGetString
    gl_getstring.restype = ctypes.c_char_p
    gl_getstring.argtypes = [ctypes.c_uint]
    gl_getintegerv = gl.glGetIntegerv
    gl_getintegerv.restype = None
    gl_getintegerv.argtypes = [ctypes.c_uint, ctypes.POINTER(ctypes.c_int)]
except OSError as e:
    print("libGLESv2 not present, using eglGetProcAddress:", e)
    gs_addr = egl.eglGetProcAddress(b"glGetString")
    gi_addr = egl.eglGetProcAddress(b"glGetIntegerv")
    if not gs_addr:
        print("glGetString not found"); sys.exit(7)
    gl_getstring = ctypes.CFUNCTYPE(ctypes.c_char_p, ctypes.c_uint)(gs_addr)
    gl_getintegerv = ctypes.CFUNCTYPE(None, ctypes.c_uint, ctypes.POINTER(ctypes.c_int))(gi_addr)
for name, val in [("VENDOR", 0x1F00), ("RENDERER", 0x1F01), ("VERSION", 0x1F02), ("SHADING_LANGUAGE_VERSION", 0x8B8C)]:
    print("GL_%s: %s" % (name, (gl_getstring(val) or b"").decode(errors="replace")))
v = ctypes.c_int(); gl_getintegerv(0x0D33, ctypes.byref(v)); print("GL_MAX_TEXTURE_SIZE:", v.value)
egl.eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT)
egl.eglTerminate(dpy)
print("EGL_PROBE_OK")
