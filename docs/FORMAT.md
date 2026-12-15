# The .dox format

Version 1 (2026-12-14). This document describes every byte of a `.dox` file, and the rule that keeps every
`.dox` ever written readable by every later DensaDox.

## The promise

**Every version of DensaDox reads every `.dox` file any earlier version wrote, and builds the same bytes from it.**

A `.dox` never needs converting. New versions only *add* forms (a new tag, a new kind); they never change what an
existing tag or kind means. A form that is retired for writing is still read forever.

## Two forms

A `.dox` file is one of two things, told apart by its first two bytes:

| First bytes | Form | What it is |
|---|---|---|
| `DX` | **packed plan** | binary: a 3-byte tag, then the tag's body (below) |
| anything else | **text plan** | UTF-8 text: the file's plan, readable and editable |

A text plan never starts with `DX`: its first line is a kind word (below), always lower case.

## Text plans

UTF-8, lines separated by `\n` (a reader also accepts `\r\n`). Three parts:

1. **Line 1, the kind:** `doc KIND [FORMAT]`, `table`, `data`, or `raw [zlib]`.
   - `doc`: a document (KIND names its shape: `letter`, `note` or `report`); FORMAT is the format the file
     was in (`md`, `txt`, `html`, ...), the kind's first format when left out.
   - `table`: CSV. `data`: JSON. `raw`: any other bytes, carried as they are.
2. **Fields:** `name: value` lines, up to the first blank line. A value continues on following lines that start
   with one space. An optional `facts` line opens a block of ` name: value` lines: repeated facts named once and
   referred to from the body.
3. **Body:** everything after the first blank line.

What a kind's fields and body mean, and how they build back into the file byte for byte, is defined by the kind.
The reference is `densadox.outline` in this repository: `parse` reads a plan, `make` builds it.

## Packed plans

```
"DX" + one tag letter      3 bytes
body                       the rest of the file
```

| Tag | Body | Builds |
|---|---|---|
| `DXS` | the file's bytes, **stored** as they are | the file (a raw plan of it) |
| `DXP` | a **coded stream** of the text plan (UTF-8) | the text plan, then the file |
| `DXR` | a coded stream of the file's bytes | the file (a raw plan of it) |
| `DXZ` | a coded stream of a **deflate payload** (below) | the payload, re-deflated into the file |
| `DXJ` | a **JPEG box** (below) | the JPEG file |

A writer may use any tag that builds the file's exact bytes; DensaDox writes the smallest. `DXS` is always
possible, so a packed plan is never more than the file plus 3 bytes.

A reader that meets a tag it does not know must stop with an error naming the tag, never guess. (Only a file from a
newer DensaDox can carry one.)

### Numbers

`varint`: an unsigned integer in 7-bit groups, low group first; every byte but the last has its top bit set
(LEB128). `0` is the single byte `00`; `300` is `AC 02`.

### Coded stream (`DXP`, `DXR`, `DXZ`)

```
varint hint      which model codes the stream, and its settings
varint length    the decoded length in bytes
bits             the arithmetic-coded bits, to the end of the file
```

The bits are binary arithmetic coding driven by context mixing, in integer arithmetic only, so every platform
decodes the same bytes. `hint` bit 0 picks the model: `0` the text model, `1` the binary model, whose settings are
`hint >> 1`. The text model first reads a fixed built-in prime text, so that common words cost little from the
first byte.

The models are defined by their reference implementation: the `coder` kit that `densadox.outline` calls
(`coder.pack` / `coder.unpack`), part of the Densa assembler. A model is never changed in place: a coder that would
decode any existing stream differently gets a new tag, and the old tag keeps the old coder.

### Deflate payload (`DXZ`)

For a file holding deflate streams (gzip members, ZIP entries such as Office files, zlib streams such as PNG image
data and PDF streams): the streams are stored inflated, with the settings that re-deflate each one to its exact
original bytes.

```
varint size          0; for a PNG whose image data is in several chunks, the chunk length (the chunks are joined
                     into one before, and split back into chunks of this length after)
varint count         the number of deflate streams
count times:
  varint gap         bytes of the file before this stream (since the previous one)
  varint n           the stream's inflated length
  4 bytes            level, memLevel, strategy, window bits (deflate settings)
then:                the file's bytes with each stream replaced by its inflated bytes
```

Building: copy each `gap`, re-deflate each stream's `n` bytes with its settings as a raw deflate stream (zlib's
deflate with negative window bits; any zlib or gzip header and trailer stay in the gap bytes), then copy the rest. A payload is only written when this rebuild gives the original
bytes on the writing machine.

### JPEG box (`DXJ`)

```
varint meta_length   the decoded length of the non-image bytes
varint hint          the coded stream's model (as above)
varint k             the coded stream's length in bytes
k bytes              a coded stream of the JPEG's non-image bytes (headers, tables, trailer, one padding byte)
the rest             the image's coefficients, coded by the JPEG model
```

Building: decode the headers, decode the coefficients against them, and write the baseline JPEG scan, which gives
the original file byte for byte (DensaDox writes `DXJ` only after checking that). Progressive JPEGs and others the
model does not read are packed under another tag.

## File names

A `.dox` beside its file is named `FILE.dox` (`notes.txt.dox`), so inflating gives back the name. Programs that
open `.dox` files should treat both forms as one type.

## Checking an implementation

`tests/run.sh` builds every example from its plan and from its packed plan and compares the bytes; plans packed by
one build of DensaDox are built by the other.
