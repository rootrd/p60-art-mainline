#!/bin/sh
export LD_PRELOAD="/usr/lib/p60-storage-shim.so${LD_PRELOAD:+:$LD_PRELOAD}"
# P60 Art: GPUI's compute backdrop blur is corrupted on Turnip/Adreno 730;
# hide RGBA16F storage so GPUI takes its render-pass blur path.
export VK_INSTANCE_LAYERS="VK_LAYER_P60_no_rgba16_storage${VK_INSTANCE_LAYERS:+:$VK_INSTANCE_LAYERS}"
# P60 Art: Turnip's tiled GMEM path leaves missing/black regions when Settings
# scrolls in a translucent (glass/blur) window; render Turnip passes in sysmem.
export TU_DEBUG="sysmem${TU_DEBUG:+,$TU_DEBUG}"
exec /usr/lib/denial-apps/settings.real "$@"
