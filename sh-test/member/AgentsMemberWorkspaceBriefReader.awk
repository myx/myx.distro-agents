## Takes a brief; gives `<n>:<m>`, how many of its skillset-reader lines name the harness's own Skill and the native client's.
/^skillset-reader: Skill / { ownCount++ ; }
/^skillset-reader: mcp__myx_distro__Skill / { nativeCount++ ; }
END { printf "%d:%d", ownCount, nativeCount ; }
