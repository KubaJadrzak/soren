# frozen_string_literal: true

require_relative 'lib/soren/version'

Gem::Specification.new do |spec|
  spec.name = 'soren'
  spec.version = Soren::VERSION
  spec.authors = ['KubaJadrzak']
  spec.email = ['kuba.jadrzak@gmail.com']

  spec.summary = 'Simple HTTP client library'
  spec.description = 'Sends HTTP and HTTPS requests with separate connect, write and read timeouts, decodes gzip and deflate, and works with WebMock.'
  spec.homepage = 'https://github.com/KubaJadrzak/soren'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  spec.files = Dir.glob(%w[lib/**/*.rb sig/**/*.rbs CHANGELOG.md LICENSE.txt README.md], base: __dir__)
  spec.require_paths = ['lib']

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = 'https://github.com/KubaJadrzak/soren/blob/master/CHANGELOG.md'
  spec.metadata['rubygems_mfa_required'] = 'true'
end
