---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# contact-item.organisation — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the contacts store's own form, written by `AgentsTools.ContactsRecord.decl.include`. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

One organisation, `contacts/organisations/<organisation-id>.md`. Collected and merged with `--collect-organisation`.

# Contract

- Kind `contact-item.organisation`: store contacts, type word `contact-organisation`.
- Filename: `contacts/organisations/<organisation-id>.md`. The id is lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen.
- The writer writes no `document-contract` key. The kind is read from the file's place and its `type` key.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind. `optional` is present when it applies. `writer`: `member` is written by a member. `tooling` is written by the store, never by a member's hand.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `type` | required | tooling | `literal contact-organisation` | The record's kind, written whole by the store. |
| `organisation-id` | required | tooling | `text` | The organisation's id. Lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen. |
| `display-name` | optional | tooling | `text` | The name shown. |
| `domain` | optional | tooling | `text` | The organisation's domain. |
| `note` | optional | tooling | `text` | A standing note. |
| `document-contract` | optional | member | `literal contact-item.organisation` | Names this contract. The contacts writer writes none. |

## Value forms

- `literal` — exactly the text shown after it.
- `text` — free text on one line.

## Body

- After the frontmatter: a `# Organisation: <name-or-id>` title line, a blank line, a `## Log` heading, then the dated log lines.
- A log line starts `- ` and holds a `date-time`, the acting member, and the change.

## Rules

- [store] A member never writes a key whose writer is `tooling`. The store writes the record whole.
- [store] The record is committed as every board and inbox write is.
- [judged] The `## Log` holds one dated line per change.
