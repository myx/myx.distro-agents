## Whether a conversation file shows the Decisions ahead of its first thread. Takes the conversation file; prints `first` or `not first`.
/^### Decisions \(from / { decisionsAt = NR ; }
/^## Thread / { threadAt = NR ; }
END { print ( decisionsAt && threadAt && decisionsAt < threadAt ) ? "first" : "not first" ; }
