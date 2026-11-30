# The shape of test/load_ractor_test.rb without test-unit, with knobs:
#   RACTORS  number of Ractors (4, as in the test)
#   MAIN     alloc: the test's allocation loop in the main Ractor
#            none: the main Ractor only waits
#   AT_EXIT  1: run it all from an at_exit block, as test-unit runs tests
#   REQUIRE_TU  1: load test-unit but run no test with it
$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))
require 'ox'

if ENV['REQUIRE_TU'] == '1'
  require 'test/unit'
  Test::Unit::AutoRunner.need_auto_run = false
end

def run
  Warning[:experimental] = false
  n = Integer(ENV.fetch('RACTORS', '4'))
  main = ENV.fetch('MAIN', 'alloc')

  ractors = Array.new(n) do |k|
    Ractor.new(k) do |id|
      20_000.times.count do |i|
        e = Ox.load(%(<e a#{id}_#{i}="x" b="y"><c d#{i}="z"/></e>), mode: :generic)
        e.attributes == { "a#{id}_#{i}": 'x', b: 'y' }
      end
    end
  end
  counts = Thread.new { ractors.map { |r| r.respond_to?(:value) ? r.value : r.take } }
  loops = 0
  if main == 'alloc'
    until counts.join(0)
      1000.times { Array.new(100) { +'x' * 10 } }
      loops += 1
      GC.start if (loops % 20).zero?
    end
  end
  if counts.value == [20_000] * n
    puts "loops=#{loops} gc=#{GC.stat.slice(:count, :major_gc_count, :minor_gc_count)}"
    puts '1 tests, 1 assertions, 0 failures, 0 errors'
  else
    puts "BAD counts=#{counts.value.inspect}"
    exit 1
  end
end

if ENV['AT_EXIT'] == '1'
  at_exit { run }
else
  run
end
