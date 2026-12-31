# typed: strict
# frozen_string_literal: true

require_relative '../../test_helper'
require 'openssl'
require 'socket'

module Soren
  module Socket
    class IOTest < Minitest::Test
      #: -> void
      def test_raises_read_error_when_tls_connection_is_cut_off
        key = OpenSSL::PKey::EC.generate('prime256v1')
        certificate = OpenSSL::X509::Certificate.new
        certificate.public_key = key
        certificate.not_before = Time.now - 60
        certificate.not_after = Time.now + 60
        certificate.sign(key, 'SHA256')
        context = OpenSSL::SSL::SSLContext.new
        context.add_certificate(certificate, key)
        client, server = UNIXSocket.pair
        Thread.new do
          socket = OpenSSL::SSL::SSLSocket.new(server, context).accept
          socket.gets("\r\n\r\n")
          server.close
        end
        socket = OpenSSL::SSL::SSLSocket.new(client).connect
        io = IO.new(socket, Soren::Request.new(method: 'get', target: '/'), Soren::Options.new({}), host: 'example.com')
        io.write_request

        error = assert_raises(Soren::Error::ReadError) { io.read_response }

        assert_match(/read error: /, error.message)
      ensure
        client&.close
        server&.close
      end

      #: -> void
      def test_raises_ssl_error_when_server_requires_a_client_certificate
        key = OpenSSL::PKey::EC.generate('prime256v1')
        certificate = OpenSSL::X509::Certificate.new
        certificate.public_key = key
        certificate.not_before = Time.now - 60
        certificate.not_after = Time.now + 60
        certificate.sign(key, 'SHA256')
        context = OpenSSL::SSL::SSLContext.new
        context.add_certificate(certificate, key)
        context.verify_mode = OpenSSL::SSL::VERIFY_PEER | OpenSSL::SSL::VERIFY_FAIL_IF_NO_PEER_CERT
        client, server = UNIXSocket.pair
        Thread.new do
          OpenSSL::SSL::SSLSocket.new(server, context).accept
        rescue OpenSSL::SSL::SSLError
          nil
        end
        socket = OpenSSL::SSL::SSLSocket.new(client).connect
        io = IO.new(socket, Soren::Request.new(method: 'get', target: '/'), Soren::Options.new({}), host: 'example.com')
        io.write_request

        error = assert_raises(Soren::Error::SSLError) { io.read_response }

        assert_match(/alert certificate required/, error.message)
      ensure
        client&.close
        server&.close
      end

      #: -> void
      def test_raises_connection_error_when_tls_breaks_while_writing
        client, server = UNIXSocket.pair
        socket = OpenSSL::SSL::SSLSocket.new(client)
        io = IO.new(socket, Soren::Request.new(method: 'get', target: '/'), Soren::Options.new({}), host: 'example.com')

        error = socket.stub(:write_nonblock, ->(*_args, **_options) { raise OpenSSL::SSL::SSLError, 'SSL_write' }) do
          assert_raises(Soren::Error::ConnectionError) { io.write_request }
        end

        assert_equal 'write error: SSL_write', error.message
      ensure
        client&.close
        server&.close
      end

      #: -> void
      def test_raises_write_timeout_when_operating_system_gives_up
        server = TCPServer.new('127.0.0.1', 0)
        socket = TCPSocket.new('127.0.0.1', server.local_address.ip_port)
        io = IO.new(socket, Soren::Request.new(method: 'get', target: '/'), Soren::Options.new({}), host: 'example.com')

        error = socket.stub(:write_nonblock, ->(*_args, **_options) { raise Errno::ETIMEDOUT }) do
          assert_raises(Soren::Error::WriteTimeout) { io.write_request }
        end

        assert_match(/write timeout: .*timed out/, error.message)
      ensure
        socket&.close
        server&.close
      end

      #: -> void
      def test_raises_read_timeout_when_operating_system_gives_up
        server = TCPServer.new('127.0.0.1', 0)
        socket = TCPSocket.new('127.0.0.1', server.local_address.ip_port)
        io = IO.new(socket, Soren::Request.new(method: 'get', target: '/'), Soren::Options.new({}), host: 'example.com')

        error = socket.stub(:read_nonblock, ->(*_args, **_options) { raise Errno::ETIMEDOUT }) do
          assert_raises(Soren::Error::ReadTimeout) { io.read_response }
        end

        assert_match(/read timeout: .*timed out/, error.message)
      ensure
        socket&.close
        server&.close
      end
    end
  end
end
