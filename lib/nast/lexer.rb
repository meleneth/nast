# frozen_string_literal: true
module NAST
  class SyntaxError < ArgumentError; end
  class CardinalityError < ArgumentError; end
  Token = Data.define(:kind, :raw, :start, :finish, :value) do
    def trivia? = %i[space comment].include?(kind)
  end

  class Lexer
    SPACE = [9,10,13,32].freeze
    PUNCT = {59=>:semicolon,123=>:open,125=>:close}.freeze

    def initialize(source)
      @source = source.b
    end

    def tokens
      result = []
      i = 0
      while i < @source.bytesize
        start = i
        b = @source.getbyte(i)
        value = nil
        if SPACE.include?(b)
          i += 1
          i += 1 while SPACE.include?(@source.getbyte(i))
          kind = :space
        elsif b == 35
          i = @source.index("\n",i) || @source.bytesize
          kind = :comment
        elsif PUNCT.key?(b)
          i += 1
          kind = PUNCT.fetch(b)
        else
          i,value = word(i)
          kind = :word
        end
        result << Token.new(kind,@source.byteslice(start...i).freeze,start,i,value&.freeze)
      end
      result.freeze
    end

    private

    def word(i)
      value = +"".b
      quote = nil
      variable = false
      closed = false
      while i < @source.bytesize
        b = @source.getbyte(i)
        if closed
          break if SPACE.include?(b) || PUNCT.key?(b)
          raise SyntaxError, "unexpected byte after quote at #{i}"
        end
        if b == 92
          following = @source.getbyte(i+1)
          raise SyntaxError, "dangling escape at #{i}" unless following
          case following
          when 34,39,92 then value << following
          when 116 then value << 9
          when 114 then value << 13
          when 110 then value << 10
          else value << b << following
          end
          i += 2
          variable = false
        elsif quote
          if b == quote
            quote = nil
            closed = true
          else
            value << b
          end
          i += 1
        elsif (b == 34 || b == 39) && value.empty?
          quote = b
          i += 1
        elsif b == 123 && variable
          ending = @source.index("}",i+1)
          raise SyntaxError, "unterminated variable at #{i}" unless ending
          name = @source.byteslice(i+1...ending)
          raise SyntaxError, "invalid variable at #{i}" unless /\A[A-Za-z0-9_]+\z/n.match?(name)
          value << @source.byteslice(i..ending)
          i = ending + 1
          variable = false
        elsif SPACE.include?(b) || PUNCT.key?(b)
          break
        else
          value << b
          variable = b == 36
          i += 1
        end
      end
      raise SyntaxError, "unterminated quote at #{i}" if quote
      [i,value]
    end
  end
end
