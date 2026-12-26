#!/bin/sh
export LD_PRELOAD="/usr/lib/p60-storage-shim.so${LD_PRELOAD:+:$LD_PRELOAD}"
exec /usr/lib/denial-apps/settings.real "$@"
