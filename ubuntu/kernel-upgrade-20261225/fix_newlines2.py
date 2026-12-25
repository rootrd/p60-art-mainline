from pathlib import Path
BSN = chr(92) + 'n'
def join_broken(path, needle, replacement_line):
    p = Path(path)
    lines = p.read_text().splitlines(True)
    out = []
    i = 0
    changed = False
    while i < len(lines):
        if needle in lines[i] and not lines[i].rstrip().endswith('");') and i + 1 < len(lines) and lines[i+1].strip() == '");':
            out.append(replacement_line + '\n')
            i += 2
            changed = True
        else:
            out.append(lines[i])
            i += 1
    if changed:
        p.write_text(''.join(out))
    print(path, 'changed' if changed else 'unchanged')
S='/root/linux-7.3.11-p60/'
join_broken(S+'drivers/firmware/efi/libstub/fdt.c', 'efi_info("Using built-in P60 DTB', '\t\tefi_info("Using built-in P60 DTB' + BSN + '");')
join_broken(S+'drivers/gpu/drm/msm/dsi/dsi_host.c', 'pr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC', '\t\t\tpr_info("P60RGB101010: force 30bpp DST format for 10bpc DSC' + BSN + '");')
