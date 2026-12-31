## [Unreleased]

## [0.2.0] - Unreleased

- **Breaking:** HTTPS connections verify the server's certificate and host name, and raise `SSLError` when either is wrong. Until now any certificate was accepted.
- **Breaking:** `read_timeout` limits the time for receiving the whole response. Until now it was only checked between reads, so a silent server blocked `Connection#send` forever.
- **Breaking:** the host name is looked up by `Connection#send`, which raises `DNSFailure` for an unknown one. Until now `Connection.new` looked it up and raised `ArgumentError`.
- **Breaking:** line breaks in a header, and spaces or control characters in a target, raise `ArgumentError`. They made it possible to add headers to a request.
- **Breaking:** Soren no longer defines `blank?` on `Object`, `NilClass` and `String`.
- Fixed: a refused connection raises `ConnectionRefused` and a connection that breaks while sending raises `ConnectionError`. Both could end in `WriteTimeout`, after keeping the CPU busy for the whole `write_timeout`.
- Fixed: a response that ends too early raises `ReadError`. A chunked body that was cut off used to be returned as if it were complete.
- Fixed: a body without a declared length is read until the server closes the connection, also without a `Connection: close` header.
- Fixed: a response with an invalid `Content-Length` or chunk size raises `ParseError`.
- Fixed: closing an HTTPS connection closes its TCP socket too, instead of leaving it open until garbage collection.
- Fixed: the `Host` header includes a port that is not the default one.
- Fixed: `post`, `put` and `patch` requests without a body send `Content-Length: 0`, which some servers insist on.
- Fixed: IPv6 addresses work, and host names may contain underscores.
- Fixed: `require 'soren'` works without `resolv` being loaded first.
- Fixed: `WebMock.disable!` also applies to Soren, and `soren/webmock` can be loaded after `webmock/minitest` or `webmock/rspec`.

## [0.1.5] - 2026-04-20

- Add WebMock support

## [0.1.4] - 2026-04-20

- Final cleanup before (most likely) never touching this gem again :P

## [0.1.3] - 2026-04-18

### Fixed

- Status line reason phrase is now optional per RFC 7230 §3.1.2 — responses without a reason phrase (e.g. `HTTP/1.1 200\r\n`) no longer raise `ParseError`
- 1xx informational responses (e.g. `100 Continue`) are now skipped transparently; the parser reads through them and returns the final response
- `no_body?` now correctly returns `true` for all 1xx status codes, not just 204 and 304

## [0.1.2] - 2026-04-17

- `Content-Length` header is now automatically set on requests with a body
- Header keys and values are now validated to be Strings

## [0.1.1] - 2026-04-17

- `Soren::Request` is now auto-required by `require 'soren'`

## [0.1.0] - 2026-02-26

- Initial release
