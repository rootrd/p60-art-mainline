from pathlib import Path
S=Path('/root/linux-7.3.11-p60')
p=S/'drivers/firmware/efi/libstub/fdt.c'
s=p.read_text()
bad='\t\tefi_info("Using built-in P60 DTB\n");\n'
# The file contains a literal newline inside the C string: '"Using built-in P60 DTB\n");'
bad2='\t\tefi_info("Using built-in P60 DTB\n");\n'
if '"Using built-in P60 DTB\n");' in s:
    s=s.replace('\t\tefi_info("Using built-in P60 DTB\n");\n', '\t\tefi_info("Using built-in P60 DTB\n");\n')
    p.write_text(s); print('fixed fdt newline')
else:
    print('fdt newline not found or already fixed')
p=S/'drivers/gpu/drm/msm/dsi/dsi_host.c'
s=p.read_text()
if 'pr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC\n");' in s:
    s=s.replace('pr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC\n");', 'pr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC\n");')
    p.write_text(s); print('fixed dsi newline')
else:
    print('dsi newline ok')
