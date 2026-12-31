# typed: strict
# frozen_string_literal: true

require 'socket'
require 'openssl'

require_relative 'types/connection/host'
require_relative 'types/connection/port'
require_relative 'types/connection/scheme'
require_relative 'types/connection/uri'
require_relative 'options'
require_relative 'deadline'
require_relative 'response'
require_relative 'socket/io'

module Soren
  class Connection
    #: Soren::Options
    attr_reader :options

    #: (?host: untyped, ?port: untyped, ?scheme: untyped, ?uri: untyped, ?options: untyped) -> void
    def initialize(host: nil, port: nil, scheme: nil, uri: nil, options: {})
      host, port, scheme = resolve_connection_parts(host: host, port: port, scheme: scheme, uri: uri)

      @host = Soren::Types::Connection::Host.new(host) #: Soren::Types::Connection::Host
      @port = Soren::Types::Connection::Port.new(port) #: Soren::Types::Connection::Port
      @scheme = Soren::Types::Connection::Scheme.new(scheme) #: Soren::Types::Connection::Scheme
      @options = Soren::Options.new(options) #: Soren::Options
    end

    #: -> (TCPSocket | OpenSSL::SSL::SSLSocket)
    def open_socket
      deadline = Deadline.start(@options.connect_timeout)
      tcp = TCPSocket.new(
        @host.to_s,
        @port.to_i,
        resolv_timeout:  deadline.remaining,
        connect_timeout: deadline.remaining,
      )

      @scheme.https? ? open_ssl_socket(tcp, deadline) : tcp
    rescue IO::TimeoutError, Errno::ETIMEDOUT => e
      raise Soren::Error::TimeoutError, "connection timeout: #{e.message}"
    rescue OpenSSL::SSL::SSLError => e
      raise Soren::Error::SSLError, "SSL error: #{e.message}"
    rescue ::SocketError => e
      raise Soren::Error::DNSFailure, "DNS lookup failed: #{e.message}"
    rescue Errno::ECONNREFUSED => e
      raise Soren::Error::ConnectionRefused, "connection refused: #{e.message}"
    rescue SystemCallError, IOError => e
      raise Soren::Error::ConnectionError, "connection error: #{e.message}"
    end

    #: (Soren::Request request) -> Soren::Response
    def send(request)
      socket = open_socket
      io = Soren::Socket::IO.new(socket, request, @options, host: host_header)
      io.write_request
      io.read_response
    ensure
      socket&.close
    end

    private

    #: Soren::Types::Connection::Host
    attr_reader :host

    #: Soren::Types::Connection::Port
    attr_reader :port

    #: Soren::Types::Connection::Scheme
    attr_reader :scheme

    #: (TCPSocket tcp, Soren::Deadline deadline) -> OpenSSL::SSL::SSLSocket
    def open_ssl_socket(tcp, deadline)
      context = OpenSSL::SSL::SSLContext.new
      # OpenSSL only checks names during the handshake; post_connection_check covers IP addresses.
      context.set_params(verify_hostname: !@host.ip_address?)

      ssl = OpenSSL::SSL::SSLSocket.new(tcp, context)
      ssl.sync_close = true
      ssl.hostname = @host.to_s unless @host.ip_address?
      deadline.await(ssl, Soren::Error::TimeoutError.new('SSL connect timeout')) do
        ssl.connect_nonblock(exception: false)
      end
      ssl.post_connection_check(@host.to_s)
      verified = true
      ssl
    ensure
      tcp.close unless verified
    end

    #: -> String
    def host_header
      return @host.to_http if @port.to_i == @scheme.default_port

      "#{@host.to_http}:#{@port}"
    end

    #: (host: untyped, port: untyped, scheme: untyped, uri: untyped) -> [untyped, untyped, untyped]
    def resolve_connection_parts(host:, port:, scheme:, uri:)
      if uri.nil?
        [host, port, scheme]
      else
        unless host.nil? && port.nil? && scheme.nil?
          raise Soren::Error::ArgumentError,
                'pass either uri: or host:, port:, and scheme:, not both'
        end

        parsed_uri = Soren::Types::Connection::Uri.new(uri)
        [parsed_uri.host, parsed_uri.port, parsed_uri.scheme]
      end
    end
  end
end
