# @oberon/mime

Media types, multipart bodies, Content-Disposition, transfer encodings and the text in mail headers, for Oberon-07z.
Build and read file uploads and mail bodies as plain values, or stream a body of any size
through your own buffers without a heap. HTTP and SMTP themselves are not here.

```oberon
MODULE Main;
IMPORT MIME, Multipart := MIME.Multipart, Text, IO, Out := IO.Console;

PROCEDURE Say(line: STRING);
BEGIN ASSERT(Out.PrintLine(line) = IO.Ok)
END Say;

(* What a server does with an upload. *)
PROCEDURE Receive(contentType: STRING; body: BYTES): INTEGER;
VAR form: Multipart.Reader; part: Multipart.Part; value, safe: STRING; status: INTEGER;
BEGIN
  status := Multipart.Open(form, contentType, body);
  IF status = MIME.Ok THEN status := Multipart.Next(form, part) END;
  WHILE status = MIME.Ok DO
    IF Multipart.IsFile(part) THEN
      (* The name is "" if none is certain, and SafeFileName refuses that too. *)
      IF MIME.SafeFileName(Multipart.FileName(part), safe) # MIME.Ok THEN safe := "upload.bin" END;
      Say("file " + safe + ", " + Text.FromInt(LEN(part.content)) + " bytes")
    ELSIF Multipart.AsText(part, value) = MIME.Ok THEN
      Say("field " + Multipart.Name(part) + " = " + value)
    END;
    status := Multipart.Next(form, part)
  END
RETURN status
END Receive;

PROCEDURE main(): INTEGER;
VAR form: Multipart.Writer; contentType: STRING; body: BYTES; status: INTEGER;
BEGIN
  (* What a client does to send one. *)
  Multipart.StartForm(form);
  status := Multipart.AddField(form, "title", "Low tide");
  IF status = MIME.Ok THEN
    status := Multipart.AddFile(form, "photo", "../beach.txt", "text/plain", Text.Encode("sand\r\n"))
  END;
  IF status = MIME.Ok THEN status := Multipart.Finish(form, contentType, body) END;
  IF status = MIME.Ok THEN status := Receive(contentType, body) END;
  IF status # MIME.Done THEN Say(MIME.Describe(status)) END
RETURN ORD(status # MIME.Done)
END main;
END Main.
```

It prints:

```text
field title = Low tide
file beach.txt, 6 bytes
```

Every value here, readers and writers included, can be assigned and never needs closing.

## Install

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/mime 1.0.0
gritpack add @oberon/stdlib 1.0.0
```

Then put the program above in `src/main.ob` and run it with `oberon run`.

## Read a body

`IMPORT MIME, Multipart := MIME.Multipart;`

| Call | Result |
|---|---|
| `Multipart.Open(reader, contentType, body)` | Start on a `BYTES` body with its Content-Type text |
| `Multipart.OpenBoundary(reader, boundary, body)` | The same when only the boundary is known |
| `Multipart.Next(reader, part)` | `MIME.Ok` with a complete part, `MIME.Done` after the last, or a failure |
| `Multipart.ErrorAt(reader)` | Offset in the body of what stopped `Next`, or -1 |

A failure leaves `part` alone and repeats on every later call. Parts come one at a time, so a
body can fail after good parts. If you need all or nothing, wait for `MIME.Done` before you act.

| Call on a part | Result |
|---|---|
| `part.content` | The bytes exactly as they stand in the body |
| `Multipart.Name(part)` | The form field, or `""` |
| `Multipart.IsFile(part)` | Whether anything in its headers says that it is a file, see below |
| `Multipart.FileName(part)` | The file name if one is certain, or `""` |
| `Multipart.Disposition(part, d)` | The same as a record, or why there is none |
| `Multipart.AsText(part, value)` | The content as a `STRING`, transfer encoding undone, from the character sets below |
| `Multipart.Decode(part, data, at)` | The content as `BYTES`, transfer encoding undone |
| `Multipart.ContentType(part, media)` | Its media type, or the default of RFC 2046 |
| `Multipart.Header(part, name, value)` | The first header with this name, or `FALSE` |
| `Multipart.HeaderCount(part)`, `Multipart.HeaderAt(part, index, name, value)` | All headers in order |

In `multipart/form-data` every part must have a `form-data` disposition with a name, or `Next`
fails. In other types a missing or malformed disposition only shows in `Disposition`.

`IsFile` is `TRUE` as soon as Content-Disposition or Content-Type says attachment or looks like a file name, and that includes a broken
header, such as `attachment; filename=my file.exe`: other programs may show a name there. A disposition of an unknown kind counts as
attachment too, as RFC 2183 asks. `FileName` gives only what is certain, so it can be `""` for a file. `Disposition` then says why.

`AsText` reads UTF-8, US-ASCII, ISO-8859-1 and windows-1252. As in browsers, ISO-8859-1 is read as windows-1252, which many senders mean.

A nested multipart is an ordinary part: open another reader on its content type and content. The library never recurses, so you
decide how deep to go. `Texts` returns `MIME.Done` when it has read everything. A text that has a name is left out here, since it counts
as a file:

```oberon
(* The plain texts of a mail, also from the mails inside it, down to ten levels. *)
PROCEDURE Texts(contentType: STRING; body: BYTES; depth: INTEGER; VAR all: STRING): INTEGER;
VAR r: Multipart.Reader; part: Multipart.Part; media: MIME.Media; text: STRING; status: INTEGER;
BEGIN
  IF depth = 10 THEN status := MIME.TooLarge ELSE status := Multipart.Open(r, contentType, body) END;
  IF status = MIME.Ok THEN status := Multipart.Next(r, part) END;
  WHILE status = MIME.Ok DO
    IF Multipart.ContentType(part, media) # MIME.Ok THEN              (* unreadable: leave the part out *)
    ELSIF MIME.Is(media, "multipart/*") THEN status := Texts(MIME.FormatType(media), part.content, depth + 1, all)
    ELSIF MIME.Is(media, "text/plain") & ~Multipart.IsFile(part) THEN
      IF Multipart.AsText(part, text) = MIME.Ok THEN all := all + text END
    END;
    IF (status = MIME.Ok) OR (status = MIME.Done) THEN status := Multipart.Next(r, part) END
  END
RETURN status
END Texts;
```

### File names are not paths

`FileName` returns what the sender wrote. It can be `../../etc/passwd`, a device name or empty.
**Never open, create or delete a file with it.** `MIME.SafeFileName(filename, safe)` takes the
part after the last `/` or `\` and returns `MIME.Ok`, or refuses with `MIME.Unsafe`. It refuses
an empty name, a leading dot, hyphen or `~`, a leading or trailing blank of any kind, a trailing dot, control and invisible
characters, `" * : < > ? |`, names Windows reserves such as `NUL.txt`, and more than 255 bytes.
A safe name can still match a file you already have, so choose the folder yourself and do not
overwrite.

## Write a body

| Call | Result |
|---|---|
| `Multipart.StartForm(w)` | Begin `multipart/form-data` |
| `Multipart.AddField(w, name, value)` | Add a text field to a form |
| `Multipart.AddFile(w, name, filename, contentType, data)` | Add a file to a form |
| `Multipart.Start(w, "multipart/mixed")` | Begin any other multipart type |
| `Multipart.AddText(w, value)` | Add UTF-8 text as quoted-printable. LF and CR LF both become the CR LF of mail, and a lone CR is `Syntax` |
| `Multipart.AddAttachment(w, filename, contentType, data)` | Add a file as Base64 |
| `Multipart.Add(w, part)` | Add a part you built or read |
| `Multipart.Finish(w, contentType, body)` | The Content-Type to send, and the body |

Build a part by setting `part.content` and calling `Multipart.SetHeader(part, name, value)`.
`Multipart.Encode(part, "base64")` encodes the content and sets the header. An empty
`contentType` means `application/octet-stream`. A failed `Add` changes nothing.

What the writer accepts, a reader with the default limits can read: more parts or longer headers than those give `MIME.TooLarge`.
Data that must arrive byte for byte goes into `AddAttachment` or `AddFile`, not into `AddText`.

`Finish` derives a boundary and proves that it occurs in no part. It uses no random source, so
the same parts always give the same body. The number of passes over the content is at most 17
whatever the content is. To choose the boundary yourself, put it in the type:
`Start(w, "multipart/mixed; boundary=abc")`. `Finish` returns `MIME.Collision` if a part contains it.

Names, values and types that contain CR, LF, NUL or any other control character of Unicode except a tab, U+2028 and U+2029 included, are
refused with `MIME.Syntax`, so no argument can start a header of its own. Browsers instead
replace CR, LF and quotes in names by `%0D`, `%0A` and `%22`. This library neither does that nor
undoes it. The header lines of a part are not folded.

## Text in mail headers

A header of a mail holds ASCII only, so other text is sent as encoded words: `=?utf-8?Q?caf=C3=A9?=`. `IMPORT H := MIME.Header;`

| Call | Result |
|---|---|
| `H.Decode(value)` | The text that a reader should see. A word that is broken or in another character set stays as it is |
| `H.Unfold(lines)` | A header of several lines as one. Do it before `Decode` |
| `H.Line(name, text, line)` | The whole header for a subject or other text, encoded where needed, in lines of at most 76 characters |
| `H.Fold(name, value, line)` | The whole header for a value that programs read, such as addresses, broken at its blanks |
| `H.Phrase(name)` | A person's name as it stands before an address: plain, in quotes or encoded |

```oberon
status := H.Line("Subject", "Grüße von der See", line);
status := H.Fold("To", H.Phrase("Lee, Ann") + " <ann@example.org>", line);
```

`Line` and `Fold` refuse control characters with `MIME.Syntax`, so no text can start a header of its own. In what `Decode` returns,
each control character except a tab is U+FFFD, because a stranger can encode a line end too. Take a list of addresses apart before
you decode the names in it: a decoded name can hold a comma or a `<`.

## What strangers send

A mail or an upload can be made to do harm. What the library does about it, and what is left to you:

- **Size.** The body is in memory before `Multipart` sees it, so limit what you receive. `Limit` bounds the parts and their headers.
- **Nesting.** The library opens one level at a time, on your call. A mail can be nested thousands of levels deep, and each level is
  a copy of the rest. Stop at a depth of your own, such as 10.
- **Headers.** A part has at most 128 headers in 16 KiB. More is `TooLarge`, before anything is stored.
- **Two readings.** A second Content-Type or a boundary given twice: what two programs could read in two ways is refused, not
  guessed.
- **Broken encodings.** Bad Base64, quoted-printable or text is a status with its place, and never half a result.
- **Names.** Never use a file name as a path, see above. Marks that turn the direction of writing stay in decoded text, and
  `SafeFileName` refuses them. Some mail programs send a file name as encoded words, so give a name from a mail to `H.Decode` first.

The time grows with the size of the body, whatever it holds. This was measured with bodies made of near delimiters, thousands of
parts, headers full of escapes, and headers of encoded words, whole and broken.

## Media types and dispositions

```oberon
status := MIME.ParseType("Text/Html; Charset=\"utf-8\"", media, at);
IF MIME.Is(media, "text/html") & MIME.Parameter(media, "charset", value) THEN ... END
```

| Call | Result |
|---|---|
| `MIME.ParseType(text, media, at)` | A status. `at` is the character that went wrong, or -1 |
| `MIME.Is(media, name)` | Compare without case or parameters. `"text/*"` matches any text type |
| `MIME.TypeName(media)` | `"text/html"` |
| `MIME.Parameter(media, name, value)` | `FALSE` when absent |
| `MIME.ParameterCount(media)`, `MIME.ParameterAt(media, index, name, value)` | All, in order |
| `MIME.ExtendedParameter(media, name, value)` | A value sent as `name*=` or `name*0=` (RFC 2231) |
| `MIME.SetParameter(media, name, value)` | Add or replace |
| `MIME.FormatType(media)` | The text, quoted where needed |
| `MIME.ParseDisposition(text, d, at)`, `MIME.FormatDisposition(d, text)` | `kind`, `name`, `filename`, `isFile` |

Names are case-insensitive and come back in lower case. Values keep every character. Quoted
values, backslash escapes, nested comments, blanks between tokens and stray semicolons are
accepted. A name that occurs twice is refused with `MIME.Duplicate`.

A disposition's file name may use the RFC 2231 forms, in the same character sets as `AsText`. In `form-data` they
are refused, as RFC 7578 forbids them. `FormatDisposition` writes a name outside ASCII as raw
UTF-8 in `form-data` and as `filename*=UTF-8''...` elsewhere.

## Transfer encodings

`MIME.Decode(encoding, data, result, at)` undoes `base64` and `quoted-printable`. `7bit`, `8bit`,
`binary` and `""` return the data unchanged. `MIME.Encode(encoding, data, result)` applies the
first two, in lines of at most 76 characters. Nothing is decoded unless you ask.

## Stream without a heap

`MIME.Stream` and `MIME.Transfer` allocate nothing and build with `--heap none`. Import statuses
from `MIME.Status` there, because `MIME` itself uses strings. This is the same parser that
`Multipart` runs on.

```oberon
status := Stream.Open(r, "AaB03x"::bytes);
REPEAT
  event := Stream.Next(r, src, input, dst, count);
  IF event = S.NeedInput THEN
    (* refill src, set input to the new bytes, or call Stream.Finish(r) at the end *)
  ELSIF event = S.Part THEN status := Stream.Header(r, "content-type"::bytes, value, used)
  ELSIF event = S.Data THEN (* use dst[0 .. count - 1] *)
  ELSIF event = S.PartEnd THEN (* the part is complete *)
  END
UNTIL (event = S.Done) OR (event >= S.FirstFailure)
```

`input` is a `Bytes.Range` in `src`. `Next` shrinks it as it uses bytes. Any window sizes work,
down to one byte each. `Finish` may be called as soon as the last bytes are in `src`.
`OpenPrefix(r, boundary, used)` takes a boundary from a larger array. `Header` and
`CopyHeaders` work from `Part` until the call after `PartEnd`. `Offset` and `ErrorAt` count from
the start of the body. A `Reader` takes about 17 KB.

With a heap, `Multipart.OpenStream(r, contentType)` finds the boundary, and after a `Part` event
`Multipart.StreamPart(r, part)` gives a part with its headers and no content.

`MIME.Transfer` has the same loop: `OpenDecoder(c, Transfer.Base64)` or `OpenEncoder`, then
`Next` and `Finish`.

## Limits

Set limits with `Multipart.Limit(reader, limits)` or `Stream.Limit`, after opening and before the
first `Next`. Start from `Defaults(limits)`. Exceeding one gives `MIME.TooLarge`.

| Limit | Default | Counts |
|---|---|---|
| `parts` | 1000 | Parts in one body |
| `headerBytes` | 16384, also the largest allowed | One part's headers, line ends and blank line included |
| `totalBytes` | 1 GiB | Everything consumed, preamble and delimiters included |

Fixed limits: a part has at most 128 headers, a boundary has 1 to 70 characters, a delimiter line has at most 256 trailing blanks, a
media type or disposition 65536 characters and 64 parameters, and a run of blanks in
quoted-printable 1000 bytes.

## Statuses

`MIME.Describe(status)` says it in words, in lower case. `MIME.Failed(status)` is true for the failures.

| Status | Meaning |
|---|---|
| `Ok`, `Done` | Success; nothing more to read |
| `NeedInput`, `Part`, `Data`, `PartEnd` | Stream events |
| `InvalidRange`, `InvalidState`, `NoSpace` | A bad range or limit; a call that does not fit here; an array too small |
| `Syntax`, `Duplicate`, `Missing`, `Truncated` | Malformed; repeated; absent; ended too early |
| `Unsupported`, `TooLarge` | Unknown encoding or character set; over a limit |
| `NotMultipart`, `BadBoundary`, `Collision` | Wrong type; boundary missing or illegal; boundary found in a part |
| `Unsafe` | A file name to refuse |

Except for stream progress, `at` and `count`, a failed call leaves its results unchanged.
`Multipart.ErrorAt` reports a fault in what a header means, such as a form part without a name, at
the start of that part's headers.

## What it accepts and refuses

- Lines end in CRLF. A lone CR or LF is content in a part and an error in a header. Convert a
  message saved with LF line ends first.
- A delimiter is a whole line. `--AaB03xX` is content when the boundary is `AaB03x`.
- A body must have its closing delimiter. Without it the last part is not returned.
- A form may have no parts, as browsers send it, although RFC 2046 asks for at least one.
- A second Content-Type, Content-Disposition or Content-Transfer-Encoding in a part is refused.
- A boundary with `=`, `/`, `:` or `?` should stand in quotes. Without them, as in `boundary=----=_Part_1`, it is read all the same, up to
  the next blank or semicolon. It is never written so.
- `AsText` reads US-ASCII and undeclared text as UTF-8, which includes it.
- `Multipart` needs headers in UTF-8. `Stream` passes other bytes through.
- Base64 skips blanks and line ends. Other characters outside the alphabet are errors.
- Quoted-printable drops blanks at a line end, accepts lower-case digits, LF line ends and a `=` as the last character, and
  refuses broken escapes and raw bytes outside printable ASCII.

Other readers are often more lenient: they accept any line end, malformed headers and a missing closing
delimiter, keep trailing blanks in quoted-printable, and pass broken escapes through.

Not supported: other character sets, uuencode, and message headers outside a multipart: `MIME.Header` unfolds and
decodes one, but splitting a message into its headers and body is up to you.

## Running the tests

```sh
git clone https://github.com/frogfishio/oberon-mime.git
cd oberon-mime
gritpack sync
oberon run --member tests
oberon run --member tests/core
oberon run --member tests/header
oberon run --member tests/write
oberon run --member tests/oracle
oberon run --member examples
```

Exit status 0 means that every test passed. A failure names the line that failed.

`tests/readback` uses sources of `tests/generator`. Copy them there first:

```sh
for f in Chars Model Twister; do cp tests/generator/src/$f.ob tests/readback/src/; done
oberon run --member tests/readback
```

## How it was checked

Checked on macOS arm64 and Linux x86-64 with Oberon 1.2.0, in debug and optimized builds. The core also ran heap-free.

- RFC examples: RFC 2045, 2046, 2047, 2183, 2231, 4648 and 6266.
- Streams cut at every byte, with output windows of 1, 3 and 600 bytes.
- 1080 seeded cases under `tests/oracle`, written by `tests/generator`, a program that shares nothing with the
  library. Of these, 500 are random runs of delimiter fragments, which a second model of RFC 2046 decides.
- 600 random bodies written by the library, forms and mixed, read back by that model and by separate decoders for
  parameters, base64 and quoted-printable (`tests/readback`).
- 2000 random texts written as mail headers in short lines and read back, and hostile encoded words (`tests/header`).
- Fifteen kinds of hostile input, each at one eighth of its length and at 1,000,000 characters: the time must not grow with the square
  of the length (`tests/src/Growth.ob`).
