## Takes an ask's record; gives the question as posted, what follows `# Question asked`, its leading blank lines left out.
inBody && ( NF || bodySeen ) { bodySeen = 1 ; print ; }
$0 == "# Question asked" { inBody = 1 ; }
