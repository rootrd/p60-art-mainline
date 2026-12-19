savedcmd_p60thp_input.mod := printf '%s\n'   p60thp_input.o | awk '!x[$$0]++ { print("./"$$0) }' > p60thp_input.mod
