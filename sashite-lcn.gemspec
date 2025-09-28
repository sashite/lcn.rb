# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name    = "sashite-lcn"
  spec.version = ::File.read("VERSION.semver").chomp
  spec.author  = "Cyril Kato"
  spec.email   = "contact@cyril.email"
  spec.summary = "LCN (Location Condition Notation) implementation for Ruby with environmental constraint validation"

  spec.description = <<~DESC
    LCN (Location Condition Notation) provides a rule-agnostic format for describing location conditions
    in abstract strategy board games. This gem implements the LCN Specification v1.0.0 with a modern
    Ruby interface featuring immutable condition objects and functional programming principles. LCN
    enables standardized representation of environmental constraints on board locations using reserved
    keywords ("empty", "enemy") and QPI piece identifiers with CELL coordinate system integration.
    Perfect for movement validation, pre-condition checking, constraint evaluation, and rule-agnostic
    game logic requiring precise location state requirements across multiple game types and traditions.
  DESC

  spec.homepage               = "https://github.com/sashite/lcn.rb"
  spec.license                = "MIT"
  spec.files                  = ::Dir["LICENSE.md", "README.md", "lib/**/*"]
  spec.required_ruby_version  = ">= 3.2.0"

  # Runtime dependencies on foundational specifications
  spec.add_dependency "sashite-cell", "~> 2.0"
  spec.add_dependency "sashite-qpi", "~> 1.0"

  spec.metadata = {
    "bug_tracker_uri"       => "https://github.com/sashite/lcn.rb/issues",
    "documentation_uri"     => "https://rubydoc.info/github/sashite/lcn.rb/main",
    "homepage_uri"          => "https://github.com/sashite/lcn.rb",
    "source_code_uri"       => "https://github.com/sashite/lcn.rb",
    "specification_uri"     => "https://sashite.dev/specs/lcn/1.0.0/",
    "rubygems_mfa_required" => "true"
  }
end
