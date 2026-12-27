#!/bin/sh
# P60 Art audio bring-up (ADSP + q6/APR + VA DMIC + TFA9874 speaker on Senary MI2S).
# Independent of DRM/display; ADSP is brought up by p60-power-adc.service.
set -u
export PATH=/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/sbin:/usr/local/bin
LOG=/var/log/p60-audio-up.log
R=$(uname -r)
AUD=/opt/p60audio; [ -d "$AUD/$R" ] && AUD="$AUD/$R"
SND=/opt/p60snd; [ -d "$SND/$R" ] && SND="$SND/$R"
MOD=/opt/p60audio/modules; [ -d "$MOD/$R" ] && MOD="$MOD/$R"
SNDMOD=/opt/p60snd/modules; [ -d "$SNDMOD/$R" ] && SNDMOD="$SNDMOD/$R"
WIFIMOD=/opt/p60wifi/modules; [ -d "$WIFIMOD/$R" ] && WIFIMOD="$WIFIMOD/$R"

log() { printf '%s p60-audio: %s\n' "$(date -Is 2>/dev/null || date)" "$*"; }
exec >>"$LOG" 2>&1
log "begin"

loaded() { grep -q "^$1 " /proc/modules 2>/dev/null; }
load() {
    name=$1
    path=$2
    if loaded "$name"; then
        log "already loaded $name"
        return 0
    fi
    if [ ! -r "$path" ]; then
        log "missing $path"
        return 1
    fi
    if insmod "$path"; then
        log "loaded $name"
        return 0
    fi
    if loaded "$name"; then
        log "loaded $name (race)"
        return 0
    fi
    log "FAILED insmod $name ($path)"
    return 1
}
wait_state() {
    path=$1
    want=$2
    secs=$3
    i=0
    while [ "$i" -lt "$secs" ]; do
        [ -r "$path" ] && [ "$(cat "$path" 2>/dev/null)" = "$want" ] && return 0
        i=$((i + 1))
        sleep 1
    done
    return 1
}
wait_path() {
    path=$1
    secs=$2
    i=0
    while [ "$i" -lt "$secs" ]; do
        [ -e "$path" ] && return 0
        i=$((i + 1))
        sleep 1
    done
    return 1
}

# ADSP must already be running from p60-power-adc.service.
if ! wait_state /sys/class/remoteproc/remoteproc0/state running 30; then
    log "ADSP not running"
    exit 1
fi

# qrtr transport must be available before opening the q6 APM/PRM channels.
load qrtr "$WIFIMOD/qrtr.ko" || exit 1
load qrtr_smd "$AUD/qrtr-smd.ko" || exit 1
load qcom_pdr_msg "$MOD/qcom_pdr_msg.ko" || exit 1
load pdr_interface "$MOD/pdr_interface.ko" || exit 1

load apr "$MOD/apr.ko" || exit 1
load q6core "$MOD/q6core.ko" || exit 1
load snd_q6dsp_common "$MOD/snd-q6dsp-common.ko" || exit 1
load soundcore "$MOD/soundcore.ko" || exit 1
load snd "$MOD/snd.ko" || exit 1
load snd_timer "$MOD/snd-timer.ko" || exit 1
load snd_pcm "$MOD/snd-pcm.ko" || exit 1
load snd_compress "$MOD/snd-compress.ko" || exit 1
load snd_pcm_dmaengine "$MOD/snd-pcm-dmaengine.ko" || exit 1
load snd_soc_core "$MOD/snd-soc-core.ko" || exit 1
load snd_q6apm "$MOD/snd-q6apm.ko" || exit 1
load q6apm_dai "$MOD/q6apm-dai.ko" || exit 1
load q6prm "$MOD/q6prm.ko" || exit 1
load q6prm_clocks "$MOD/q6prm-clocks.ko" || exit 1
load qcom_pd_mapper "$AUD/qcom_pd_mapper.ko" || exit 1

# Wait for both APR/GPR services from ADSP.
i=0
while [ "$i" -lt 30 ]; do
    [ -e /sys/bus/aprbus/devices/gprsvc:service:2:1 ] && \
    [ -e /sys/bus/aprbus/devices/gprsvc:service:2:2 ] && break
    i=$((i + 1))
    sleep 1
done
if [ ! -e /sys/bus/aprbus/devices/gprsvc:service:2:1 ] || \
   [ ! -e /sys/bus/aprbus/devices/gprsvc:service:2:2 ]; then
    log "APR services not ready after 30s"
    exit 1
fi
log "APR services ready"

# 7.3.11 q6apm-lpass-dais looks up mi2s mclk/bclk from its DT children only at
# probe time. Apply the phandle helper and card overlay (which creates dai@93
# with its bclk clock) and wait for the q6prm clock provider before probing it.
load p60addphandle "$SND/p60addphandle.ko" || exit 1
load p60audioout "$SND/p60audioout.ko" || exit 1
i=0
while [ "$i" -lt 20 ]; do
    ls /sys/bus/platform/drivers/q6prm-lpass-clock/*clock-controller >/dev/null 2>&1 && break
    i=$((i + 1))
    sleep 1
done
load q6apm_lpass_dais "$MOD/q6apm-lpass-dais.ko" || exit 1

# Load the LPI pinctrl drivers and apply all VA-macro DT fixups BEFORE
# enabling the codec node.  p60vaovl sets codec@33f0000 status="okay",
# which triggers va_macro probe immediately; qcom,dmic-sample-rate and
# pinctrl-0 must already be present at that point or the driver falls back
# to the wrong DMIC divider and never applies the DMIC pin configuration.
load pinctrl_lpass_lpi "$SNDMOD/pinctrl-lpass-lpi.ko" || exit 1
load pinctrl_sm8450_lpass_lpi "$SNDMOD/pinctrl-sm8450-lpass-lpi.ko" || exit 1
load p60vaovl2 "$SND/p60vaovl2.ko" || exit 1
load p60vaovl3 "$SND/p60vaovl3.ko" || exit 1
load p60vaovl4 "$SND/p60vaovl4.ko" || exit 1
load snd_soc_lpass_macro_common "$SNDMOD/snd-soc-lpass-macro-common.ko" || exit 1
load snd_soc_lpass_va_macro "$SNDMOD/snd-soc-lpass-va-macro.ko" || exit 1
load p60vaovl "$SND/p60vaovl.ko" || exit 1

load snd_soc_tfa9872 "$SND/snd-soc-tfa9872.ko" || exit 1
load soundwire_bus "$SNDMOD/soundwire-bus.ko" || exit 1
load snd_soc_qcom_common "$SNDMOD/snd-soc-qcom-common.ko" || exit 1
load snd_soc_qcom_sdw "$SNDMOD/snd-soc-qcom-sdw.ko" || exit 1
load snd_soc_sc8280xp "$SNDMOD/snd-soc-sc8280xp.ko" || exit 1

if ! wait_path /dev/snd/pcmC0D2c 15; then
    log "capture PCM device did not appear"
    exit 1
fi
if ! grep -q "SM8450HDK" /proc/asound/cards 2>/dev/null; then
    log "sound card SM8450HDK not present"
    exit 1
fi

# P60 Art has two TFA9874 smart PAs on i2c-1: 0x34 (top speaker, TDM
# slot 0 / left channel, already in the card overlay) and 0x35 (bottom
# speaker, ADS1 high, TDM slot 1 / right channel).  Instantiate the
# second one and switch it from the driver's default L register set to
# the stock tfa9874_1 / POWER_ON_R configuration.  The PA auto-enables
# its amplifier when the Senary MI2S clocks start.
if [ -r /usr/local/sbin/p60-pa2-init.py ]; then
    if python3 /usr/local/sbin/p60-pa2-init.py >>"$LOG" 2>&1; then
        log "bottom PA (tfa9874@0x35) configured"
    else
        log "warning: bottom PA init failed"
    fi
else
    log "warning: bottom PA init script missing"
fi

# TFA9874/Senary MI2S (LPI I2S2) pin functions.  DMIC pins are owned and
# configured by the VA macro pinctrl state above and must not be remuxed.
if [ ! -d /sys/kernel/debug/pinctrl ]; then
    mount -t debugfs none /sys/kernel/debug 2>/dev/null || true
fi
P=/sys/kernel/debug/pinctrl/3440000.pinctrl/pinmux-select
if [ -w "$P" ]; then
    for x in "gpio10 i2s2_clk" "gpio11 i2s2_ws" "gpio15 i2s2_data" "gpio16 i2s2_data"; do
        echo "$x" > "$P" && log "pinmux $x ok" || log "pinmux $x failed"
    done
else
    log "warning: pinmux-select not writable"
fi

# Set VA mixer controls using direct ALSA control ioctls (no libasound needed).
if [ -r /usr/local/sbin/p60-audio-mix-ioctl.py ]; then
    if python3 /usr/local/sbin/p60-audio-mix-ioctl.py >>"$LOG" 2>&1; then
        log "mixer configured"
    else
        log "warning: mixer script failed"
    fi
else
    log "warning: mixer ioctl script missing"
fi

log "success: card=$(tr '\n' ' ' </proc/asound/cards 2>/dev/null)"
exit 0
