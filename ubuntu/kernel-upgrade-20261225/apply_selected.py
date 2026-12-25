import re, subprocess, pathlib, sys
S = pathlib.Path('/root/linux-7.3.11-p60')
diff = pathlib.Path('/mnt/o/agent-tmp/p60_art_kernel6.17_worktree.diff').read_text()
parts = re.split(r'(?=^diff --git )', diff, flags=re.M)
want = {
 'drivers/bluetooth/hci_qca.c',
 'drivers/clk/qcom/dispcc-sm8450.c',
 'drivers/firmware/efi/efi-init.c',
 'drivers/firmware/efi/libstub/efi-stub-helper.c',
 'drivers/firmware/efi/libstub/efistub.h',
 'drivers/gpu/drm/Makefile',
 'drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c',
 'drivers/gpu/drm/msm/disp/dpu1/dpu_hw_dsc.c',
 'drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c',
 'drivers/of/fdt.c',
 'include/linux/of_fdt.h',
 'drivers/pinctrl/qcom/pinctrl-msm.c',
 'drivers/power/supply/qcom_battmgr.c',
 'drivers/tty/serial/qcom_geni_serial.c',
}
for p in parts:
    m = re.match(r'diff --git a/(\S+) b/(\S+)', p)
    if not m: continue
    fn = m.group(1)
    if fn not in want:
        continue
    print('=== applying', fn)
    r = subprocess.run(['patch','-p1','--forward','--no-backup-if-mismatch','--reject-file=-'], cwd=S, input=p.encode(), capture_output=True)
    out = r.stdout.decode() + r.stderr.decode()
    print(out[-2500:])
