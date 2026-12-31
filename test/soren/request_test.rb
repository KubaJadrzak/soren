# typed: strict
# frozen_string_literal: true

require_relative '../test_helper'
require_relative '../../lib/soren/request'

module Soren
  class RequestTest < Minitest::Test
    #: -> void
    def test_stores_method
      request = Request.new(method: 'GET', target: '/users')

      assert_equal 'get', request.method.to_s
    end

    #: -> void
    def test_stores_symbol_method
      request = Request.new(method: :post, target: '/users')

      assert_equal 'post', request.method.to_s
    end

    #: -> void
    def test_stores_target
      request = Request.new(method: 'get', target: '/users')

      assert_equal '/users', request.target.to_s
    end

    #: -> void
    def test_stores_target_with_query_string
      request = Request.new(method: 'get', target: '/users?page=1')

      assert_equal '/users?page=1', request.target.to_s
    end

    #: -> void
    def test_stores_headers
      request = Request.new(method: 'get', target: '/users', headers: { 'Accept' => 'application/json' })

      assert_equal({ 'Accept' => 'application/json' }, request.headers.to_h)
    end

    #: -> void
    def test_stores_body
      request = Request.new(method: 'post', target: '/users', body: '{"name":"Alice"}')

      assert_equal '{"name":"Alice"}', request.body.to_s
    end

    #: -> void
    def test_headers_defaults_to_empty_hash
      request = Request.new(method: 'get', target: '/users')

      assert_equal({}, request.headers.to_h)
    end

    #: -> void
    def test_body_defaults_to_nil
      request = Request.new(method: 'get', target: '/users')

      assert_nil request.body.to_http
    end

    #: -> void
    def test_rejects_invalid_method
      error = assert_raises(Soren::Error::ArgumentError) do
        Request.new(method: 'options', target: '/users')
      end

      assert_equal 'method must be one of get, post, put, patch, delete', error.message
    end

    #: -> void
    def test_to_http_without_headers_or_body
      request = Request.new(method: 'get', target: '/users?page=1')

      assert_equal "GET /users?page=1 HTTP/1.1\r\nHost: example.com\r\nUser-Agent: soren/#{Soren::VERSION}\r\nConnection: close\r\n\r\n", request.to_http(host: 'example.com')
    end

    #: -> void
    def test_to_http_with_headers_and_body
      request = Request.new(
        method:  :post,
        target:  '/users',
        headers: {
          'Content-Type' => 'application/json',
          'Accept'       => 'application/json',
        },
        body:    '{"name":"Alice"}',
      )

      expected_http = [
        'POST /users HTTP/1.1',
        'Host: example.com',
        "User-Agent: soren/#{Soren::VERSION}",
        'Connection: close',
        'Content-Length: 16',
        'Content-Type: application/json',
        'Accept: application/json',
        '',
        '{"name":"Alice"}',
      ].join("\r\n")

      assert_equal expected_http, request.to_http(host: 'example.com')
    end

    #: -> void
    def test_to_http_joins_headers_and_body_with_different_encodings
      request = Request.new(
        method:  :post,
        target:  '/users',
        headers: { 'X-Name' => 'Zoë'.encode('ISO-8859-1') },
        body:    'Zoë',
      )

      expected_http = [
        'POST /users HTTP/1.1',
        'Host: example.com',
        "User-Agent: soren/#{Soren::VERSION}",
        'Connection: close',
        'Content-Length: 4',
        "X-Name: Zo\xEB",
        '',
        "Zo\xC3\xAB",
      ].join("\r\n")

      assert_equal expected_http.b, request.to_http(host: 'example.com')
    end

    #: -> void
    def test_to_http_sends_zero_content_length_for_post_without_body
      request = Request.new(method: 'post', target: '/users')

      assert_includes request.to_http(host: 'example.com'), "Content-Length: 0\r\n"
    end

    #: -> void
    def test_to_http_sends_no_content_length_for_delete_without_body
      request = Request.new(method: 'delete', target: '/users/1')

      refute_includes request.to_http(host: 'example.com'), 'Content-Length'
    end

    #: -> void
    def test_to_http_sends_zero_content_length_for_delete_with_empty_body
      request = Request.new(method: 'delete', target: '/users/1', body: '')

      assert_includes request.to_http(host: 'example.com'), "Content-Length: 0\r\n"
    end

    #: -> void
    def test_to_http_does_not_duplicate_content_length_header
      request = Request.new(
        method:  :post,
        target:  '/users',
        headers: { 'Content-Length' => '99' },
        body:    '{"name":"Alice"}',
      )

      assert_match 'Content-Length: 99', request.to_http(host: 'example.com')
      assert_equal 1, request.to_http(host: 'example.com').scan('Content-Length').size
    end

    #: -> void
    def test_to_http_does_not_duplicate_host_header
      request = Request.new(
        method:  :get,
        target:  '/users',
        headers: { 'Host' => 'api.example.com' },
      )

      expected_http = [
        'GET /users HTTP/1.1',
        "User-Agent: soren/#{Soren::VERSION}",
        'Connection: close',
        'Host: api.example.com',
        '',
        '',
      ].join("\r\n")

      assert_equal expected_http, request.to_http(host: 'example.com')
    end
  end
end
