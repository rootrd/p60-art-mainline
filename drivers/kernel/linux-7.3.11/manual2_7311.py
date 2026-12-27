from pathlib import Path
S = Path('/root/linux-7.3.11-p60')
p = S/'drivers/firmware/efi/libstub/fdt.c'
s = p.read_text()
# Insert builtin selection before secure boot block if not already
marker = "\t/*\n\t * Unauthenticated device tree data is a security hazard"
if "p60_builtin = true;" not in s:
    assert marker in s
    builtin = """#ifdef CONFIG_ARM64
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
\t/* X */
\t}
"""
    # wrap existing secure block: find start/end
    start = s.index(marker)
    end_marker = "\tif (fdt_addr) {\n\t\tefi_info(\"Using DTB from command line\n\");\n\t} else {\n"
    end = s.index(end_marker, start)
    secure = s[start:end]
    indented = ''.join(('\t'+ln if ln.strip() else ln) for ln in secure.splitlines(True))
    replacement = builtin.split('\t/* X */\n\t}\n')[0] + "\tif (!p60_builtin) {\n" + indented + "\t}\n\n"
    replacement += "\tif (p60_builtin) {\n\t\tefi_info(\"Using built-in P60 DTB\n\");\n\t} else if (fdt_addr) {\n\t\tefi_info(\"Using DTB from command line\n\");\n\t} else {\n"
    s = s[:start] + replacement + s[end+len(end_marker):]
    p.write_text(s)
    print('patched fdt.c builtin wrap')
else:
    print('fdt.c builtin already present')
s = p.read_text()
if "if (!p60_builtin)\n\t\tefi_free(fdt_size_allocated" not in s:
    old = "fail:\n\tefi_free(fdt_size_allocated, fdt_addr);\n"
    assert old in s
    s = s.replace(old, "fail:\n\tif (!p60_builtin)\n\t\tefi_free(fdt_size_allocated, fdt_addr);\n", 1)
    p.write_text(s)
    print('patched fdt.c fail free')

# dsi_host edits
p = S/'drivers/gpu/drm/msm/dsi/dsi_host.c'
s = p.read_text()
old = ("\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n"
       "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_H_TOTAL(hdisplay) |\n"
       "\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_V_TOTAL(mode->vdisplay));\n"
       "\t}\n}\n")
new = ("\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n"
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
if "REG_DSI_CMD_MDP_STREAM1_CTRL" not in s:
    assert old in s
    s = s.replace(old, new, 1)
    print('patched dsi_host stream1')
else:
    print('dsi_host stream1 already present')
old2 = ("\t\tif (msm_host->dsc &&\n"
        "\t\t    !msm_dsi_host_is_wide_bus_enabled(&msm_host->base)) {\n"
        "\t\t\tdev_warn(&msm_host->pdev->dev,\n"
        "\t\t\t\t \"RGB101010 with DSC but without widebus, may need extra changes\n\");\n"
        "\t\t}\n"
        "\t}\n\n"
        "\tret = dsi_dev_attach(msm_host->pdev);\n")
new2 = ("\t\tif (msm_host->dsc &&\n"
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
if "P60RGB101010: force" not in s:
    assert old2 in s, "attach block not found"
    s = s.replace(old2, new2, 1)
    print('patched dsi_host attach')
p.write_text(s)
