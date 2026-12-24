---
maintainers: magic-librarian, magic-devops, magic-coordinator, magic-architect, human-owner
---
# confluence-item.product-card — page contract

Normative contract: the `## Sections` table below. The tooling reads it, so the table is the rule and the prose is its gloss. A product card is one Confluence page, in storage format, that tells a reader what a product is, who builds it, where it runs, which repositories hold it and whom to ask. The tooling reads two of its tables as data (`--product-card-read`, `--product-card-declares`), so those tables keep their column names. Measured 2026-12-24 on three cards of the MDV MAGIC space: Keycloak, NDBP and NDLS. Their sections come in different orders, and one has a section the others lack.

## Contents

- Summary
- Sections
- Rules
- Reading and saving

## Summary

- Kind `confluence-item.product-card`: store confluence, type word `product-card`.
- The document is a page body in Confluence storage format. A section is an `<h2>` heading and what follows it up to the next `<h2>`.
- Order is free. A section the table does not name is allowed and is not read as data.
- The page that holds the text `Whom to ask` and the text `Who builds and maintains it` is a card. The search in the setting `MDAT_PRODUCT_CARDS_CQL` finds cards by those two texts.

## Sections

`presence`: `required` is on every card, `optional` is there where it applies. `shape`: `text` is paragraphs or lists with no table, `table` is one table whose header row holds the columns in `columns`, in that order. `columns` for a `table` names the header cells. For a `Where it runs` table the first column may be any word, since cards call it `Where` or `Stage`, so it is written `*`. `field` is the row word the tooling prints for each body row of a table that it reads as data, and `-` for a section nobody reads as data.

| heading | presence | shape | columns | field |
|---|---|---|---|---|
| What it does | required | text | - | - |
| Who it is for | required | text | - | - |
| The parts | required | table | Part, What it is | - |
| Who builds and maintains it | required | text | - | - |
| State | required | text | - | - |
| Where it runs | required | table | *, What runs there | - |
| Repositories | required | table | Repository, What it holds | CARD-REPOSITORY |
| Whom to ask | required | table | Question, Ask | CARD-ASK |

## Rules

- `contract-section`: a required heading is missing. The row names it.
- `contract-duplicate`: a heading of the table stands twice.
- `contract-shape`: a section the table says is a table holds no table, or a text section holds one.
- `contract-columns`: the header cells of a table are not the columns of its row, in that order.
- `contract-row`: a body row of a table that is read as data has fewer cells than its header, or an empty first cell.
- A heading the table does not name is not checked.
- Text is not measured: a state, a name or a sentence is for a person to read.

## Reading and saving

- `DistroAgentsTools.fn.sh --intern-doc-validate confluence-item.product-card <file>` checks a page body. With `--from-stdin` it checks text before it is saved. Run it before a page is created or updated.
- `DistroAgentsContacts.fn.sh --product-card-read <id>` checks the page first and says each fault on standard error. A page that fails prints no row and the call ends 1. Where it passes, a table with a `field` prints a row `<field>` for each body row, the cells a TAB apart.
