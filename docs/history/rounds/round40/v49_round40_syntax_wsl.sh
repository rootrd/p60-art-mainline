#!/bin/bash
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round40
python3 - "$S/v49_round40_return_probe.py" <<'PYEOF'
import ast,sys
ast.parse(open(sys.argv[1]).read())
print("PY_OK")
PYEOF
bash -n "$S/v49_round40_capture.sh" && echo SH_OK
sha256sum "$S/p60q6rret.ko"
tail -5 "$S/p60q6rret_build.log"
