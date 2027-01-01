# MIME · media types and bounded multipart parsing

Phase 7 · @oberon/mime has no source. Use stdlib Bytes and IO.Buffered for incremental input. Keep HTTP and SMTP outside this package. Content-transfer codecs, filename handling and disk storage are separate layers. Add @oberon/encoding only after recording that dependency if shared transfer codecs are selected.

## Proposed client

```oberon
IMPORT M := MIME, Bytes;
VAR mp: M.Multipart; src, out: ARRAY 512 OF BYTE;
    emitted: Bytes.Range; used, consumed, rc: INTEGER;
BEGIN
  ASSERT(M.Open(mp, "AaB03x", 16, 8192, 1048576) = M.Ok);
  rc := M.Feed(mp, src, 0, used, out, consumed, emitted)
```

```oberon
PROCEDURE ParseType*(src: ARRAY OF BYTE; part: Bytes.Range;
                     VAR media: MediaType; VAR errorAt: INTEGER): INTEGER;
PROCEDURE Open*(VAR m: Multipart; boundary: STRING;
                maxParts, maxHeaders, maxBytes: INTEGER): INTEGER;
PROCEDURE Feed*(VAR m: Multipart; src: ARRAY OF BYTE; start, count: INTEGER;
                VAR dst: ARRAY OF BYTE; VAR consumed: INTEGER; VAR emitted: Bytes.Range): INTEGER;
PROCEDURE Finish*(VAR m: Multipart): INTEGER;
```

MediaType retains raw byte offsets, valid while the input is unchanged. Compare parameter names case-insensitively and preserve value bytes. Multipart owns a boundary copy, partial match, bounded part headers and counters. maxHeaders is bytes per part. maxBytes counts total accepted wire bytes including delimiters, preamble and headers. Refuse runtime limits above declared record capacities.

## Delivery and checks

- [ ] Parse type/subtype, quoted strings, escapes and semicolon parameters. Accept `Text/Plain; charset="utf-8"` and keep a quoted semicolon inside a value. Reject duplicate boundary parameters, dangling escapes, NUL, CR or LF. Malformed reports an absolute byte index and preserves previous metadata.
- [ ] Implement [multipart delimiter handling](https://www.rfc-editor.org/rfc/rfc2046#section-5.1.1). Accept boundaries of 1 through 70 permitted characters, excluding trailing space. Keep just enough lookahead to disambiguate a delimiter line. Bound transport padding. On a failed partial match, emit the pending payload exactly once.
- [ ] Deliver PartHeaders, Data, PartEnd and Done. Output spans refer to dst until reuse. NeedInput and NeedOutput report progress separately. Keep unconsumed input across retries. Reject TooLarge and Truncated without publishing a final part. Start with a single nesting level and explicit Unsupported for recursive parsing.
- [ ] For boundary AaB03x split every delimiter before and after each byte, including both closing hyphens. Preserve a binary payload containing NUL and a false boundary ending in X. Test an empty part, two adjacent parts, an absent closing delimiter and a one-byte destination. Never use Content-Disposition filenames as filesystem paths.

## 066 · multipart · optional extension

Keep the base package usable without this feature. Write multipart bodies without buffering whole files.

For HTTP client, start with a client that calls `MIME.Writer.Step(part, source, dst, used)` before settling on the signature. Build on the media type and boundary rules above. The caller supplies the boundary and owns the file stream. Exclude transport and automatic whole-file scanning.

The caller owns any session and its bounded buffers. Retain only explicit progress between calls. Report committed bytes and the primary failure separately. Do not replay a committed prefix.

**Acceptance.** Write a binary part with NUL and an empty part. Drain one byte at a time and compare with a complete wire fixture including the closing delimiter. Reject CR or LF in a header value before emission. Catch repeating the closing delimiter after retry.

**Oberon Patterns.** Assess reverse communication with the first client. Test portable behavior independently of Host access. Vary caller budgets, measure storage as input grows and verify the indicated failure with a planted fault.
