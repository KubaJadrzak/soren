# typed: strict
# frozen_string_literal: true

require 'openssl'

require_relative '../deadline'
require_relative '../parsers/response'
require_relative 'reader'

module Soren
  module Socket
    class IO
      #: ((TCPSocket | OpenSSL::SSL::SSLSocket) socket, Soren::Request request, Soren::Options options, host: String) -> void
      def initialize(socket, request, options, host:)
        @socket = socket #: (TCPSocket | OpenSSL::SSL::SSLSocket)
        @request = request #: Soren::Request
        @options = options #: Soren::Options
        @host = host #: String
      end

      #: -> void
      def write_request
        data = @request.to_http(host: @host)
        deadline = Deadline.start(@options.write_timeout)
        total_written = 0

        while total_written < data.bytesize
          total_written += deadline.await(@socket, Soren::Error::WriteTimeout.new('write timeout')) do
            @socket.write_nonblock(data.byteslice(total_written..), exception: false)
          end
        end
      rescue Errno::EPIPE, Errno::ECONNRESET
        # A server may answer a large request and close before it has read all of it, so its answer is still worth reading.
        nil
      rescue Errno::ETIMEDOUT => e
        raise Soren::Error::WriteTimeout, "write timeout: #{e.message}"
      rescue OpenSSL::SSL::SSLError, SystemCallError, IOError => e
        raise Soren::Error::ConnectionError, "write error: #{e.message}"
      end

      #: -> Soren::Response
      def read_response
        reader = Reader.new(@socket, deadline: Deadline.start(@options.read_timeout))
        Soren::Parsers::Response.new(reader).parse
      rescue Errno::ETIMEDOUT => e
        raise Soren::Error::ReadTimeout, "read timeout: #{e.message}"
      rescue OpenSSL::SSL::SSLError => e
        # After the handshake, only an alert from the server is about TLS, such as a missing client certificate.
        raise Soren::Error::SSLError, "SSL error: #{e.message}" if e.message.include?('alert')

        raise Soren::Error::ReadError, "read error: #{e.message}"
      rescue SystemCallError, IOError => e
        raise Soren::Error::ReadError, "read error: #{e.message}"
      end
    end
  end
end
