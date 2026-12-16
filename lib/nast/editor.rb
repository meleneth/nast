# frozen_string_literal: true
module NAST
  module Encoding
    module_function
    def name(value)
      text = value.to_s
      raise ArgumentError, "invalid directive name" unless /\A[A-Za-z_][A-Za-z0-9_]*\z/.match?(text)
      text
    end

    def argument(value)
      text = value.to_s
      raise ArgumentError, "NUL not permitted" if text.include?("\0")
      return text if /\A[^\s;{}#"'\\]+\z/.match?(text)
      '"' + text.gsub(/["\\\t\r\n]/) { |c|
        {"\""=>"\\\"","\\"=>"\\\\","\t"=>"\\t","\r"=>"\\r","\n"=>"\\n"}.fetch(c)
      } + '"'
    end
  end

  module Vocabulary
    def server(*values,&body) = block(:server,*values,&body)
    def http(&body) = block(:http,&body)
    def events(&body) = block(:events,&body)
    def location(*values,regex: nil,&body)
      raise ArgumentError, "choose positional arguments or regex" if regex && !values.empty?
      block(:location,*(regex ? ["~",regex] : values),&body)
    end
  end

  class Editor
    include Vocabulary
    attr_reader :document
    def initialize(document)
      @document = document
    end
    def publish(document) = @document = document
    def scope = Scope.new(self,[])
    def directive(name,*values) = scope.directive(name,*values)
    def append_directive(name,*values) = scope.append_directive(name,*values)
    def block(name,*values,&body) = scope.block(name,*values,&body)
  end

  class Scope
    include Vocabulary
    def initialize(editor,path)
      @editor,@path = editor,path
    end

    def directive(name,*values)
      key = Encoding.name(name)
      matches = children.select { |n| n.name == key }
      raise CardinalityError, "ambiguous directive #{key}" if matches.size > 1
      return append_directive(key,*values) if matches.empty?
      node = matches.first
      raise CardinalityError, "#{key} is a block" if node.block?
      return self if node.values == values.map { |v| v.to_s.b }
      if node.arguments.size == values.size
        node.arguments.zip(values).reverse_each do |token,value|
          next if token.value == value.to_s.b
          replace(token.start,token.finish,Encoding.argument(value))
        end
      else
        from,to = node.name_token.finish,node.terminator.start
        if document.tokens.any? { |t| t.kind == :comment && t.start >= from && t.finish <= to }
          raise ArgumentError, "cannot change argument count across comments"
        end
        text = values.empty? ? "" : " " + values.map { |v| Encoding.argument(v) }.join(" ")
        replace(from,to,text)
      end
      self
    end

    def append_directive(name,*values)
      insert(([Encoding.name(name)] + values.map { |v| Encoding.argument(v) }).join(" ") + ";")
      self
    end

    def block(name,*values,&body)
      key = Encoding.name(name)
      args = values.map { |v| v.to_s.b }
      matches = children.select { |n| n.name == key && n.values == args }
      raise CardinalityError, "ambiguous block #{key}" if matches.size > 1
      if matches.empty?
        insert(([key]+values.map { |v| Encoding.argument(v) }).join(" ")+" {\n#{indent}}")
      elsif !matches.first.block?
        raise CardinalityError, "#{key} is not a block"
      end
      child = Scope.new(@editor,@path+[[key,args]])
      child.instance_eval(&body) if body
      self
    end

    private

    def document = @editor.document
    def parent
      current = nil
      @path.each do |name,args|
        collection = current ? current.children : document.nodes
        matches = collection.select { |n| n.name == name && n.values == args && n.block? }
        raise CardinalityError, "expected one block #{name}, got #{matches.size}" unless matches.size == 1
        current = matches.first
      end
      current
    end
    def children = parent&.children || document.nodes
    def indent = "    " * @path.size
    def replace(start,finish,text) = @editor.publish(document.replace(start,finish,text))

    def insert(text)
      if (node = parent)
        offset = node.closing.start
        line_start = (document.source.rindex("\n",offset-1) || -1)+1
        prefix = document.source.byteslice(line_start...offset)
        if /\A[ \t]*\z/n.match?(prefix)
          replace(line_start,line_start,indent+text+"\n")
        else
          replace(offset,offset,"\n"+indent+text+"\n"+("    "*(@path.size-1)))
        end
      else
        offset = document.source.bytesize
        prefix = offset.zero? || document.source.end_with?("\n") ? "" : "\n"
        replace(offset,offset,prefix+text+"\n")
      end
    end
  end
end
