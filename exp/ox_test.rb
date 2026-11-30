# test/load_ractor_test.rb with knobs, run by test-unit the same way:
#   NAMES  new: new attribute names every time, as in the test
#          fixed: the same names every time
#   KEYS   sym: Symbol keys, as in the test
#          str: symbolize_keys: false, so no Symbol is made
$LOAD_PATH << File.join(File.dirname(__FILE__), '../lib')

require 'test/unit'
require 'ox'

class OxRactorKnobTest < ::Test::Unit::TestCase
  def test_load_in_ractors
    experimental = Warning[:experimental]
    Warning[:experimental] = false
    fixed = ENV['NAMES'] == 'fixed'
    sym = ENV.fetch('KEYS', 'sym') == 'sym'
    ractors = Array.new(4) do |k|
      Ractor.new(k, fixed, sym) do |id, fixed_names, sym_keys|
        20_000.times.count do |i|
          a = fixed_names ? 'a' : "a#{id}_#{i}"
          d = fixed_names ? 'd' : "d#{i}"
          e = Ox.load(%(<e #{a}="x" b="y"><c #{d}="z"/></e>), mode: :generic, symbolize_keys: sym_keys)
          e.attributes == (sym_keys ? { a.to_sym => 'x', b: 'y' } : { a => 'x', 'b' => 'y' })
        end
      end
    end
    counts = Thread.new { ractors.map { |r| r.respond_to?(:value) ? r.value : r.take } }
    loops = 0
    until counts.join(0)
      1000.times { Array.new(100) { +'x' * 10 } }
      loops += 1
      GC.start if (loops % 20).zero?
    end
    assert_equal([20_000] * 4, counts.value)
  ensure
    Warning[:experimental] = experimental unless experimental.nil?
  end
end
