from pathlib import Path
S = Path('/root/linux-7.3.11-p60')

def edit(rel, old, new, count=1):
    p = S / rel
    s = p.read_text()
    assert old in s, f"missing in {rel}: {old[:80]!r}"
    s = s.replace(old, new, count)
    p.write_text(s)
    print('patched', rel)

# 1. clk-rcg2: add 8/21 pixel frac ratio
edit('drivers/clk/qcom/clk-rcg2.c',
     "\t{ 16, 35},\n\t{ 4, 15},\n\t{ }\n",
     "\t{ 16, 35},\n\t{ 4, 15},\n\t{ 8, 21 },\n\t{ }\n")

# 2. efi libstub Makefile: link p60-dtb.o
edit('drivers/firmware/efi/libstub/Makefile',
     "lib-$(CONFIG_ARM64)\t\t+= kaslr.o arm64.o arm64-stub.o smbios.o\n",
     "lib-$(CONFIG_ARM64)\t\t+= kaslr.o arm64.o arm64-stub.o smbios.o p60-dtb.o\n")
edit('drivers/firmware/efi/libstub/Makefile',
     "CFLAGS_arm32-stub.o\t\t:= -DTEXT_OFFSET=$(TEXT_OFFSET)\n",
     "CFLAGS_arm32-stub.o\t\t:= -DTEXT_OFFSET=$(TEXT_OFFSET)\n"
     "AFLAGS_p60-dtb.o\t\t:= -I$(srctree)/drivers/firmware/efi/libstub\n"
     "$(obj)/p60-dtb.o: $(srctree)/drivers/firmware/efi/libstub/p60.dtb\n")

# 3. efi fdt.c: prefer embedded P60 DTB
edit('drivers/firmware/efi/libstub/fdt.c',
     "#include \"efistub.h\"\n",
     "#include \"efistub.h\"\n\n"
     "#ifdef CONFIG_ARM64\n"
     "/* P60 board DTB linked into the arm64 EFI stub; see p60-dtb.S. */\n"
     "extern const u8 p60_dtb_start[], p60_dtb_end[];\n"
     "#endif\n")
edit('drivers/firmware/efi/libstub/fdt.c',
     "\tunsigned long fdt_size_allocated = 0;\n\tunsigned long fdt_addr = 0;\n\tunsigned long fdt_size = 0;\n",
     "\tunsigned long fdt_size_allocated = 0;\n\tunsigned long fdt_addr = 0;\n\tunsigned long fdt_size = 0;\n\tbool p60_builtin = false;\n")
old_secure = """\t/*
\t * Unauthenticated device tree data is a security hazard, so ignore
\t * 'dtb=' unless UEFI Secure Boot is disabled.  We assume that secure
\t * boot is enabled if we can't determine its state.
\t */
\tif (!IS_ENABLED(CONFIG_EFI_ARMSTUB_DTB_LOADER) ||
\t    efi_get_secureboot() != efi_secureboot_mode_disabled) {
\t\tif (strstr(cmdline_ptr, "dtb="))
\t\t\tefi_err("Ignoring DTB from command line.\n");
\t} else {
\t\tstatus = efi_load_dtb(image, &fdt_addr, &fdt_size_allocated);

\t\tif (status != EFI_SUCCESS && status != EFI_NOT_READY) {
\t\t\tefi_err("Failed to load device tree!\n");
\t\t\tgoto fail;
\t\t}
\t\tfdt_size = fdt_size_allocated;
\t}

\tif (fdt_addr) {
\t\tefi_info("Using DTB from command line\n");
\t} else {
"""
new_secure = """#ifdef CONFIG_ARM64
\t/*
\t * The Mu UEFI firmware on the P60 only provides a generic SM8475 FDT
\t * through the EFI config table and does not pass dtb=. Prefer the P60
\t * board DTB linked into this stub.
\t */
\tif (fdt_check_header(p60_dtb_start) == 0) {
\t\tfdt_addr = (uintptr_t)p60_dtb_start;
\t\tfdt_size = p60_dtb_end - p60_dtb_start;
\t\tp60_builtin = true;
\t}
#endif

\tif (!p60_builtin) {
\t\t/*
\t\t * Unauthenticated device tree data is a security hazard, so ignore
\t\t * 'dtb=' unless UEFI Secure Boot is disabled.  We assume that secure
\t\t * boot is enabled if we can't determine its state.
\t\t */
\t\tif (!IS_ENABLED(CONFIG_EFI_ARMSTUB_DTB_LOADER) ||
\t\t    efi_get_secureboot() != efi_secureboot_mode_disabled) {
\t\t\tif (strstr(cmdline_ptr, "dtb="))
\t\t\t\tefi_err("Ignoring DTB from command line.\n");
\t\t} else {
\t\t\tstatus = efi_load_dtb(image, &fdt_addr, &fdt_size_allocated);

\t\t\tif (status != EFI_SUCCESS && status != EFI_NOT_READY) {
\t\t\t\tefi_err("Failed to load device tree!\n");
\t\t\t\tgoto fail;
\t\t\t}
\t\t\tfdt_size = fdt_size_allocated;
\t\t}
\t}

\tif (p60_builtin) {
\t\tefi_info("Using built-in P60 DTB\n");
\t} else if (fdt_addr) {
\t\tefi_info("Using DTB from command line\n");
\t} else {
"""
edit('drivers/firmware/efi/libstub/fdt.c', old_secure, new_secure)
edit('drivers/firmware/efi/libstub/fdt.c',
     "fail:\n\tefi_free(fdt_size_allocated, fdt_addr);\n",
     "fail:\n\tif (!p60_builtin)\n\t\tefi_free(fdt_size_allocated, fdt_addr);\n")

# 4. dsi_host.c: P60 stream1 + force 10bpc RGB101010 & 2 slices/pkt
edit('drivers/gpu/drm/msm/dsi/dsi_host.c',
     "\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n"
     "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_H_TOTAL(hdisplay) |\n"
     "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_V_TOTAL(mode->vdisplay));\n"
     "\t}\n}\n",
     "\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n"
     "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_H_TOTAL(hdisplay) |\n"
     "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_V_TOTAL(mode->vdisplay));\n\n"
     "\t\t/* P60 vendor also writes STREAM1 CTRL/TOTAL with same values */\n"
     "\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM1_CTRL,\n"
     "\t\t\tDSI_CMD_MDP_STREAM1_CTRL_WORD_COUNT(wc) |\n"
     "\t\t\tDSI_CMD_MDP_STREAM1_CTRL_VIRTUAL_CHANNEL(\n"
     "\t\t\t\t\tmsm_host->channel) |\n"
     "\t\t\tDSI_CMD_MDP_STREAM1_CTRL_DATA_TYPE(\n"
     "\t\t\t\t\tMIPI_DSI_DCS_LONG_WRITE));\n"
     "\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM1_TOTAL,\n"
     "\t\t\tDSI_CMD_MDP_STREAM1_TOTAL_H_TOTAL(hdisplay) |\n"
     "\t\t\tDSI_CMD_MDP_STREAM1_TOTAL_V_TOTAL(mode->vdisplay));\n"
     "\t}\n}\n")
edit('drivers/gpu/drm/msm/dsi/dsi_host.c',
     "\t\tif (msm_host->dsc &&\n"
     "\t\t    !msm_dsi_host_is_wide_bus_enabled(&msm_host->base)) {\n"
     "\t\t\tdev_warn(&msm_host->pdev->dev,\n"
     "\t\t\t\t \"RGB101010 with DSC but without widebus, may need extra changes\n\");\n"
     "\t\t}\n"
     "\t}\n\n"
     "\tret = dsi_dev_attach(msm_host->pdev);\n",
     "\t\tif (msm_host->dsc &&\n"
     "\t\t    !msm_dsi_host_is_wide_bus_enabled(&msm_host->base)) {\n"
     "\t\t\tdev_warn(&msm_host->pdev->dev,\n"
     "\t\t\t\t \"RGB101010 with DSC but without widebus, may need extra changes\n\");\n"
     "\t\t}\n"
     "\t}\n\n"
     "\t/* P60: vendor requires 2 DSC slices per packet and RGB101010 for 10bpc */\n"
     "\tif (msm_host->dsc) {\n"
     "\t\tmsm_host->dsc_slice_per_pkt = 2;\n"
     "\t\tif (msm_host->dsc->bits_per_component == 10) {\n"
     "\t\t\tmsm_host->format = MIPI_DSI_FMT_RGB101010;\n"
     "\t\t\tpr_info(\"P60RGB101010: force 30bpp DST format for 10bpc DSC\n\");\n"
     "\t\t}\n"
     "\t}\n\n"
     "\tret = dsi_dev_attach(msm_host->pdev);\n")
