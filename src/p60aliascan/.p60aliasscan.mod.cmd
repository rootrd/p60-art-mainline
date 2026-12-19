savedcmd_p60aliasscan.mod := printf '%s\n'   p60aliasscan.o | awk '!x[$$0]++ { print("./"$$0) }' > p60aliasscan.mod
