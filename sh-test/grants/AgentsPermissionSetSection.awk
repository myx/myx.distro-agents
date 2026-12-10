## Takes a permission-set post; -v sectionHead=<its heading line>. Gives the lines under that heading up to the first blank one,
## or every line to the end of the post with -v toEnd=1.
$0 == sectionHead { inSection = 1 ; next ; }
inSection && /^$/ && ! toEnd { exit ; }
inSection { print ; }
