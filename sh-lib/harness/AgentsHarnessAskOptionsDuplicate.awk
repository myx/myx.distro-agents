#!/usr/bin/env awk

# Takes the options of a question, one a line, each starting with the word that answers it (a leading `- ` is dropped). Gives the first such word, lower case, that an earlier option started with, and nothing where all differ.
{ sub( /^- /, "" ) ; optionWord = tolower( $1 ) ; if ( optionWord != "" && seenWord[optionWord]++ ) { print optionWord ; exit ; } ; }
