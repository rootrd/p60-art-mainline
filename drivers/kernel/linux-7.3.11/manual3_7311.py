from pathlib import Path
S = Path('/root/linux-7.3.11-p60')
p = S/'drivers/firmware/efi/libstub/fdt.c'
lines = p.read_text().splitlines(True)
if not any('p60_builtin = true;' in l for l in lines):
    sec = next(i for i,l in enumerate(lines) if 'Unauthenticated device tree data' in l) - 1
    assert lines[sec].strip() == '/*', repr(lines[sec])
    ifa = next(i for i,l in enumerate(lines) if i > sec and l == '\tif (fdt_addr) {\n')
    sec_lines = lines[sec:ifa]
    indented = [('\t'+l if l.strip() else l) for l in sec_lines]
    builtin = [
        '#ifdef CONFIG_ARM64\n',
        '\t/*\n',
        '\t * The Mu UEFI firmware on the P60 only provides a generic SM8475 FDT\n',
        '\t * through the EFI config table and does not pass dtb=. Prefer the P60\n',
        '\t * board DTB linked into this stub.\n',
        '\t */\n',
        '\tif (fdt_check_header(p60_dtb_start) == 0) {\n',
        '\t\tfdt_addr = (uintptr_t)p60_dtb_start;\n',
        '\t\tfdt_size = p60_dtb_end - p60_dtb_start;\n',
        '\t\tp60_builtin = true;\n',
        '\t}\n',
        '#endif\n',
        '\n',
        '\tif (!p60_builtin) {\n',
    ]
    new_head = [
        '\tif (p60_builtin) {\n',
        '\t\tefi_info("Using built-in P60 DTB\n");\n',
        '\t} else if (fdt_addr) {\n',
    ]
    lines = lines[:sec] + builtin + indented + ['\t}\n', '\n'] + new_head + lines[ifa+1:]
    p.write_text(''.join(lines))
    print('patched fdt.c wrap')
else:
    print('fdt.c wrap already')
s = p.read_text()
if '\tif (!p60_builtin)\n\t\tefi_free(fdt_size_allocated' not in s:
    old = 'fail:\n\tefi_free(fdt_size_allocated, fdt_addr);\n'
    assert old in s
    s = s.replace(old, 'fail:\n\tif (!p60_builtin)\n\t\tefi_free(fdt_size_allocated, fdt_addr);\n', 1)
    p.write_text(s); print('patched fail free')

p = S/'drivers/gpu/drm/msm/dsi/dsi_host.c'
s = p.read_text()
if 'REG_DSI_CMD_MDP_STREAM1_CTRL' not in s:
    old = ('\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n'
           '\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_H_TOTAL(hdisplay) |\n'
           '\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_V_TOTAL(mode->vdisplay));\n'
           '\t}\n}\n')
    assert old in s
    new = ('\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM0_TOTAL,\n'
           '\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_H_TOTAL(hdisplay) |\n'
           '\t\t\tDSI_CMD_MDP_STREAM0_TOTAL_V_TOTAL(mode->vdisplay));\n\n'
           '\t\t/* P60 vendor also writes STREAM1 CTRL/TOTAL with same values */\n'
           '\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM1_CTRL,\n'
           '\t\t\tDSI_CMD_MDP_STREAM1_CTRL_WORD_COUNT(wc) |\n'
           '\t\t\tDSI_CMD_MDP_STREAM1_CTRL_VIRTUAL_CHANNEL(\n'
           '\t\t\t\t\tmsm_host->channel) |\n'
           '\t\t\tDSI_CMD_MDP_STREAM1_CTRL_DATA_TYPE(\n'
           '\t\t\t\t\tMIPI_DSI_DCS_LONG_WRITE));\n'
           '\t\tdsi_write(msm_host, REG_DSI_CMD_MDP_STREAM1_TOTAL,\n'
           '\t\t\tDSI_CMD_MDP_STREAM1_TOTAL_H_TOTAL(hdisplay) |\n'
           '\t\t\tDSI_CMD_MDP_STREAM1_TOTAL_V_TOTAL(mode->vdisplay));\n'
           '\t}\n}\n')
    s = s.replace(old, new, 1); print('patched stream1')
else: print('stream1 already')
if 'P60RGB101010: force' not in s:
    old2 = ('\t\tif (msm_host->dsc &&\n'
            '\t\t    !msm_dsi_host_is_wide_bus_enabled(&msm_host->base)) {\n'
            '\t\t\tdev_warn(&msm_host->pdev->dev,\n'
            '\t\t\t\t "RGB101010 with DSC but without widebus, may need extra changes\n");\n'
            '\t\t}\n'
            '\t}\n\n'
            '\tret = dsi_dev_attach(msm_host->pdev);\n')
    assert old2 in s, 'attach block not found'
    new2 = ('\t\tif (msm_host->dsc &&\n'
            '\t\t    !msm_dsi_host_is_wide_bus_enabled(&msm_host->base)) {\n'
            '\t\t\tdev_warn(&msm_host->pdev->dev,\n'
            '\t\t\t\t "RGB101010 with DSC but without widebus, may need extra changes\n");\n'
            '\t\t}\n'
            '\t}\n\n'
            '\t/* P60: vendor requires 2 DSC slices per packet and RGB101010 for 10bpc */\n'
            '\tif (msm_host->dsc) {\n'
            '\t\tmsm_host->dsc_slice_per_pkt = 2;\n'
            '\t\tif (msm_host->dsc->bits_per_component == 10) {\n'
            '\t\t\tmsm_host->format = MIPI_DSI_FMT_RGB101010;\n'
            '\t\t\tpr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC\n");\n'
            '\t\t}\n'
            '\t}\n\n'
            '\tret = dsi_dev_attach(msm_host->pdev);\n')
    s = s.replace(old2, new2, 1); print('patched attach')
else: print('attach already')
p.write_text(s)
