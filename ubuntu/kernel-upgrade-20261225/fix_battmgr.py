from pathlib import Path
p=Path('/root/linux-7.3.11-p60/drivers/power/supply/qcom_battmgr.c')
s=p.read_text()
if '#include <linux/of.h>' not in s:
    s=s.replace('#include <linux/module.h>\n', '#include <linux/module.h>\n#include <linux/of.h>\n', 1)
    p.write_text(s)
    print('added linux/of.h')
else:
    print('already has of.h')
