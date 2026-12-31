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
          reader = Soren::Socket::Reader.new(StringIO.new('helloTRAILING'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['5'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
        end

        #: -> void
        def test_reads_chunked_body
          reader = Soren::Socket::Reader.new(StringIO.new("5\r\nhello\r\n6\r\n world\r\n0\r\n\r\n"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello world', body
          assert_equal Encoding::BINARY, body.encoding
        end

        #: -> void
        def test_reads_chunk_size_as_hexadecimal_number
          reader = Soren::Socket::Reader.new(StringIO.new("1A\r\nabcdefghijklmnopqrstuvwxyz\r\n0\r\n\r\n"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'abcdefghijklmnopqrstuvwxyz', body
        end

        #: -> void
        def test_accepts_chunked_body_without_the_final_line
          reader = Soren::Socket::Reader.new(StringIO.new("5\r\nhello\r\n0\r\n"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
        end

        #: -> void
        def test_decodes_chunked_gzip_body_and_ignores_content_length
          encoded_body = Zlib.gzip('hello')
          reader = Soren::Socket::Reader.new(StringIO.new("#{encoded_body.bytesize.to_s(16)}\r\n#{encoded_body}\r\n0\r\n\r\n".b), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'transfer-encoding' => ['Chunked'],
                                                          'content-encoding'  => ['GZIP'],
                                                          'content-length'    => ['1'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
        end

        #: -> void
        def test_reads_chunked_body_with_extension_and_trailers
          reader = Soren::Socket::Reader.new(StringIO.new("5;name=value\r\nhello\r\n0\r\nX-Checksum: abc\r\n\r\nTRAILING"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello', body
          assert_equal 'TRAILING', reader.read_all
        end

        #: -> void
        def test_raises_when_chunked_body_is_cut_off
          reader = Soren::Socket::Reader.new(StringIO.new("5\r\nhello\r\n"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          error = assert_raises(Soren::Error::ReadError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'unexpected EOF while reading', error.message
        end

        #: -> void
        def test_rejects_invalid_chunk_size
          reader = Soren::Socket::Reader.new(StringIO.new("5\r\nhello\r\nzz\r\nworld\r\n0\r\n\r\n"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid chunk size', error.message
        end

        #: -> void
        def test_reads_until_the_connection_closes_when_no_length_is_declared
          reader = Soren::Socket::Reader.new(StringIO.new('hello until close'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({})

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'hello until close', body
        end

        #: -> void
        def test_returns_empty_body_for_status_two_zero_four
          reader = Soren::Socket::Reader.new(StringIO.new('should be ignored'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['17'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(204)).parse

          assert_equal '', body
        end

        #: -> void
        def test_returns_empty_body_for_status_three_zero_four
          reader = Soren::Socket::Reader.new(StringIO.new('should be ignored'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['17'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(304)).parse

          assert_equal '', body
        end

        #: -> void
        def test_decodes_gzip_encoded_body
          plain_body = 'hello gzip'
          encoded_body = Zlib.gzip(plain_body)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['gzip'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_decodes_deflate_encoded_body
          plain_body = 'hello deflate'
          encoded_body = Zlib::Deflate.deflate(plain_body)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_decodes_raw_deflate_encoded_body
          plain_body = 'hello raw deflate'
          encoded_body = Zlib::Deflate.new(nil, -Zlib::MAX_WBITS).deflate(plain_body, Zlib::FINISH)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_rejects_invalid_deflate_body
          reader = Soren::Socket::Reader.new(StringIO.new('not-deflate'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['11'],
                                                          'content-encoding' => ['deflate'],
                                                        })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid deflate encoded body', error.message
        end

        #: -> void
        def test_decodes_multiple_content_encodings_in_order
          plain_body = 'hello multiple encodings'
          deflated_body = Zlib::Deflate.deflate(plain_body)
          encoded_body = Zlib.gzip(deflated_body)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => [encoded_body.bytesize.to_s],
                                                          'content-encoding' => ['deflate, gzip'],
                                                        })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal plain_body, body
        end

        #: -> void
        def test_rejects_unsupported_content_encoding
          reader = Soren::Socket::Reader.new(StringIO.new('hello'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['5'],
                                                          'content-encoding' => ['br'],
                                                        })

          error = assert_raises(Soren::Error::ProtocolError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'unsupported content-encoding: br', error.message
        end

        #: -> void
        def test_rejects_invalid_gzip_body
          reader = Soren::Socket::Reader.new(StringIO.new('not-gzip'), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({
                                                          'content-length'   => ['8'],
                                                          'content-encoding' => ['gzip'],
                                                        })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid gzip encoded body', error.message
        end

        #: -> void
        def test_rejects_gzip_body_with_wrong_checksum
          encoded_body = Zlib.gzip('hello')
          encoded_body.setbyte(-8, encoded_body.getbyte(-8).to_i ^ 0xFF)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-encoding' => ['gzip'] })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid gzip encoded body', error.message
        end

        #: -> void
        def test_returns_empty_body_when_encoded_body_is_empty
          reader = Soren::Socket::Reader.new(StringIO.new(''), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-length' => ['0'], 'content-encoding' => ['gzip'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal '', body
        end

        #: -> void
        def test_decodes_x_gzip_encoded_body_as_binary
          reader = Soren::Socket::Reader.new(StringIO.new(Zlib.gzip('Zoë')), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-encoding' => ['x-gzip'] })

          body = Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse

          assert_equal 'Zoë'.b, body
          assert_equal Encoding::BINARY, body.encoding
        end

        #: -> void
        def test_rejects_raw_deflate_body_that_is_cut_off
          encoded_body = Zlib::Deflate.new(nil, -Zlib::MAX_WBITS).deflate('hello raw deflate', Zlib::FINISH)
          reader = Soren::Socket::Reader.new(StringIO.new(encoded_body.byteslice(0, 10).to_s), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'content-encoding' => ['deflate'] })

          error = assert_raises(Soren::Error::ParseError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'invalid deflate encoded body', error.message
        end

        #: -> void
        def test_raises_read_error_when_chunk_size_is_cut_off
          reader = Soren::Socket::Reader.new(StringIO.new("5\r\nhello\r\n1"), deadline: Soren::Deadline.start(5.0))
          headers = Soren::Types::Response::Headers.new({ 'transfer-encoding' => ['chunked'] })

          error = assert_raises(Soren::Error::ReadError) do
            Soren::Parsers::Response::Body.new(reader: reader, headers: headers, code: Soren::Types::Response::Code.new(200)).parse
          end

          assert_equal 'unexpected EOF while reading', error.message
        end
      end
    end
  end
end
