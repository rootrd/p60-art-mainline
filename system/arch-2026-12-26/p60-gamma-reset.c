#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <drm_mode.h>
#include <xf86drm.h>
#include <xf86drmMode.h>

int main(void) {
    int fd = open("/dev/dri/card0", O_RDWR | O_CLOEXEC);
    if (fd < 0) { perror("open card0"); return 1; }
    if (drmSetMaster(fd) != 0) {
        fprintf(stderr, "drmSetMaster failed: %s (may be non-master while deniald runs)\n", strerror(errno));
    } else {
        printf("drmSetMaster ok\n");
    }
    drmModeRes *res = drmModeGetResources(fd);
    if (!res) { perror("drmModeGetResources"); return 1; }
    uint32_t crtc = 0;
    for (int i = 0; i < res->count_crtcs; i++) {
        drmModeCrtc *c = drmModeGetCrtc(fd, res->crtcs[i]);
        if (c) {
            printf("crtc %u mode_valid=%d\n", res->crtcs[i], c->mode_valid);
            if (c->mode_valid) crtc = res->crtcs[i];
            drmModeFreeCrtc(c);
        }
    }
    if (!crtc && res->count_crtcs > 0) {
        crtc = res->crtcs[0];
        printf("no active crtc; fallback crtc %u\n", crtc);
    }
    if (!crtc) { fprintf(stderr, "no crtc found\n"); return 1; }
    drmModeObjectProperties *props = drmModeObjectGetProperties(fd, crtc, DRM_MODE_OBJECT_CRTC);
    if (!props) { perror("GetProperties"); return 1; }
    uint32_t gamma_id = 0, ctm_id = 0;
    uint32_t n = 1024;
    for (uint32_t i = 0; i < props->count_props; i++) {
        drmModePropertyRes *p = drmModeGetProperty(fd, props->props[i]);
        if (!p) continue;
        printf("prop %2u id=%3u val=%llu name=%s\n", i, p->prop_id, (unsigned long long)props->prop_values[i], p->name);
        if (!strcmp(p->name, "GAMMA_LUT")) gamma_id = p->prop_id;
        if (!strcmp(p->name, "CTM")) ctm_id = p->prop_id;
        if (!strcmp(p->name, "GAMMA_LUT_SIZE")) n = (uint32_t)props->prop_values[i];
        drmModeFreeProperty(p);
    }
    if (!gamma_id || !n) { fprintf(stderr, "no gamma prop/size (id=%u n=%u)\n", gamma_id, n); return 1; }
    struct drm_color_lut *lut = calloc(n, sizeof(*lut));
    if (!lut) { perror("calloc"); return 1; }
    for (uint32_t i = 0; i < n; i++) {
        uint16_t v = (uint16_t)(((uint64_t)i * 65535u) / (n - 1));
        lut[i].red = v; lut[i].green = v; lut[i].blue = v; lut[i].reserved = 0;
    }
    uint32_t blob = 0;
    int r = drmModeCreatePropertyBlob(fd, lut, (size_t)n * sizeof(*lut), &blob);
    if (r != 0) { perror("CreatePropertyBlob"); return 1; }
    printf("crtc=%u gamma_prop=%u ctm_prop=%u entries=%u blob=%u\n", crtc, gamma_id, ctm_id, n, blob);
    drmModeAtomicReq *req = drmModeAtomicAlloc();
    if (drmModeAtomicAddProperty(req, crtc, gamma_id, blob) < 0) { perror("AtomicAddProperty"); return 1; }
    errno = 0; r = drmModeAtomicCommit(fd, req, 0, NULL);
    printf("atomic commit flags=0 ret=%d errno=%d (%s)\n", r, errno, strerror(errno));
    if (r != 0) {
        errno = 0; r = drmModeAtomicCommit(fd, req, DRM_MODE_ATOMIC_ALLOW_MODESET, NULL);
        printf("atomic commit allow_modeset ret=%d errno=%d (%s)\n", r, errno, strerror(errno));
    }
    if (r != 0) {
        errno = 0; r = drmModeObjectSetProperty(fd, crtc, DRM_MODE_OBJECT_CRTC, gamma_id, blob);
        printf("legacy set ret=%d errno=%d (%s)\n", r, errno, strerror(errno));
    }
    if (r == 0) { printf("gamma LUT reset OK\n"); drmDropMaster(fd); }
    return r == 0 ? 0 : 2;
}
