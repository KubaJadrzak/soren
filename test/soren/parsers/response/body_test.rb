# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/parsers/response/body'
require_relative '../../../../lib/soren/types/response/headers'
require_relative '../../../../lib/soren/types/response/code'
require_relative '../../../../lib/soren/socket/reader'
require 'stringio'
require 'zlib'

module Soren
  module Parsers
    class Response
      class BodyTest < Minitest::Test
        #: -> void
        def test_reads_body_using_content_length
          socket = StringIO.new('helloTRAILING')
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['5'] })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
        end

        #: -> void
        def test_reads_chunked_body
          socket = StringIO.new("5\r\nhello\r\n6\r\n world\r\n0\r\n\r\n")
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello world', body
        end

        #: -> void
        def test_reads_chunked_body_with_extension_and_trailers
          socket = StringIO.new("5;name=value\r\nhello\r\n0\r\nX-Checksum: abc\r\n\r\nTRAILING")
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })
          reader = Soren::Socket::Reader.new(socket)

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
          assert_equal 'TRAILING', reader.read_all
        end

        #: -> void
        def test_raises_when_chunked_body_is_cut_off
          socket = StringIO.new("5\r\nhello\r\n")
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          error = assert_raises(Soren::Error::ReadError) do
            Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'unexpected EOF while reading', error.message
        end

        #: -> void
        def test_rejects_invalid_chunk_size
          socket = StringIO.new("5\r\nhello\r\nzz\r\nworld\r\n0\r\n\r\n")
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid chunk size', error.message
        end

        #: -> void
        def test_reads_until_the_connection_closes_when_no_length_is_declared
          socket = StringIO.new('hello until close')
          headers = Soren::Types::Response::Headers.new({})

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello until close', body
        end

        #: -> void
        def test_returns_empty_body_for_status_two_zero_four
          socket = StringIO.new('should be ignored')
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['17'] })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(204)).parse

          assert_equal '', body
        end

        #: -> void
        def test_returns_empty_body_for_status_three_zero_four
          socket = StringIO.new('should be ignored')
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['17'] })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(304)).parse

          assert_equal '', body
        end

        #: -> void
        def test_decodes_gzip_encoded_body
          plain_body = 'hello gzip'
          encoded_body = Zlib.gzip(plain_body)
          socket = StringIO.new(encoded_body)
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['gzip'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_decodes_deflate_encoded_body
          plain_body = 'hello deflate'
          encoded_body = Zlib::Deflate.deflate(plain_body)
          socket = StringIO.new(encoded_body)
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_decodes_raw_deflate_encoded_body
          plain_body = 'hello raw deflate'
          encoded_body = Zlib::Deflate.new(nil, -Zlib::MAX_WBITS).deflate(plain_body, Zlib::FINISH)
          socket = StringIO.new(encoded_body)
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_rejects_invalid_deflate_body
          socket = StringIO.new('not-deflate')
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['11'],
                                                          'content-encoding' => ['deflate'],
                                                        })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid deflate encoded body', error.message
        end

        #: -> void
        def test_decodes_multiple_content_encodings_in_order
          plain_body = 'hello multiple encodings'
          deflated_body = Zlib::Deflate.deflate(plain_body)
          encoded_body = Zlib.gzip(deflated_body)
          socket = StringIO.new(encoded_body)
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate, gzip'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_rejects_unsupported_content_encoding
          socket = StringIO.new('hello')
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['5'],
                                                          'content-encoding' => ['br'],
                                                        })

          error = assert_raises(Soren::Error::ProtocolError) do
            Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'unsupported content-encoding: br', error.message
        end

        #: -> void
        def test_rejects_invalid_gzip_body
          socket = StringIO.new('not-gzip')
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['8'],
                                                          'content-encoding' => ['gzip'],
                                                        })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: Soren::Socket::Reader.new(socket), headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid gzip encoded body', error.message
        end
      end
    end
  end
end
