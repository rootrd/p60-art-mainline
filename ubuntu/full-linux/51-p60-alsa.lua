-- P60: SM8450-HDK has no UCM/ACP profile; use legacy ALSA PCM nodes and software volume.
table.insert(alsa_monitor.rules, {
  matches = {
    {
      { "device.name", "matches", "alsa_card.platform-p60-snd" },
    },
  },
  apply_properties = {
    ["api.alsa.use-acp"] = false,
    ["api.alsa.use-ucm"] = false,
    ["api.alsa.soft-mixer"] = true,
    ["api.alsa.ignore-dB"] = true,
  },
})
