# Round57 — UI step2 + tonight's end state (2026-12-19 ~00:30)

- UI: xfconf xfce4-desktop /desktop-icons/style=0 → desktop icons hidden; restarted xfdesktop; screenshot ui_screen_adapted2.png shows black desktop + top bar + bottom dock.
- BT: hci0 created, QCA version 0xfc00 times out. pwrseq verified: gpio81 goes high during retries (gpio watch 34.0→40.5s), so BT_EN power sequence is working. With enable-gpios legacy path we get deferred probe (vddbtcxmx supply is not a registered regulator), so reverted to pwrseq path. Remaining: UART flow/baud/response issue.
- SSC: Debian apt has no libssc (only libsscm Scheme). Need build libssc from source; not done.
- Camera: not solved (no SM8450 CAMSS mainline support).
- All other services remain up (display 120Hz, audio, battery, GPU, ADC, SLPI, touch driver, WiFi).
