savedcmd_p60slpiovl.mod := printf '%s\n'   p60slpiovl.o | awk '!x[$$0]++ { print("./"$$0) }' > p60slpiovl.mod
