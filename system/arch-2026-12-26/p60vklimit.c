// Minimal Vulkan layer: hide STORAGE_IMAGE feature for VK_FORMAT_R16G16B16A16_SFLOAT
// so GPUI's wgpu renderer falls back from its compute backdrop-blur path to the
// fragment render-pass path (workaround for Turnip/Adreno compute blur corruption).
#include <vulkan/vulkan_core.h>
#include <vulkan/vk_layer.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#ifndef VK_LAYER_EXPORT
#define VK_LAYER_EXPORT __attribute__((visibility("default")))
#endif

static PFN_vkGetInstanceProcAddr g_next_gipa;
static PFN_vkGetDeviceProcAddr g_next_gdpa;
static PFN_GetPhysicalDeviceProcAddr g_next_gpdpa;
static PFN_vkGetPhysicalDeviceFormatProperties g_next_fp;
static PFN_vkGetPhysicalDeviceFormatProperties2 g_next_fp2;
static VkInstance g_instance;

static int dbg(void) { return getenv("P60_VK_LAYER_DEBUG") != NULL; }

static VKAPI_ATTR void VKAPI_CALL p60_fp(VkPhysicalDevice pd, VkFormat fmt, VkFormatProperties *out) {
    if (!g_next_fp) { memset(out, 0, sizeof(*out)); return; }
    g_next_fp(pd, fmt, out);
    if (fmt == VK_FORMAT_R16G16B16A16_SFLOAT) {
        out->linearTilingFeatures &= ~VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT;
        out->optimalTilingFeatures &= ~VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT;
        if (dbg()) fprintf(stderr, "p60vklimit: masked RGBA16F storage (fp)\n");
    }
}

static VKAPI_ATTR void VKAPI_CALL p60_fp2(VkPhysicalDevice pd, VkFormat fmt, VkFormatProperties2 *out) {
    if (!g_next_fp2) { memset(out, 0, sizeof(*out)); return; }
    g_next_fp2(pd, fmt, out);
    if (fmt == VK_FORMAT_R16G16B16A16_SFLOAT) {
        out->formatProperties.linearTilingFeatures &= ~VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT;
        out->formatProperties.optimalTilingFeatures &= ~VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT;
        if (dbg()) fprintf(stderr, "p60vklimit: masked RGBA16F storage (fp2)\n");
    }
}

static VKAPI_ATTR VkResult VKAPI_CALL p60_create_instance(const VkInstanceCreateInfo *ci,
        const VkAllocationCallbacks *alloc, VkInstance *instance) {
    const VkLayerInstanceCreateInfo *chain = (const VkLayerInstanceCreateInfo *)ci->pNext;
    while (chain && !(chain->sType == VK_STRUCTURE_TYPE_LOADER_INSTANCE_CREATE_INFO &&
                      chain->function == VK_LAYER_LINK_INFO)) {
        chain = (const VkLayerInstanceCreateInfo *)chain->pNext;
    }
    if (!chain || !chain->u.pLayerInfo) return VK_ERROR_INITIALIZATION_FAILED;
    PFN_vkGetInstanceProcAddr next_gipa = chain->u.pLayerInfo->pfnNextGetInstanceProcAddr;
    PFN_GetPhysicalDeviceProcAddr next_gpdpa = chain->u.pLayerInfo->pfnNextGetPhysicalDeviceProcAddr;
    ((VkLayerInstanceCreateInfo *)chain)->u.pLayerInfo = chain->u.pLayerInfo->pNext;
    PFN_vkCreateInstance next_create = (PFN_vkCreateInstance)next_gipa(NULL, "vkCreateInstance");
    if (!next_create) return VK_ERROR_INITIALIZATION_FAILED;
    VkResult res = next_create(ci, alloc, instance);
    if (res != VK_SUCCESS) return res;
    g_next_gipa = next_gipa;
    g_next_gpdpa = next_gpdpa;
    g_instance = *instance;
    g_next_fp = (PFN_vkGetPhysicalDeviceFormatProperties)next_gipa(*instance, "vkGetPhysicalDeviceFormatProperties");
    g_next_fp2 = (PFN_vkGetPhysicalDeviceFormatProperties2)next_gipa(*instance, "vkGetPhysicalDeviceFormatProperties2");
    if (!g_next_fp2)
        g_next_fp2 = (PFN_vkGetPhysicalDeviceFormatProperties2)next_gipa(*instance, "vkGetPhysicalDeviceFormatProperties2KHR");
    if (dbg()) fprintf(stderr, "p60vklimit: instance created next_fp=%p next_fp2=%p\n", (void*)g_next_fp, (void*)g_next_fp2);
    return VK_SUCCESS;
}


static VKAPI_ATTR VkResult VKAPI_CALL p60_create_device(VkPhysicalDevice pd,
        const VkDeviceCreateInfo *ci, const VkAllocationCallbacks *alloc, VkDevice *device) {
    const VkLayerDeviceCreateInfo *chain = (const VkLayerDeviceCreateInfo *)ci->pNext;
    while (chain && !(chain->sType == VK_STRUCTURE_TYPE_LOADER_DEVICE_CREATE_INFO &&
                      chain->function == VK_LAYER_LINK_INFO)) {
        chain = (const VkLayerDeviceCreateInfo *)chain->pNext;
    }
    if (!chain || !chain->u.pLayerInfo) return VK_ERROR_INITIALIZATION_FAILED;
    PFN_vkGetInstanceProcAddr next_gipa = chain->u.pLayerInfo->pfnNextGetInstanceProcAddr;
    PFN_vkGetDeviceProcAddr next_gdpa = chain->u.pLayerInfo->pfnNextGetDeviceProcAddr;
    ((VkLayerDeviceCreateInfo *)chain)->u.pLayerInfo = chain->u.pLayerInfo->pNext;
    PFN_vkCreateDevice next_create = (PFN_vkCreateDevice)next_gipa(g_instance, "vkCreateDevice");
    if (!next_create) return VK_ERROR_INITIALIZATION_FAILED;
    VkResult res = next_create(pd, ci, alloc, device);
    if (res == VK_SUCCESS) g_next_gdpa = next_gdpa;
    if (dbg()) fprintf(stderr, "p60vklimit: create device res=%d next_gdpa=%p\n", res, (void*)g_next_gdpa);
    return res;
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL p60_gipa(VkInstance instance, const char *name);
static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL p60_gdpa(VkDevice device, const char *name) {
    if (g_next_gdpa) return g_next_gdpa(device, name);
    return NULL;
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL p60_gpdpa(VkInstance instance, const char *name) {
    if (!strcmp(name, "vkGetPhysicalDeviceFormatProperties")) return (PFN_vkVoidFunction)p60_fp;
    if (!strcmp(name, "vkGetPhysicalDeviceFormatProperties2") ||
        !strcmp(name, "vkGetPhysicalDeviceFormatProperties2KHR")) return (PFN_vkVoidFunction)p60_fp2;
    if (g_next_gpdpa) return g_next_gpdpa(instance, name);
    return NULL;
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL p60_gipa(VkInstance instance, const char *name) {
    if (!name) return NULL;
    if (!strcmp(name, "vkGetInstanceProcAddr")) return (PFN_vkVoidFunction)p60_gipa;
    if (!strcmp(name, "vkCreateInstance")) return (PFN_vkVoidFunction)p60_create_instance;
    if (!strcmp(name, "vkCreateDevice")) return (PFN_vkVoidFunction)p60_create_device;
    if (!strcmp(name, "vkGetDeviceProcAddr")) return (PFN_vkVoidFunction)p60_gdpa;
    if (!strcmp(name, "vkGetPhysicalDeviceFormatProperties")) return (PFN_vkVoidFunction)p60_fp;
    if (!strcmp(name, "vkGetPhysicalDeviceFormatProperties2") ||
        !strcmp(name, "vkGetPhysicalDeviceFormatProperties2KHR")) return (PFN_vkVoidFunction)p60_fp2;
    if (!instance) return NULL;
    if (!g_next_gipa) return NULL;
    return g_next_gipa(instance, name);
}

VK_LAYER_EXPORT VKAPI_ATTR VkResult VKAPI_CALL vkNegotiateLoaderLayerInterfaceVersion(VkNegotiateLayerInterface *v) {
    if (v->loaderLayerInterfaceVersion > CURRENT_LOADER_LAYER_INTERFACE_VERSION)
        v->loaderLayerInterfaceVersion = CURRENT_LOADER_LAYER_INTERFACE_VERSION;
    v->pfnGetInstanceProcAddr = p60_gipa;
    v->pfnGetDeviceProcAddr = p60_gdpa;
    v->pfnGetPhysicalDeviceProcAddr = p60_gpdpa;
    if (dbg()) fprintf(stderr, "p60vklimit: negotiated interface v%u\n", v->loaderLayerInterfaceVersion);
    return VK_SUCCESS;
}

VK_LAYER_EXPORT VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL vkGetInstanceProcAddr(VkInstance instance, const char *name) {
    return p60_gipa(instance, name);
}
VK_LAYER_EXPORT VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL vkGetDeviceProcAddr(VkDevice device, const char *name) {
    return p60_gdpa(device, name);
}
