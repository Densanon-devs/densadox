# DensaDox

A reverse zip: a file is *lifted* into a small plan (only what is particular to this file; its kind says the rest:
layout, defaults, structure; repeated facts named once) and the plan is *built* back into the file, byte for byte, or
into other formats.

## Download

**[DensaDox 1.0](https://github.com/Densanon-devs/densadox/releases/latest)**: ready-built, nothing else to install.

- **Mac** (Intel and Apple Silicon, macOS 11+): open `DensaDox.dmg`, double-click **Install DensaDox**. Right-click any
  file in Finder → Quick Actions → **Deflate**; right-click a `.dox` → **Inflate**.
- **Windows** (10 and 11): run `DensaDox-setup.exe` (no admin rights needed). Right-click any file in Explorer →
  **Deflate (DensaDox)**; right-click a `.dox` → **Inflate (DensaDox)** (Windows 11: under "Show more options").

The downloads are built from `densadox.outline` in this repository by the Densa assembler; building it yourself gives
the same bytes.

## Building

This repository holds DensaDox as a plan: `densadox.outline`. It is the whole program. Build it with the Densa
assembler (`kind: cli`), which makes a Python program (`build/cli.py`) and a single Rust binary (`build/rust/app`).
Edit the outline and build again; there is no other source to change. Both builds pack the same bits.
The `.dox` format, and the promise that every version reads every older file: [docs/FORMAT.md](docs/FORMAT.md).

The coder itself (context mixing, JPEG and deflate) comes from the assembler's `coder` kit, a shared logic library
the outline calls as `coder.pack`, `coder.unpack`, `coder.jpeg`, `coder.unjpeg`, `coder.unzip` and `coder.rezip`.

    densadox lift FILE [-o PLAN] [--exact]     a file -> its plan (--exact: a raw plan when the kind's is not byte-exact)
    densadox build PLAN [--to FORMAT] [-o OUT] a plan -> its file, or another format
    densadox pack FILE [-o OUT]                lift, then pack the plan to bits (binary .dox)
    densadox unpack PACKED [-o PLAN]           a packed plan -> its text plan (build reads packed plans too)
    densadox deflate FILE                      a file -> FILE.dox beside it, kept only when it builds back the same bytes
    densadox inflate FILE.dox                  a .dox -> its file beside it (never over an existing file)
    densadox verify FILE...                    lift + pack, build both back, compare bytes; sizes: file, zip -9, xz -9e,
                                               plan, packed

`tests/run.sh` (after building) verifies every example on the Python build and the Rust binary, and plans lifted by one,
built by the other.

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
lifts this way. Base64 is only the *text* plan's form (it makes the bytes a third larger); a packed plan never holds
base64: `DXR` and `DXZ` code the bytes themselves.

## Packed plans (`pack`)

`pack` keeps the smallest of these boxes (all byte-exact, all checked):

    DXP  the coded text plan                           (doc / table / data files)
    DXR  the coded file bytes                          (raw or hand-written files)
    DXZ  the coded file with its deflate streams        (zip / docx / xlsx / jar, gzip, PNG, PDF FlateDecode ...)
         inflated: precomp
    DXJ  a baseline JPEG: its markers coded as bytes,   (.jpg from cameras, phones, image tools)
         its scan as DCT coefficients
    DXS  the file stored as it is                      (never more than the file + 3 bytes)

**Precomp (`DXZ`).** Compressed data looks random to any model, so it is undone first. Pack finds deflate streams
(gzip headers, zip local headers, zlib headers: PNG IDAT, PDF `/FlateDecode`, anything zlib wrote), inflates each, and
searches the zlib settings (level 1-9, memLevel 8/9, strategy default/filtered, the window from the header) that
deflate the inflated bytes back to *exactly* the stream in the file. A stream that matches is kept as its settings
(4 bytes) plus the inflated data, which the coder models; a stream nothing matches stays as it is. A PNG whose image
data is split over many IDAT chunks of one size is joined first (the chunk size is kept; CRCs are re-made). The whole
box is rebuilt and compared with the file before it is kept. Both builds deflate with the system zlib (the library
Python's zlib links), so they re-make the same bytes.

**The coder.** A binary arithmetic coder driven by context mixing, integer arithmetic only, so the Python build and
the Rust binary pack the same bits. Pack picks one of two model sets by the bytes (the choice and a record length go
in the box header):

- text (few control bytes, lines under 160 bytes on average): eleven hashed models: orders 0-3 and 5; the cell above
  in the same column of the line above (`,` `|` tab fields); the line lead (spaces so far, or the byte after them,
  with the indent and last character of the line before); the word with the two punctuation bytes before it; the
  first byte of the line with the word; the indent with the word; the two characters above. A match model predicts
  the byte that followed the last time the 3 bytes before were seen, more strongly the longer the match. Two logistic
  mixers (weights by line lead, match and the bits so far; and by the byte before and the column) are averaged, then
  an order-1 SSE stage. Before coding, the models read a built-in prime text (~4.9 KB of Python, TypeScript, Rust and
  markdown), so small files start with trained statistics.
- binary: orders 0-2, a match model, a record model (a record length found as the coder goes, from bytes that
  repeat at one distance: pixel, sample or struct size; context: the bytes one and two records back), 16/32-bit
  word contexts (position in the word, bytes -2 and -4), and a second record model on a row length: the image row
  for PNG (from IHDR: width x channels x depth + the filter byte) and BMP (the padded row), else the distance whose
  byte differences have the lowest entropy (the best of the 8 most common repeat distances, when it beats plain
  bytes). Sparse contexts (byte -2 alone, bytes -3/-4) and a word model were tried and dropped: no gain over these.

**JPEG (`DXJ`).** A baseline or extended-sequential Huffman JPEG (8-bit, one interleaved scan, any sampling,
restart markers) is taken apart: the bytes before the scan and after it (EXIF, ICC, thumbnails, anything after EOI)
are coded as they are; the scan's Huffman code is decoded to the quantised DCT coefficients, and those are coded by a
model of their own instead of Huffman. Pack rebuilds the scan from the coefficients with the file's own Huffman
tables (restart markers, padding bits and 0xFF stuffing as the file has them) and keeps the box only when the rebuilt
file is the same bytes. The model codes each block as: the count of non-zero coefficients in the 7x7 interior; the
interior in zigzag order until that count is used up; the first row and column, each predicted from the neighbouring
block across the border (the pixels either side of a block border are close, so the 1-D sums of both blocks'
dequantised coefficients at the border should match); then DC, predicted the same way from the blocks above and to
the left. Every value is coded as zero / unary bit length / sign / mantissa bits, each bit mixed from seven contexts
(position, non-zeros left, the same coefficient in the blocks above, left and above-left, the coefficients beside it
in the block, the luma block for chroma, the predictions), then an APM. Integer arithmetic only, so both builds pack
the same bits. Progressive, arithmetic-coded, 12-bit, lossless, multi-scan or damaged JPEGs fall back to `DXR` (about
1% off). On a set of test JPEGs (photos and artwork of 50 KB-22 MB, thumbnails, 4:4:4 / 4:2:0 / 4:2:2 / grey,
restart markers): 16-64% smaller, typically 20-35%, where `xz -9e` gains 0-5% on the larger files. The Rust build packs
and unpacks about 400 KB a second (a 2.1 MB, 6.4-megapixel photo: about 5 s each way, 440-480 MB of memory).

## What packs and what does not

Packing removes *redundancy*: anything a model can predict. Some files have almost none left, and no lossless coder
can make them smaller; DensaDox stores them (`DXS`, 3 bytes over the file):

- **Random or encrypted data** (keys, `.enc`, `.gpg`, an encrypted zip): every byte is as likely as any other, so
  there is nothing to predict. This is a limit of mathematics (counting), not of the coder.
- **MP3, AAC, MP4 / H.264 / HEVC video, WebP, HEIC, progressive JPEG**: already entropy-coded by their own lossy
  codecs (Huffman or arithmetic coding of quantised transform coefficients). Their bytes look random until the codec's
  own coding is undone; only a format-specific model that decodes the coefficients and re-codes them gains. DensaDox
  has one for baseline JPEG (`DXJ`, above); progressive JPEG and the others are not done yet.
- **Deflate made by something other than zlib** (Apple's image tools, 7-Zip, libdeflate, zopfli, some PDF writers):
  inflating is easy, but no zlib setting re-makes those exact bytes, so the stream stays compressed (a preflate-style
  diff of the encoder's choices would be the next step). The same holds for `.xz`, `.bz2`, `.zst`, `.7z`, `.rar`
  inside a file: only deflate is undone.

What does pack: text and plans (the kinds), uncompressed images (BMP, PNG after precomp: often 50-100x), audio PCM
(WAV, about 25% below the file), databases and executables (close to xz), zip-based documents (docx, xlsx, jar)
and gzip files once their streams are inflated, and baseline JPEG (`DXJ`: typically 20-35% below the file).

Speed: the Rust build prints the coder's ints and tables as native Rust (the assembler proves which values are only
ever ints): about 150-300 KB a second a coder pass on a 2017 laptop CPU (pack codes the plan and the raw file and
keeps the smaller: about half that); the Python build a few KB a second. Same packed bits on both. The coder's
4M-entry table is read at random 11 times a bit, so memory, not the code, is what limits it now.

## Predictor model

Not yet used by the coder: a small byte-level model that predicts the next byte, to be mixed into the coder as one
more input. `s5d256` is a GPT-2-style model (6.45M parameters, vocabulary of 256 bytes, context of 256 bytes),
trained from scratch for 2 epochs on 121 MB of Densanon's own tracked repository files (code, markdown, plans and
data files). Files whose paths suggested secrets or student records were excluded; held-out sets and third-party
clones were excluded. No third-party datasets and no outside model were used. On `examples/real/guide.md` (3075
bytes, not in the training data): `xz -9e` 1652 bytes, this coder 1228, and the model alone about 880 (an estimate of
the ideal code length). It is much slower than the coder, so it will be an option, not the default.

## License

Apache License 2.0: see `LICENSE` and `NOTICE`.
