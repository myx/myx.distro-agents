#!/usr/bin/env awk
## Takes no input.
## Prints one conversations.replies body of Slack's own shape on one line, its messages padded until the body holds at least 2 MB.
BEGIN {
	bodyText = "" ;
	rowCount = 0 ;
	while ( length( bodyText ) < 2000000 ) {
		rowText = sprintf( "reply %d: a message of ordinary length, padded out so the body reaches the size this check needs. ", rowCount ) ;
		tsText = sprintf( "17937%05d.%06d", 10000 + rowCount, rowCount * 7 % 1000000 ) ;
		bodyText = bodyText ( rowCount == 0 ? "" : "," ) "{\"type\":\"message\",\"user\":\"U0BODY\",\"text\":\"" rowText "\",\"ts\":\"" tsText "\",\"thread_ts\":\"1793710000.000100\",\"reply_count\":2,\"latest_reply\":\"1793710002.000014\",\"reply_users\":[\"U0BODY\",\"U0OTHER\"],\"reactions\":[{\"name\":\"thumbsup\",\"users\":[\"U0OTHER\"],\"count\":1}],\"blocks\":[{\"type\":\"rich_text\",\"elements\":[{\"type\":\"rich_text_section\",\"elements\":[{\"type\":\"text\",\"text\":\"" rowText "\"}]}]}],\"files\":[{\"id\":\"F0BODY\",\"name\":\"a report.pdf\",\"size\":1234,\"mimetype\":\"application/pdf\"}],\"metadata\":{\"event_type\":\"t\",\"event_payload\":{\"sender\":\"U0SENDER\",\"tracking\":\"event\",\"session\":\"s-1\"}}}" ;
		rowCount++ ;
	} ;
	printf "{\"ok\":true,\"messages\":[%s],\"has_more\":false}\n", bodyText ;
}
