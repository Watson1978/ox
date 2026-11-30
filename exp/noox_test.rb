# test/load_ractor_test.rb with Ox.load replaced by the plain Ruby shape of
# exp/noox.rb, run by test-unit the same way.
require 'test/unit'

class Elem
  attr_reader :value, :attributes, :nodes

  def initialize(value, attributes)
    @value = value
    @attributes = attributes
  end

  def add(node)
    (@nodes ||= []) << node
  end
end

class NooxRactorTest < ::Test::Unit::TestCase
  def test_new_symbols_in_ractors
    experimental = Warning[:experimental]
    Warning[:experimental] = false
    ractors = Array.new(4) do |k|
      Ractor.new(k) do |id|
        20_000.times.count do |i|
          e = Elem.new(+'e', { "a#{id}_#{i}".to_sym => +'x', b: +'y' })
          e.add(Elem.new(+'c', { "d#{i}".to_sym => +'z' }))
          e.attributes == { "a#{id}_#{i}": 'x', b: 'y' }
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
