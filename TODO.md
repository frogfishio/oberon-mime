# MIME · what remains

- [ ] Check on Windows.
- [ ] Let oberon-smtp write its headers with `MIME.Header`.
- [ ] Consider more character sets if a real program meets them.

For 1.1:

- [ ] Whoever raises the limits of the reader cannot write such a large body again, since the writer keeps to the defaults. Consider limits
  for the writer too.
- [ ] `inline (; filename=evil.exe)`, a name inside a comment, gives `FALSE` for `IsFile`. That is right by the standard. Look at it again if
  a real program shows such a name.
