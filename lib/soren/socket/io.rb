# typed: strict
# frozen_string_literal: true

require 'openssl'

require_relative '../deadline'
require_relative '../parsers/response'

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

      #: -> Integer
      def write_request
        data = @request.to_http(host: @host)
        deadline = Deadline.start(@options.write_timeout)
        total_written = 0

        while total_written < data.bytesize
          total_written += deadline.await(@socket, Soren::Error::WriteTimeout.new('write timeout')) do
            @socket.write_nonblock(data.byteslice(total_written..), exception: false)
          end
        end

        total_written
      rescue Errno::ETIMEDOUT => e
        raise Soren::Error::WriteTimeout, "write timeout: #{e.message}"
      rescue OpenSSL::SSL::SSLError => e
        raise Soren::Error::SSLError, "SSL error: #{e.message}"
      rescue SystemCallError, IOError => e
        raise Soren::Error::ConnectionError, "write error: #{e.message}"
      end

      #: -> Hash[Symbol, untyped]
      def read_response
        deadline = Deadline.start(@options.read_timeout)
        Soren::Parsers::Response.new(@socket, deadline: deadline).parse
      rescue Errno::ETIMEDOUT => e
        raise Soren::Error::ReadTimeout, "read timeout: #{e.message}"
      rescue OpenSSL::SSL::SSLError => e
        raise Soren::Error::SSLError, "SSL error: #{e.message}"
      rescue SystemCallError, IOError => e
        raise Soren::Error::ReadError, "read error: #{e.message}"
      end
    end
  end
end
