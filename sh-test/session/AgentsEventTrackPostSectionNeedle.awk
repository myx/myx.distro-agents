## Takes a flattened post; the environment's rigNeedle holds a text. Gives `<n>:<m>`, the boxes of one section and the lines holding the text.
/^blocks\.[0-9]+\.child_blocks=\[1$/ { sectionCount++ ; }
index( $0, ENVIRON["rigNeedle"] ) { needleCount++ ; }
END { print sectionCount + 0 ":" needleCount + 0 ; }
