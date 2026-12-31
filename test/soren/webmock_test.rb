# typed: strict
# frozen_string_literal: true

require_relative '../test_helper'
require 'open3'
require 'socket'
require 'webmock'
require_relative '../../lib/soren/webmock'

module Soren
  class WebMockTest < Minitest::Test
    include WebMock::API

    #: -> void
    def setup
      WebMock.enable!
      WebMock.disable_net_connect!
    end

    #: -> void
    def teardown
      WebMock.reset!
      WebMock.reset_callbacks
      WebMock.disable!
    end

    #: -> void
    def test_returns_stubbed_response_for_get_request
      stub_request(:get, 'http://example.com/hello')
        .to_return(status: 200, body: 'hello world', headers: { 'Content-Type' => 'text/plain' })

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      response = connection.send(Soren::Request.new(method: :get, target: '/hello'))

      assert_equal 200, response.code
      assert_equal 'hello world', response.body
      assert_equal ['text/plain'], response.headers['content-type']
    end

    #: -> void
    def test_returns_stubbed_response_for_post_request_with_body
      stub_request(:post, 'http://example.com/data')
        .with(body: '{"key":"value"}')
        .to_return(status: 201, body: 'created', headers: {})

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      response = connection.send(Soren::Request.new(method: :post, target: '/data', body: '{"key":"value"}'))

      assert_equal 201, response.code
      assert_equal 'created', response.body
    end

    #: -> void
    def test_records_requests_made
      stub_request(:any, /example.com/)

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      connection.send(Soren::Request.new(method: :get, target: '/first'))
      connection.send(Soren::Request.new(method: :post, target: '/second', body: 'hello'))

      assert_equal %i[get post], WebMock.executed_requests.map(&:method)
      assert_equal [nil, 'hello'], WebMock.executed_requests.map(&:body)
    end

    #: -> void
    def test_matches_stub_by_scheme_port_and_headers
      stub_request(:get, 'https://example.com:8443/hello')
        .with(headers: { 'Accept' => 'text/plain' })
        .to_return(body: 'hello')
      connection = Soren::Connection.new(host: 'example.com', port: 8443, scheme: 'https')

      response = connection.send(Soren::Request.new(method: :get, target: '/hello', headers: { 'Accept' => 'text/plain' }))

      assert_equal 'hello', response.body
    end

    #: -> void
    def test_raises_the_error_of_the_stub
      stub_request(:get, 'http://example.com/broken').to_raise(Soren::Error::ConnectionRefused)
      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')

      assert_raises(Soren::Error::ConnectionRefused) do
        connection.send(Soren::Request.new(method: :get, target: '/broken'))
      end
    end

    #: -> void
    def test_runs_callback_after_a_stubbed_request
      bodies = [] #: Array[String]
      WebMock.after_request { |_signature, response| bodies << response.body }
      stub_request(:get, 'http://example.com/hello').to_return(body: 'hello')
      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')

      connection.send(Soren::Request.new(method: :get, target: '/hello'))

      assert_equal ['hello'], bodies
    end

    #: -> void
    def test_raises_when_net_connect_blocked_and_no_stub_matches
      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')

      assert_raises(WebMock::NetConnectNotAllowedError) do
        connection.send(Soren::Request.new(method: :get, target: '/unstubbed'))
      end
    end

    #: -> void
    def test_stub_with_multiple_response_headers
      stub_request(:get, 'http://example.com/multi')
        .to_return(
          status:  200,
          body:    '',
          headers: { 'Set-Cookie' => ['a=1', 'b=2'], 'X-Custom' => 'value' },
        )

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      response = connection.send(Soren::Request.new(method: :get, target: '/multi'))

      assert_equal ['a=1', 'b=2'], response.headers['set-cookie']
      assert_equal ['value'], response.headers['x-custom']
    end

    #: -> void
    def test_stub_with_non_ok_status_and_message
      stub_request(:get, 'http://example.com/gone')
        .to_return(status: [404, 'Not Found'], body: 'missing')

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      response = connection.send(Soren::Request.new(method: :get, target: '/gone'))

      assert_equal 404, response.code
      assert_equal 'Not Found', response.message
      assert_equal 'missing', response.body
    end

    #: -> void
    def test_records_request_signature_for_assertion
      stub_request(:get, 'http://example.com/check').to_return(status: 200, body: '')

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')
      connection.send(Soren::Request.new(method: :get, target: '/check'))

      assert_requested :get, 'http://example.com/check'
    end

    #: -> void
    def test_stubs_host_that_cannot_be_resolved
      stub_request(:get, 'http://no-such-host-1234.invalid/hello').to_return(status: 200, body: 'hello')

      connection = Soren::Connection.new(host: 'no-such-host-1234.invalid', port: 80, scheme: 'http')
      response = connection.send(Soren::Request.new(method: :get, target: '/hello'))

      assert_equal 'hello', response.body
    end

    #: -> void
    def test_raises_timeout_when_stub_times_out
      stub_request(:get, 'http://example.com/slow').to_timeout

      connection = Soren::Connection.new(host: 'example.com', port: 80, scheme: 'http')

      assert_raises(Soren::Error::TimeoutError) do
        connection.send(Soren::Request.new(method: :get, target: '/slow'))
      end
    end

    #: -> void
    def test_stubs_requests_when_loaded_after_webmock_was_enabled
      script = <<~RUBY
        require 'webmock'
        WebMock.enable!
        require 'soren/webmock'
        include WebMock::API

        stub_request(:get, 'http://no-such-host-1234.invalid/').to_return(body: 'stubbed')
        connection = Soren::Connection.new(host: 'no-such-host-1234.invalid', port: 80, scheme: 'http')
        print connection.send(Soren::Request.new(method: :get, target: '/')).body
      RUBY

      output, = Open3.capture2e(RbConfig.ruby, '-I', File.expand_path('../../lib', __dir__.to_s), '-e', script)

      assert_equal 'stubbed', output
    end

    #: -> void
    def test_performs_real_requests_when_loaded_without_enabling_webmock
      script = <<~RUBY
        require 'webmock'
        require 'soren/webmock'

        connection = Soren::Connection.new(host: 'no-such-host-1234.invalid', port: 80, scheme: 'http')
        begin
          connection.send(Soren::Request.new(method: :get, target: '/'))
        rescue Soren::Error::DNSFailure
          print 'real request'
        end
      RUBY

      output, = Open3.capture2e(RbConfig.ruby, '-I', File.expand_path('../../lib', __dir__.to_s), '-e', script)

      assert_equal 'real request', output
    end

    #: -> void
    def test_performs_real_request_when_webmock_is_disabled
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\nreal")
        socket.close
      end
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      WebMock.disable!
      response = connection.send(Soren::Request.new(method: :get, target: '/'))

      assert_equal 'real', response.body
    ensure
      server&.close
    end

    #: -> void
    def test_performs_real_request_when_net_connect_is_allowed
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\nreal")
        socket.close
      end
      port = server.local_address.ip_port
      connection = Soren::Connection.new(host: '127.0.0.1', port: port, scheme: 'http')

      WebMock.disable_net_connect!(allow_localhost: true)
      response = connection.send(Soren::Request.new(method: :get, target: '/'))

      assert_equal 'real', response.body
      assert_requested :get, "http://127.0.0.1:#{port}/"
    ensure
      server&.close
    end

    #: -> void
    def test_runs_callback_after_a_real_request
      server = TCPServer.new('127.0.0.1', 0)
      Thread.new do
        socket = server.accept
        socket.gets("\r\n\r\n")
        socket.write("HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\nreal")
        socket.close
      end
      bodies = [] #: Array[String]
      WebMock.after_request { |_signature, response| bodies << response.body }
      WebMock.disable_net_connect!(allow_localhost: true)
      connection = Soren::Connection.new(host: '127.0.0.1', port: server.local_address.ip_port, scheme: 'http')

      connection.send(Soren::Request.new(method: :get, target: '/'))

      assert_equal ['real'], bodies
    ensure
      server&.close
    end
  end
end
