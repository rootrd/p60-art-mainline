#!/bin/bash
cd /root/linux-sm8450-liuqin || exit 2
echo GIT_TOP=$(git rev-parse --show-toplevel)
echo GIT_DESCRIBE=$(git describe --always --dirty --long --tags 2>&1)
echo GIT_HEAD=$(git rev-parse HEAD)
echo GIT_STATUS; git status --short | head -80
echo GIT_LOG; git log -8 --oneline --decorate -- sound/soc/qcom/qdsp6/q6apm-dai.c | cat
echo DIFF_STAT; git diff --stat -- sound/soc/qcom/qdsp6/q6apm-dai.c sound/soc/qcom/qdsp6/q6apm.c sound/soc/qcom/qdsp6/q6apm.h | cat
echo DIFF_HEAD_DAI; git diff HEAD -- sound/soc/qcom/qdsp6/q6apm-dai.c | head -160
echo VERSION; head -6 Makefile
echo LOCAL_SHA; sha256sum sound/soc/qcom/qdsp6/q6apm-dai.c sound/soc/qcom/qdsp6/q6apm.c
echo BUILD_DIRS; ls -ld /root/linux-sm8450-liuqin /root/linux-sm8450-liuqin/.git 2>&1
