# Soren

Soren is a simple HTTP client library. At the current moment the library provides the following functionality:

- HTTP and HTTPS support,
- configurable read/connect/write timeouts,
- response parsing with header/body decoding (including chunked, gzip, and deflate),
- WebMock support,
- explicit domain errors under `Soren::Error::*`.

`Soren` is currently supported by my own HTTP client abstraction layer [Sofia](https://github.com/KubaJadrzak/sofia), and everything seems to be working pretty good :P

## Quick Start

```ruby
require 'soren'

connection = Soren::Connection.new(
	host:   'httpbin.org',
	port:   443,
	scheme: 'https'
)

request = Soren::Request.new(
	method:  'get',
	target:  '/anything/hello',
	headers: { 'Accept' => 'application/json' }
)

response = connection.send(request)

puts response.code       # Integer (e.g. 200)
puts response.message    # String  (e.g. "OK")
puts response.version    # String  (e.g. "HTTP/1.1")
puts response.headers    # Hash[String, Array[String]]
puts response.body       # String with binary encoding
```

## Creating Connections

You can initialize a connection in two ways.

### 1. Explicit host/port/scheme

```ruby
connection = Soren::Connection.new(
	host:   'example.com',
	port:   443,
	scheme: 'https'
)
```

### 2. URI object

```ruby
require 'uri'

connection = Soren::Connection.new(uri: URI('https://example.com'))
```

Do not use both at the same time!!!

### HTTPS

With `https`, Soren verifies that the server's certificate comes from a trusted authority and belongs to the host you connect to. If not, `send` raises `Soren::Error::SSLError`.

Soren trusts the same authorities as OpenSSL. If your server uses a private one, set the `SSL_CERT_FILE` environment variable to a file with its certificate. That file replaces the default one, so add the public authorities to it if you need them too.

## Options

Soren currently supports timeouts as configuration options, with the following three available:

| Option | Default (seconds) | Limits the time for |
|---|---|---|
| `connect_timeout` | `5.0` | opening the connection, including the TLS handshake. From Ruby 3.4 on, it also limits the DNS lookup. |
| `write_timeout` | `10.0` | sending the whole request |
| `read_timeout` | `30.0` | receiving the whole response, so raise it for large downloads |

Example:

```ruby
connection = Soren::Connection.new(
	host:    'httpbin.org',
	port:    443,
	scheme:  'https',
	options: {
		connect_timeout: 5.0,
		write_timeout: 10.0,
		read_timeout:  20.0,
	}
)
```

## Building Requests

```ruby
request = Soren::Request.new(
	method:  'post',
	target:  '/anything',
	headers: {
		'Accept' => 'application/json',
		'Content-Type' => 'application/json',
	},
	body: '{"hello":"world"}'
)
```

Supported methods include `get`, `post`, `put`, `patch`, `delete`.

Soren adds the `Host`, `Content-Length`, `User-Agent` and `Connection: close` headers. Pass your own value for any of them to replace it.

## Error Handling

```ruby
begin
	response = connection.send(request)
	puts "#{response.code} #{response.message}"
rescue Soren::Error::TimeoutError => e
	warn "Timeout: #{e.message}"
rescue Soren::Error::DNSFailure => e
	warn "DNS failure: #{e.message}"
rescue Soren::Error::ConnectionRefused => e
	warn "Connection refused: #{e.message}"
rescue Soren::Error::SSLError => e
	warn "TLS/SSL error: #{e.message}"
rescue Soren::Error::ParseError, Soren::Error::ProtocolError => e
	warn "Invalid/unsupported HTTP response: #{e.message}"
rescue Soren::Error::Base => e
	warn "Soren error: #{e.class} - #{e.message}"
end
```

### Error Classes

| Class | Parent | Raised when |
|---|---|---|
| `Soren::Error::ArgumentError` | `Base` | a connection or request is created with invalid values |
| `Soren::Error::ConnectionError` | `Base` | the connection cannot be opened or breaks |
| `Soren::Error::DNSFailure` | `ConnectionError` | the host name cannot be found |
| `Soren::Error::ConnectionRefused` | `ConnectionError` | nothing listens on the port |
| `Soren::Error::TimeoutError` | `ConnectionError` | `connect_timeout` runs out |
| `Soren::Error::WriteTimeout` | `TimeoutError` | `write_timeout` runs out |
| `Soren::Error::ReadTimeout` | `TimeoutError` | `read_timeout` runs out |
| `Soren::Error::ReadError` | `ConnectionError` | the connection breaks or closes before the whole response arrives |
| `Soren::Error::SSLError` | `Base` | the TLS handshake fails, or one side rejects the certificate of the other |
| `Soren::Error::ParseError` | `Base` | the response is not valid HTTP, or its body cannot be decoded |
| `Soren::Error::ProtocolError` | `Base` | the response uses a content encoding other than gzip and deflate |

### Webmock

`Soren` supports Webmock. In order to allow Webmock to work with `Soren` you need to `require 'soren/webmock'`, before or after Webmock itself. Your stubs then apply to `Soren` whenever Webmock is enabled. Webmock has to be version 3.37 or newer.

## Development

Setup:

```bash
bin/setup
```

Run checks:

```bash
bundle exec rake test
bundle exec srb tc
bundle exec rubocop
```

Open interactive console:

```bash
bin/console
```

## License

Soren is available under the [MIT License](LICENSE.txt).
