## Takes the output of `diff`; gives `<n> removed, <m> added`, the lines that start `<` and `>`.
/^</ { removedCount++ ; }
/^>/ { addedCount++ ; }
END { printf "%d removed, %d added\n", removedCount + 0, addedCount + 0 ; }
