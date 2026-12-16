# frozen_string_literal: true
module NAST
  module Selection
    def matching(name,*values)
      children.select { |n| n.name == name.to_s && (values.empty? || n.values == values.map { |v| v.to_s.b }) }.freeze
    end

    def one(name,*values)
      matches = matching(name,*values)
      raise CardinalityError, "expected one #{name}, got #{matches.size}" unless matches.size == 1
      matches.first
    end
  end

  Node = Data.define(:name_token,:arguments,:terminator,:children,:closing) do
    include Selection
    def name = name_token.value
    def values = arguments.map(&:value).freeze
    def block? = terminator.kind == :open
    def start = name_token.start
    def finish = (closing || terminator).finish
  end

  class Document
    include Selection
    attr_reader :source,:tokens,:nodes
    alias children nodes

    def initialize(source)
      @source = source.b.freeze
      @tokens = Lexer.new(@source).tokens
      @nodes = Parser.new(@tokens).parse
      freeze
    end

    def to_source = source

    def replace(start,finish,replacement)
      unless start.is_a?(Integer) && finish.is_a?(Integer) && 0 <= start && start <= finish && finish <= source.bytesize
        raise ArgumentError, "invalid byte span"
      end
      Document.new(source.byteslice(0...start) + replacement.b + source.byteslice(finish..))
    end

    def edit(&block)
      editor = Editor.new(self)
      editor.instance_eval(&block)
      editor.document
    end

    class Parser
      def initialize(tokens)
        @tokens = tokens.reject(&:trivia?)
        @index = 0
      end
      def parse = scope(false).first

      private

      def take
        token = @tokens[@index]
        @index += 1 if token
        token
      end

      def scope(nested)
        nodes = []
        while (name = take)
          if name.kind == :close
            raise SyntaxError, "unexpected closing brace at #{name.start}" unless nested
            return [nodes.freeze,name]
          end
          raise SyntaxError, "expected directive at #{name.start}" unless name.kind == :word && !name.value.empty?
          arguments = []
          while (token = take)&.kind == :word
            arguments << token
          end
          unless token && %i[semicolon open].include?(token.kind)
            raise SyntaxError, "missing terminator for #{name.value} at #{name.start}"
          end
          children,closing = token.kind == :open ? scope(true) : [[].freeze,nil]
          nodes << Node.new(name,arguments.freeze,token,children,closing)
        end
        raise SyntaxError, "unclosed block" if nested
        [nodes.freeze,nil]
      end
    end
  end
end
