# ox を使わずに test/load_ractor_test.rb と同じ形を作る。
# Ractor の中: Ox.load(generic) と同じく、オブジェクトを作って ivar を付け、
#   新しい名前の Symbol (動的 Symbol) をキーにした Hash と文字列を作る。
# メイン: 同じ割り当てのループと、20 周ごとの GC.start。
# 引数 KEEP=1 なら、Ractor ごとに作った Symbol を配列に残す (ox のキャッシュが
#   Symbol を mark して残すのに近づける)。

Warning[:experimental] = false
keep = ENV['KEEP'] == '1'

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

ractors = Array.new(4) do |k|
  Ractor.new(k, keep) do |id, keep_syms|
    kept = []
    20_000.times.count do |i|
      a = "a#{id}_#{i}".to_sym
      d = "d#{i}".to_sym
      kept << a << d if keep_syms
      e = Elem.new(+'e', { a => +'x', b: +'y' })
      e.add(Elem.new(+'c', { d => +'z' }))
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
if counts.value == [20_000] * 4
  puts "loops=#{loops} keep=#{keep} gc=#{GC.stat.slice(:count, :major_gc_count, :minor_gc_count)}"
  puts '1 tests, 1 assertions, 0 failures, 0 errors'
else
  puts "BAD counts=#{counts.value.inspect}"
  exit 1
end
