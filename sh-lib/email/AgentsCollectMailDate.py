#!/usr/bin/env python3
## AgentsCollectMailDate.py -- the UTC date of one message as the naming Rule writes it: RFC822 on stdin, YYYYMMDDTHHmmZ on stdout, - if unreadable.
## AgentsTools.Collect.decl.include names the note of a message by it; nothing else is read or kept.

import datetime
import email
import sys
from email import policy
from email.utils import parsedate_to_datetime

try:
    message = email.message_from_bytes(sys.stdin.buffer.read(), policy=policy.default)
    moment = parsedate_to_datetime(str(message["Date"]))
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=datetime.timezone.utc)
    sys.stdout.write(moment.astimezone(datetime.timezone.utc).strftime("%Y%m%dT%H%MZ") + "\n")
except Exception:
    sys.stdout.write("-\n")
