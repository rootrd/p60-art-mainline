savedcmd_p60powerovl.mod := printf '%s\n'   p60powerovl.o | awk '!x[$$0]++ { print("./"$$0) }' > p60powerovl.mod
