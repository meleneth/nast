require "nast"

RSpec.describe NAST do
  it "round trips bytes, CRLF, unknown directives and nested blocks" do
    source = "# café\r\nhttp {\r\n\tserver { # comment\r\n\tlisten 12355;\r\n\tunknown 'a b' \"a;b#c{}\";\r\n\t}\r\n}\r\n".b
    doc = NAST.parse(source)
    expect(doc.to_source).to eq(source)
    expect(doc.tokens.map(&:raw).join).to eq(source)
    expect(doc.tokens.each_cons(2).all? { |a,b| a.finish == b.start }).to be true
    expect(doc.one(:http).one(:server).one(:unknown).values).to eq(["a b","a;b#c{}"])
  end

  it "quotes regex quantifiers and preserves the decoded regex" do
    regex = '^/application-[a-f0-9]{64}\.json$'
    doc = NAST.build do
      server do
        directive :listen,12355
        location regex: regex do
          directive :expires,"1y"
          directive :try_files,"$uri","=404"
        end
      end
    end
    expect(doc.to_source).to include('location ~ "^/application-[a-f0-9]{64}')
    expect(doc.one(:server).one(:location).values).to eq(["~",regex])
    expect(NAST.parse(doc.to_source).to_source).to eq(doc.to_source)
  end

  it "edits only the changed token, preserving whitespace and comments" do
    source = "server {\n  listen  12355; # keep\n  root /html;\n}\n"
    doc = NAST.parse(source)
    edited = doc.edit { server { directive :listen,12356 } }
    expect(edited.to_source).to eq(source.sub("12355","12356"))
    expect(doc.to_source).to eq(source)
    expect(edited.edit { server { directive :listen,12356 } }.to_source).to eq(edited.to_source)
  end

  it "uses one idempotent vocabulary for construction and editing" do
    recipe = proc { http { server { directive :listen,12355; directive :root,"/html" } } }
    doc = NAST.build(&recipe)
    expect(doc.edit(&recipe).to_source).to eq(doc.to_source)
  end

  it "keeps repeated directives explicit" do
    doc = NAST.build { server { append_directive :listen,80; append_directive :listen,443 } }
    expect(doc.one(:server).matching(:listen).size).to eq(2)
    expect { doc.edit { server { directive :listen,12355 } } }.to raise_error(NAST::CardinalityError)
  end

  it "rejects malformed structure and dangling quotes" do
    ["server {", "listen 80", "}", 'root "abc;'].each do |source|
      expect { NAST.parse(source) }.to raise_error(NAST::SyntaxError)
    end
  end
end
