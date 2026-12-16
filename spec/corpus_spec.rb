require "nast"
RSpec.describe "nginx corpus" do
  Dir.glob(File.join(__dir__,"fixtures","*.conf")).sort.each do |file|
    it "reconstructs #{File.basename(file)} from independent token spans" do
      source = File.binread(file)
      doc = NAST.parse(source)
      expect(doc.tokens.map(&:raw).join).to eq(source)
      expect(doc.tokens.map { |t| source.byteslice(t.start...t.finish) }.join).to eq(source)
      expect(doc.tokens.first.start).to eq(0)
      expect(doc.tokens.last.finish).to eq(source.bytesize)
    end
  end
end
