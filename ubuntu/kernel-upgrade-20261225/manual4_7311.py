from pathlib import Path
p = Path('/root/linux-7.3.11-p60/drivers/gpu/drm/msm/dsi/dsi_host.c')
s = p.read_text()
if 'P60RGB101010: force' not in s:
    a = s.index('static int dsi_host_attach(')
    b = s.index('\tret = dsi_dev_attach(msm_host->pdev);\n', a)
    ins = ('\t/* P60: vendor requires 2 DSC slices per packet and RGB101010 for 10bpc */\n'
           '\tif (msm_host->dsc) {\n'
           '\t\tmsm_host->dsc_slice_per_pkt = 2;\n'
           '\t\tif (msm_host->dsc->bits_per_component == 10) {\n'
           '\t\t\tmsm_host->format = MIPI_DSI_FMT_RGB101010;\n'
           '\t\t\tpr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC\n");\n'
           '\t\t}\n'
           '\t}\n\n')
    s = s[:b] + ins + s[b:]
    p.write_text(s)
    print('patched attach')
else:
    print('attach already')
