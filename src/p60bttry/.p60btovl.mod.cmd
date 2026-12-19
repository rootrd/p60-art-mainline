savedcmd_p60btovl.mod := printf '%s\n'   p60btovl.o | awk '!x[$$0]++ { print("./"$$0) }' > p60btovl.mod
