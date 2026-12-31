# frozen_string_literal: true

require_relative 'lib/soren/version'

Gem::Specification.new do |spec|
  spec.name = 'soren'
  spec.version = Soren::VERSION
  spec.authors = ['KubaJadrzak']
  spec.email = ['kuba.jadrzak@gmail.com']

  spec.summary = 'Simple HTTP client library'
  spec.description = 'Simple HTTP client library'
  spec.homepage = 'https://github.com/KubaJadrzak/soren'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ test/ sorbet/ .git .rubocop Gemfile]) ||
        f == 'appveyor.yml'
    end
  end
  spec.require_paths = ['lib']

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = 'https://github.com/KubaJadrzak/soren/blob/master/CHANGELOG.md'
  spec.metadata['rubygems_mfa_required'] = 'true'
end
