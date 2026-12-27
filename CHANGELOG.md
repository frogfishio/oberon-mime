# Changelog

## 1.0.0

- The first version.
- Read and write multipart bodies as values, with helpers for fields, files, text and attachments.
- Read text in UTF-8, US-ASCII, ISO-8859-1 and windows-1252.
- Read encoded words in mail headers, write them, and fold long headers.
- Stream multipart bodies and transfer encodings through your own windows without a heap.
- Parse and write media types and Content-Disposition, with the long and non-ASCII values of RFC 2231.
- Reduce a sender's file name to one safe path component, or refuse it.
- Limit the parts, the headers and the size of a body.
