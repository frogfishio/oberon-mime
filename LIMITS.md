# Limits

What a user can set, and what it is for, is in the README under "Limits". This page gives the reason for each number that stands in
the code.

## defaults
- Value: 1000, 1073741824
- Why: chosen, not measured. A mail or a form has a few dozen parts, so 1,000 stop only what is made to keep a program busy. 1 GiB is
  more than one should hold in memory: a program that takes data from strangers sets its own, smaller limit.
- At the limit: `Next` gives `TooLarge`. `Limit` raises or lowers both. The writer refuses what is over the defaults.

## header-bytes
- Value: 16384, 20480
- Why: a reader has this room built in, so that it needs no heap. Web servers commonly take 8 or 16 KiB of headers, and the headers of
  a part are far shorter than those of a request. A copy of them adds a blank behind the colon of each header, which is at least four
  bytes long, so it needs a quarter more at most.
- At the limit: `Next` gives `TooLarge` before it stores the byte that is too many. `SetHeader` and `Add` refuse to make more.

## headers-in-a-part
- Value: 128
- Why: chosen, not measured. A part has three or four headers, and a mail that is attached whole brings its own as content. Without a limit
  a sender could put 4,000 headers into 16 KiB and make every search among them slow.
- At the limit: `Next` gives `TooLarge`, and `SetHeader` too.

## boundary
- Value: 70
- Why: RFC 2046, section 5.1.1, allows 1 to 70 characters.
- At the limit: `Open` and `Start` give `BadBoundary` for a longer one.

## padding
- Value: 256
- Why: RFC 2046 lets blanks follow a boundary, without a number. They must be held back until the line proves to be a delimiter. Mail
  programs add none or a few, and 256 is more than three full lines.
- At the limit: `Next` gives `TooLarge`.

## longest-text
- Value: 65536
- Why: chosen, not measured. It is four times what a part can have in all its headers, so it never stops a value that was read here, and
  it keeps the work for a text from elsewhere small.
- At the limit: `ParseType`, `Line` and the others give `TooLarge`.

## parameters
- Value: 64
- Why: chosen, not measured. A media type has one or two. RFC 2231 cuts a long file name into numbered pieces, and 64 pieces of a full
  line each hold more than 4,000 characters.
- At the limit: `ParseType`, `ParseDisposition` and `SetParameter` give `TooLarge`.

## file-name
- Value: 255
- Why: the file systems in common use on Linux, macOS and Windows take at most 255 bytes or characters for a name.
- At the limit: `SafeFileName` gives `Unsafe`.

## encoded-lines
- Value: 76
- Why: RFC 2045, sections 6.7 and 6.8, allows at most 76 characters in an encoded line.
- At the limit: an encoder begins a new line.

## held-blanks
- Value: 1000
- Why: blanks at the end of a line do not count in quoted-printable, so a decoder must hold them back until it sees what follows. An
  encoded line has at most 76 characters, and a line of mail at most 998. No correct sender comes near.
- At the limit: `Next` and `Decode` give `TooLarge`.

## header-lines
- Value: 76, 998
- Why: RFC 2047 allows 76 characters in a line with an encoded word, and RFC 5322 asks for 78 in others. One number serves for both. No
  line of a mail may have more than 998 characters, RFC 5322, section 2.1.1.
- At the limit: a line is broken at a blank. `Fold` gives `TooLarge` if there is none before 998 bytes, and `Line` writes encoded words.

## encoded-words
- Value: 60, 45, 12
- Why: RFC 2047 allows 75 characters for an encoded word. Twelve are its frame, and Base64 makes 60 characters from 45 bytes, so the
  word has 72. A word without a blank of more than 60 characters might not fit into a line with the name of the header, so it is
  encoded too. Less than 12 bytes are not worth a word behind the name: then the first word gets a line of its own.
- At the limit: longer text takes more words.

## boundary-digits
- Value: 16, 15
- Why: a derived boundary grows by one hexadecimal digit at a time, and there are 16. The digit that follows least often in the content
  leaves at most a sixteenth of the places where the boundary still occurs, so 16 rounds are enough for 2^64 of them.
- At the limit: nothing happens. No content is that long.

## length-of-a-part
- Value: 8, 7
- Why: a writer keeps the length of each part in 8 bytes, as long as an INTEGER.
- At the limit: nothing happens. No value is longer.

## windows
- Value: 4096
- Why: bytes are read and joined in blocks, because joining a few at a time would copy the whole each time. 4,096 bytes are quick to
  prepare for a short text and long enough for a big one.
- At the limit: nothing happens. Longer data takes more blocks.

## fixed-by-the-format
- Value: 2, 3, 4, 10, 32, 126
- Why: these are no limits but parts of what is read and written: the two hyphens of the last delimiter, the two bytes of a line end,
  a name and a value for each parameter, three bytes in four digits of Base64, the first and last printable character of ASCII, and
  the first status that is a failure.
- At the limit: nothing happens.
