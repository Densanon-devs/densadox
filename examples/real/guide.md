# DensaDox

A reverse zip: a file is *lifted* into a small plan (only what is particular to this file; its kind says the rest:
layout, defaults, structure; repeated facts named once) and the plan is *built* back into the file, byte for byte, or
into other formats. Built *by* the assembler (`kind: cli`) from `densadox.outline`: the Python
program build/cli.py, or one Rust binary, build/rust/app.

    densadox lift FILE [-o PLAN] [--exact]     a file -> its plan (--exact: a raw plan when the kind's is not byte-exact)
    densadox build PLAN [--to FORMAT] [-o OUT] a plan -> its file, or another format
    densadox verify FILE...                    lift, build back, compare bytes; plan vs file bytes, shrink, raw plan size

`tests/run.sh` verifies every example on the Python build and the Rust binary, and plans lifted by one, built by the other.

## Plan shape (every kind)

    KIND [SUB] [FORMAT]        line 1
    key: value                 header fields (a value goes on over indented lines)
    facts                      repeated phrases, named once: {key} in any value or the body is the phrase
     key: phrase
                               a blank line, then the body

Lift picks the kind by extension (`.md`/`.txt` doc, `.csv` table, `.json` data, anything else raw), names the facts
that save bytes, and checks that the plan builds the same bytes; when not, it says which line differs.

## Kinds

**doc** `doc letter|note|report [txt|md]` (builds txt, md, html, pdf). Fields: letter `from`, `date`, `to`, `re`,
`sign`; note `title`; report `title`, `author`, `date` (`date: 2026-03-14`, printed 14 March 2026; empty: none; left
out: today). Body: `# heading` (to `###`), paragraphs, `- bullets`, `1. numbers`, `| table | rows |`, `> quotes`.
txt is wrapped at 72 with underlined headings; lift unwraps it. Files DensaDox wrote come back byte-exact; a
hand-written file comes back as the doc kind writes it (verify names the first line that differs).

**table** `table` (builds csv, md, html, txt, pdf). Body: the header line as it is; then rules, one per column, until
a blank line; then the rows without the ruled columns, as CSV:

    COLUMN: VALUE              every row has VALUE
    COLUMN: START..            1, 2, 3 ... (a date: a day apart); START..+7 / START..-1 another step

Fields: `same: ^` (a `^` cell is the cell above), `eol: crlf`. Quoted cells are kept as written.

**data** `data` (builds json). Fields: `indent: 4|none` (default 2), `ascii: no`, `newline: no`. Body, one space per
level: `key: JSON` a value; `key:` an object (its keys below); `key: -` a list (its items below as `- ...`);
`key: * k1, k2 = RULE, k3` a list of objects sharing one shape, one row of JSON values per object below, ruled keys
(the table's `VALUE` / `START..` rules) left out of the rows. A root that is not an object is a `- ...` item.

**raw** `raw [zlib]` (builds the file). Body: the bytes (zlib-compressed when that is smaller) as base64. Anything
lifts this way; photos, audio and compressed files only get this, and base64 makes them a third larger.
