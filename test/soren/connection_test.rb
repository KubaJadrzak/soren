# typed: strict
# frozen_string_literal: true

require_relative '../test_helper'
require 'json'
require 'openssl'
require 'socket'
require 'timeout'
require 'uri'

module Soren
  class ConnectionTest < Minitest::Test
    #: -> void
    def test_new_uses_default_timeouts
      connection = Soren::Connection.new(host: 'example.com', port: 443, scheme: 'https')

      assert_equal Soren::Defaults::Options::READ_TIMEOUT, connection.options.read_timeout
      assert_equal Soren::Defaults::Options::CONNECT_TIMEOUT, connection.options.connect_timeout
      assert_equal Soren::Defaults::Options::WRITE_TIMEOUT, connection.options.write_timeout
    end

    #: -> void
    def test_new_accepts_options_hash
      connection = Soren::Connection.new(
        host:    'example.com',
        port:    443,
        scheme:  'https',
        options: { read_timeout: '1.25', 'connect_timeout' => 2, write_timeout: 3.5 },
      )

      assert_equal 1.25, connection.options.read_timeout
      assert_equal 2.0, connection.options.connect_timeout
      assert_equal 3.5, connection.options.write_timeout
    end

    #: -> void
    def test_new_rejects_unsupported_options
      error = assert_raises(Soren::Error::ArgumentError) do
        Soren::Connection.new(
          host:    'example.com',
          port:    443,
          scheme:  'https',
          options: { unknown_timeout: 1.0 },
        )
      end

      assert_equal 'unsupported option: unknown_timeout', error.message
    end

    #: -> void
    def test_new_accepts_host_that_cannot_be_resolved
      connection = Soren::Connection.new(host: 'no-such-host-1234.invalid', port: 80, scheme: 'http')

      assert_instance_of Soren::Connection, connection
    end

    #: -> void
    def test_new_rejects_uri_with_explicit_parts
      error = assert_raises(Soren::Error::ArgumentError) do
        Soren::Connection.new(uri: URI('https://example.com'), host: 'example.com', port: 443, scheme: 'https')
      end

      assert_equal 'pass either uri: or host:, port:, and scheme:, not both', error.message
    end

    #: -> void
    def test_new_rejects_uri_with_only_a_port
      error = assert_raises(Soren::Error::ArgumentError) do
        Soren::Connection.new(uri: URI('https://example.com'), port: 8443)
      end

      assert_equal 'pass either uri: or host:, port:, and scheme:, not both', error.message
    end

    #: -> void
    def test_new_requires_complete_explicit_parts_without_uri
      error = assert_raises(Soren::Error::ArgumentError) do
        Soren::Connection.new(host: 'example.com', port: 443)
      end

      assert_equal 'scheme must be a non-empty String', error.message
    end

    #: -> void
    def test_open_socket_connects_to_host_and_port
      server = TCPServer.new('127.0.0.1', 0)
      port = server.local_address.ip_port
      connection = Soren::Connection.new(host: '127.0.0.1', port: port, scheme: 'http')

      socket = connection.open_socket

      assert_equal port, socket.to_io.remote_address.ip_port
    ensure
      socket&.close
      server&.close
    end

    #: -> void
    def test_open_socket_connects_to_uri
      server = TCPServer.new('127.0.0.1', 0)
      port = server.local_address.ip_port
      connection = Soren::Connection.new(uri: URI("http://127.0.0.1:#{port}/ignored"))

      socket = connection.open_socket

      assert_equal port, socket.to_io.remote_address.ip_port
    ensure
      socket&.close
      server&.close
    end

    #: -> void
    def test_open_socket_uses_tls_for_https_uri
      server = TCPServer.new('127.0.0.1', 0)
      connection = Soren::Connection.new(
        uri:     URI("https://127.0.0.1:#{server.local_address.ip_port}"),
        options: { connect_timeout: 0.1 },
      )

      error = assert_raises(Soren::Error::TimeoutError) { connection.open_socket }

      assert_equal 'SSL connect timeout', error.message
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_raises_dns_failure_when_host_is_unknown
      connection = Soren::Connection.new(host: 'no-such-host-1234.invalid', port: 80, scheme: 'http')

      error = assert_raises(Soren::Error::DNSFailure) { connection.open_socket }

      assert_match(/DNS lookup failed: /, error.message)
    end

    #: -> void
    def test_open_socket_raises_connection_refused_when_nothing_listens
      server = TCPServer.new('127.0.0.1', 0)
      port = server.local_address.ip_port
      server.close
      connection = Soren::Connection.new(host: '127.0.0.1', port: port, scheme: 'http')

      error = assert_raises(Soren::Error::ConnectionRefused) { connection.open_socket }

      assert_match(/connection refused: /, error.message)
    end

    #: -> void
    def test_open_socket_raises_timeout_when_connecting_takes_too_long
      connection = Soren::Connection.new(host: 'example.com', port: 443, scheme: 'http')

      error = TCPSocket.stub(:new, ->(*_args, **_options) { raise IO::TimeoutError, 'Connect timed out!' }) do
        assert_raises(Soren::Error::TimeoutError) { connection.open_socket }
      end

      assert_equal 'connection timeout: Connect timed out!', error.message
    end

    #: -> void
    def test_open_socket_limits_time_for_dns_lookup_and_connecting
      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http', options: { connect_timeout: 2 })
      timeouts = {}

      TCPSocket.stub(:new, ->(*_args, **options) { timeouts.replace(options) && raise(Errno::ETIMEDOUT) }) do
        assert_raises(Soren::Error::TimeoutError) { connection.open_socket }
      end

      assert_in_delta 2.0, timeouts[:resolv_timeout], 0.1
      assert_in_delta 2.0, timeouts[:connect_timeout], 0.1
    end

    #: -> void
    def test_open_socket_raises_timeout_when_operating_system_gives_up
      connection = Soren::Connection.new(host: 'example.com', port: 443, scheme: 'http')

      error = TCPSocket.stub(:new, ->(*_args, **_options) { raise Errno::ETIMEDOUT, 'connect(2)' }) do
        assert_raises(Soren::Error::TimeoutError) { connection.open_socket }
      end

      assert_match(/connection timeout: .*timed out/, error.message)
    end

    #: -> void
    def test_open_socket_raises_timeout_when_tls_handshake_is_not_answered
      server = TCPServer.new('127.0.0.1', 0)
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'https',
        options: { connect_timeout: 0.1 },
      )
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      error = assert_raises(Soren::Error::TimeoutError) { connection.open_socket }

      assert_equal 'SSL connect timeout', error.message
      assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at, :<, 3
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_closes_tcp_socket_when_tls_handshake_is_interrupted
      server = TCPServer.new('127.0.0.1', 0)
      received = Thread.new { server.accept.read }
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')

      assert_raises(Timeout::Error) do
        Timeout.timeout(0.1) { connection.open_socket }
      end

      assert_same received, received.join(5)
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_raises_connection_error_when_server_resets_tls_handshake
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.readpartial(1)
        socket.setsockopt(::Socket::SOL_SOCKET, ::Socket::SO_LINGER, [1, 0].pack('ii'))
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')

      error = assert_raises(Soren::Error::ConnectionError) { connection.open_socket }

      assert_match(/connection error: /, error.message)
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_raises_ssl_error_when_server_does_not_speak_tls
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.write("this is not TLS\n")
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')

      error = assert_raises(Soren::Error::SSLError) { connection.open_socket }

      assert_match(/SSL error: /, error.message)
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_rejects_untrusted_certificate
      key = OpenSSL::PKey::EC.generate('prime256v1')
      certificate = OpenSSL::X509::Certificate.new
      certificate.subject = OpenSSL::X509::Name.parse('/CN=127.0.0.1')
      certificate.issuer = certificate.subject
      certificate.public_key = key
      certificate.not_before = Time.now - 60
      certificate.not_after = Time.now + 60
      certificate.sign(key, 'SHA256')
      context = OpenSSL::SSL::SSLContext.new
      context.add_certificate(certificate, key)
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        OpenSSL::SSL::SSLSocket.new(server.accept, context).accept
      rescue OpenSSL::SSL::SSLError
        nil
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')

      error = assert_raises(Soren::Error::SSLError) { connection.open_socket }

      assert_match(/certificate verify failed/, error.message)
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_rejects_certificate_of_another_host
      key = OpenSSL::PKey::EC.generate('prime256v1')
      certificate = OpenSSL::X509::Certificate.new
      certificate.subject = OpenSSL::X509::Name.parse('/CN=example.com')
      certificate.issuer = certificate.subject
      certificate.public_key = key
      certificate.not_before = Time.now - 60
      certificate.not_after = Time.now + 60
      certificate.sign(key, 'SHA256')
      OpenSSL::SSL::SSLContext::DEFAULT_CERT_STORE.add_cert(certificate)
      context = OpenSSL::SSL::SSLContext.new
      context.add_certificate(certificate, key)
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new { OpenSSL::SSL::SSLSocket.new(server.accept, context).accept }
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')

      error = assert_raises(Soren::Error::SSLError) { connection.open_socket }

      assert_match(/does not match the server certificate/, error.message)
    ensure
      server&.close
    end

    #: -> void
    def test_open_socket_sends_server_name
      key = OpenSSL::PKey::EC.generate('prime256v1')
      certificate = OpenSSL::X509::Certificate.new
      certificate.subject = OpenSSL::X509::Name.parse('/CN=localhost')
      certificate.issuer = certificate.subject
      certificate.public_key = key
      certificate.not_before = Time.now - 60
      certificate.not_after = Time.now + 60
      certificate.sign(key, 'SHA256')
      OpenSSL::SSL::SSLContext::DEFAULT_CERT_STORE.add_cert(certificate)
      server_name = nil #: String?
      context = OpenSSL::SSL::SSLContext.new
      context.add_certificate(certificate, key)
      context.servername_cb = ->((_socket, name)) do
        server_name = name
        nil
      end
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new { OpenSSL::SSL::SSLSocket.new(server.accept, context).accept }
      connection = Soren::Connection.new(host: 'localhost', port: server.local_address.ip_port, scheme: 'https')

      socket = connection.open_socket

      assert_equal 'localhost', server_name
    ensure
      socket&.close
      server&.close
    end

    #: -> void
    def test_open_socket_closes_tcp_socket_together_with_ssl_socket
      key = OpenSSL::PKey::EC.generate('prime256v1')
      certificate = OpenSSL::X509::Certificate.new
      certificate.subject = OpenSSL::X509::Name.parse('/CN=127.0.0.1')
      certificate.issuer = certificate.subject
      certificate.public_key = key
      certificate.not_before = Time.now - 60
      certificate.not_after = Time.now + 60
      certificate.sign(key, 'SHA256')
      OpenSSL::SSL::SSLContext::DEFAULT_CERT_STORE.add_cert(certificate)
      context = OpenSSL::SSL::SSLContext.new
      context.add_certificate(certificate, key)
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new { OpenSSL::SSL::SSLSocket.new(server.accept, context).accept }
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'https')
      socket = connection.open_socket

      socket.close

      assert_equal true, socket.to_io.closed?
    ensure
      server&.close
    end

    #: -> void
    def test_send_returns_response
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 201 Created\r\nContent-Type: text/plain\r\nContent-Length: 5\r\n\r\nhello")
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      response = connection.send(Soren::Request.new(method: 'get', target: '/'))

      assert_equal 201, response.code
      assert_equal 'Created', response.message
      assert_equal({ 'content-type' => ['text/plain'], 'content-length' => ['5'] }, response.headers)
      assert_equal 'hello', response.body
    ensure
      server&.close
    end

    #: -> void
    def test_send_delivers_the_whole_body
      server = TCPServer.new('127.0.0.1', 0)
      received_body = Thread.new do
        socket = server.accept
        body = socket.read(socket.gets("\r\n\r\n").to_s[/Content-Length: (\d+)/, 1].to_i)
        socket.write("HTTP/1.1 204 No Content\r\n\r\n")
        socket.close
        body
      end
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'http',
        options: { read_timeout: 2.0 },
      )
      body = 'zażółć gęślą jaźń ' * 500_000

      connection.send(Soren::Request.new(method: 'post', target: '/', body: body))

      assert_equal true, received_body.value == body.b
    ensure
      server&.close
    end

    #: -> void
    def test_send_closes_socket_after_a_response
      server = TCPServer.new('127.0.0.1', 0)
      closed_by_client = Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 204 No Content\r\n\r\n")
        socket.read
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      connection.send(Soren::Request.new(method: 'get', target: '/'))

      assert_same closed_by_client, closed_by_client.join(5)
    ensure
      server&.close
    end

    #: -> void
    def test_send_adds_port_to_host_header_when_it_is_not_the_default_one
      server = TCPServer.new('127.0.0.1', 0)
      request_head = Thread.new do
        socket = server.accept
        head = socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 204 No Content\r\n\r\n")
        socket.close
        head
      end
      port = server.local_address.ip_port
      connection = Soren::Connection.new(host: '127.0.0.1', port: port, scheme: 'http')

      connection.send(Soren::Request.new(method: 'get', target: '/'))

      assert_includes request_head.value, "Host: 127.0.0.1:#{port}\r\n"
    ensure
      server&.close
    end

    #: -> void
    def test_send_wraps_ipv6_address_in_brackets_in_host_header
      skip 'IPv6 is not available' if ::Socket.ip_address_list.none?(&:ipv6_loopback?)

      server = TCPServer.new('::1', 0)
      request_head = Thread.new do
        socket = server.accept
        head = socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 204 No Content\r\n\r\n")
        socket.close
        head
      end
      port = server.local_address.ip_port
      connection = Soren::Connection.new(uri: URI("http://[::1]:#{port}"))

      connection.send(Soren::Request.new(method: 'get', target: '/'))

      assert_includes request_head.value, "Host: [::1]:#{port}\r\n"
    ensure
      server&.close
    end

    #: -> void
    def test_send_raises_read_timeout_when_server_does_not_answer
      server = TCPServer.new('127.0.0.1', 0)
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'http',
        options: { read_timeout: 0.1 },
      )
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      error = assert_raises(Soren::Error::ReadTimeout) do
        connection.send(Soren::Request.new(method: 'get', target: '/'))
      end

      assert_equal 'read timeout', error.message
      assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at, :<, 3
    ensure
      server&.close
    end

    #: -> void
    def test_send_raises_read_timeout_when_server_stops_inside_the_body
      server = TCPServer.new('127.0.0.1', 0)
      accepted = nil #: TCPSocket?
      Thread.new do
        accepted = server.accept
        accepted.write("HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nhalf")
      end
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'http',
        options: { read_timeout: 0.1 },
      )

      assert_raises(Soren::Error::ReadTimeout) do
        connection.send(Soren::Request.new(method: 'get', target: '/'))
      end
    ensure
      accepted&.close
      server&.close
    end

    #: -> void
    def test_send_raises_write_timeout_when_server_does_not_read
      server = TCPServer.new('127.0.0.1', 0)
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'http',
        options: { write_timeout: 0.1 },
      )
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      error = assert_raises(Soren::Error::WriteTimeout) do
        connection.send(Soren::Request.new(method: 'post', target: '/', body: 'x' * 20_000_000))
      end

      assert_equal 'write timeout', error.message
      assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at, :<, 3
    ensure
      server&.close
    end

    #: -> void
    def test_send_raises_read_error_when_server_resets_connection_while_writing
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.readpartial(1)
        socket.setsockopt(::Socket::SOL_SOCKET, ::Socket::SO_LINGER, [1, 0].pack('ii'))
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      assert_raises(Soren::Error::ReadError) do
        connection.send(Soren::Request.new(method: 'post', target: '/', body: 'x' * 20_000_000))
      end
    ensure
      server&.close
    end

    #: -> void
    def test_send_returns_answer_of_server_that_closes_before_reading_the_whole_request
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 413 Payload Too Large\r\nContent-Length: 9\r\n\r\ntoo large")
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      response = connection.send(Soren::Request.new(method: 'post', target: '/', body: 'x' * 20_000_000))

      assert_equal 413, response.code
      assert_equal 'too large', response.body
    ensure
      server&.close
    end

    #: -> void
    def test_send_accepts_infinite_timeouts
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        sleep 0.05
        socket.write("HTTP/1.1 204 No Content\r\n\r\n")
        socket.close
      end
      connection = Soren::Connection.new(
        host:    '127.0.0.1',
        port:    server.local_address.ip_port,
        scheme:  'http',
        options: { connect_timeout: Float::INFINITY, write_timeout: Float::INFINITY, read_timeout: Float::INFINITY },
      )

      response = connection.send(Soren::Request.new(method: 'get', target: '/'))

      assert_equal 204, response.code
    ensure
      server&.close
    end

    #: -> void
    def test_send_raises_read_error_when_server_resets_connection_while_reading
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.setsockopt(::Socket::SOL_SOCKET, ::Socket::SO_LINGER, [1, 0].pack('ii'))
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      error = assert_raises(Soren::Error::ReadError) do
        connection.send(Soren::Request.new(method: 'get', target: '/'))
      end

      assert_match(/read error: /, error.message)
    ensure
      server&.close
    end

    #: -> void
    def test_send_raises_read_error_when_server_closes_connection_without_answering
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      error = assert_raises(Soren::Error::ReadError) do
        connection.send(Soren::Request.new(method: 'get', target: '/'))
      end

      assert_equal 'unexpected EOF while reading', error.message
      assert_kind_of Soren::Error::ConnectionError, error
    ensure
      server&.close
    end

    #: -> void
    def test_send_closes_socket_after_an_error
      server = TCPServer.new('127.0.0.1', 0)
      closed_by_client = Thread.new do
        socket = server.accept
        socket.write("INVALID\r\n\r\n")
        socket.read
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      assert_raises(Soren::Error::ParseError) do
        connection.send(Soren::Request.new(method: 'get', target: '/'))
      end

      assert_same closed_by_client, closed_by_client.join(5)
    ensure
      server&.close
    end

    #: -> void
    def test_send_performs_real_https_request_end_to_end
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'get',
        target:  '/anything/soren-end-to-end',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      payload = JSON.parse(response.body)
      assert_equal 'GET', payload['method']
      assert_equal 'https://httpbin.org/anything/soren-end-to-end', payload['url']
      assert_equal 'httpbin.org', payload['headers']['Host']
    end

    #: -> void
    def test_sends_get_request_over_https
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'get',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'GET', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_post_request_over_https
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'post',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'POST', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_put_request_over_https
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'put',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'PUT', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_patch_request_over_https
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'patch',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'PATCH', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_delete_request_over_https
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    443,
        scheme:  'https',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'delete',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'DELETE', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_get_request_over_http
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    80,
        scheme:  'http',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'get',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'GET', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_post_request_over_http
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    80,
        scheme:  'http',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'post',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'POST', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_put_request_over_http
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    80,
        scheme:  'http',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'put',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'PUT', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_patch_request_over_http
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    80,
        scheme:  'http',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'patch',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'PATCH', JSON.parse(response.body)['method']
    end

    #: -> void
    def test_sends_delete_request_over_http
      connection = Soren::Connection.new(
        host:    'httpbin.org',
        port:    80,
        scheme:  'http',
        options: { connect_timeout: 10.0, write_timeout: 10.0, read_timeout: 20.0 },
      )
      request = Soren::Request.new(
        method:  'delete',
        target:  '/anything/soren-real-http-test',
        headers: { 'Accept' => 'application/json' },
      )

      response = connection.send(request)

      assert_equal 200, response.code
      assert_equal 'DELETE', JSON.parse(response.body)['method']
    end
  end
end
