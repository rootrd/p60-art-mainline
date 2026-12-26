# tqftpserv with TFTP `seek`/`rsize` support

The P60 Art's SM8450 modem requests MCFG files using TFTP options `rsize` and
`seek`. The old `/usr/bin/tqftpserv` deployed in the Arch rebuild ignored
`seek`, so platform MCFG loading failed and the modem stayed in `DMS offline`
with `DeviceNotReady` even with a ready SIM card.

Built from upstream `linux-msm/tqftpserv` (commit `eb4b9a0`, 2026-12-26) with
`libqrtr.h` from `linux-msm/qrtr`, linked against the device's
`/usr/lib/libqrtr.so.1` and lzma/zstd. Binary md5:
`aca9943458675b85d3d9a32bb94986b7`. Backup old binary on device:
`/root/p60-boot-backup/tqftpserv.bak_20261226`.
