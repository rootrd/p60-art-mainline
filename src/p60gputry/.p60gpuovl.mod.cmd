savedcmd_p60gpuovl.mod := printf '%s\n'   p60gpuovl.o | awk '!x[$$0]++ { print("./"$$0) }' > p60gpuovl.mod
