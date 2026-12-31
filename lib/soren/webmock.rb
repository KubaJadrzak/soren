# typed: strict
# frozen_string_literal: true

require 'webmock'
require_relative '../soren'

# @requires_ancestor: Soren::Connection
module SorenWebMockHook
  #: (untyped request) -> Soren::Response
  def send(request)
    return super unless WebMock::HttpLibAdapters::SorenAdapter.enabled? && request.is_a?(Soren::Request)

    sig = WebMock::RequestSignature.new(
      request.method.to_s.to_sym,
      "#{scheme}://#{host.to_http}:#{port}#{request.target}",
      body:    request.body.to_s,
      headers: request.headers.to_h,
    )

    WebMock::RequestRegistry.instance.requested_signatures.put(sig)

    if (webmock_response = WebMock::StubRegistry.instance.response_for_request(sig))
      webmock_response.raise_error_if_any
      raise Soren::Error::TimeoutError, 'connection timeout' if webmock_response.should_timeout

      if WebMock::CallbackRegistry.any_callbacks?
        WebMock::CallbackRegistry.invoke_callbacks({ lib: :soren }, sig, webmock_response)
      end

      build_soren_response(webmock_response)
    elsif WebMock.net_connect_allowed?(sig.uri)
      response = super

      if WebMock::CallbackRegistry.any_callbacks?
        wm = WebMock::Response.new
        wm.status = [response.code, response.message]
        wm.headers = response.headers
        wm.body = response.body
        WebMock::CallbackRegistry.invoke_callbacks({ lib: :soren, real_request: true }, sig, wm)
      end

      response
    else
      raise WebMock::NetConnectNotAllowedError, sig
    end
  end

  private

  #: (WebMock::Response webmock_response) -> Soren::Response
  def build_soren_response(webmock_response)
    raw_headers = webmock_response.headers || {}
    headers = raw_headers.to_h { |key, value| [key.to_s, Array(value).map(&:to_s)] }

    Soren::Response.from_parts(
      code:    webmock_response.status[0],
      message: webmock_response.status[1].to_s,
      version: '1.1',
      headers: headers,
      body:    webmock_response.body.to_s,
    )
  end
end

module WebMock
  module HttpLibAdapters
    class SorenAdapter < HttpLibAdapter
      adapter_for :soren

      # `WebMock.enable!` skips adapters loaded after it, so this one starts in the state of the Net::HTTP one.
      @enabled = !Net::HTTP.equal?(NetHttpAdapter::OriginalNetHTTP) #: bool

      class << self
        #: -> void
        def enable!
          @enabled = true
        end

        #: -> void
        def disable!
          @enabled = false
        end

        #: -> bool
        def enabled? = @enabled
      end
    end
  end
end

Soren::Connection.prepend(SorenWebMockHook)
