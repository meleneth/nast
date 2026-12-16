# NAST

Lossless nginx configuration tooling. Byte-identical round trips are the
primary invariant. Immutable documents expose byte-addressed tokens, nested
nodes, original spelling and decoded argument values.

```ruby
require "nast"
source = File.binread("nginx.conf")
doc = NAST.parse(source)
raise "round trip failed" unless doc.tokens.map(&:raw).join == source
```

Build and edit share one vocabulary:

```ruby
doc = NAST.build do
  server do
    directive :listen, 12355
    location regex: '^/application-[a-f0-9]{64}\.json$' do
      directive :expires, "1y"
      directive :try_files, "$uri", "=404"
    end
  end
end
edited = doc.edit { server { directive :listen, 12356 } }
```

Singleton directive upserts insert zero matches, edit one, and reject
ambiguity. Block selectors match full argument lists. Explicit append is
additive. Equal-arity edits replace individual tokens. Arity changes reject
headers containing comments. Original documents are immutable.

The encoder quotes syntax-sensitive arguments, including regex quantifiers.
Unknown directives are accepted; invalid structural syntax is rejected.
This initial conservative lexer is not full nginx semantic validation;
includes, module grammars and broader corpus parity are outstanding.
Always run nginx -t in the target environment.

## Development

Ruby 4.0.10, Debian Trixie, container-first.

```sh
docker compose run --build --rm test
```

No GitHub Actions. The synthetic static-WASM regression fixture contains no
private application source.
