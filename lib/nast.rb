# frozen_string_literal: true
require_relative "nast/lexer"
require_relative "nast/document"
require_relative "nast/editor"

module NAST
  def self.parse(source) = Document.new(source)
  def self.build(&block) = parse("").edit(&block)
end
