## Takes a run's summary.txt; gives its UNOWNED-TESTS line and the indented names under it.
/^UNOWNED-TESTS/ { print ; namedSection = 1 ; next ; }
namedSection && /^  / { print ; next ; }
namedSection { exit ; }
