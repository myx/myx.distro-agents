#!/usr/bin/env awk

# Takes a comma-separated list of labels, read with -F,. Gives the JSON object `{"labels":[...]}` of its labels that are not empty, in order.
{
	printf "{\"labels\":[" ;
	for ( fieldIndex = 1 ; fieldIndex <= NF ; fieldIndex++ ) { if ( $fieldIndex != "" ) { printf "%s\"%s\"", ( labelCount++ ? "," : "" ), $fieldIndex ; } ; } ;
	printf "]}\n" ;
}
