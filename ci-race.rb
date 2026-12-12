# Investigation only: the race script of test_class_names_in_ractors, with
# SIGSEGV and SIGBUS put back to the default, so that macOS writes a crash
# report with the real fault address instead of Ruby aborting.
require "fiddle"
libc = Fiddle.dlopen(nil)
signal = Fiddle::Function.new(libc["signal"], [Fiddle::TYPE_INT, Fiddle::TYPE_VOIDP], Fiddle::TYPE_VOIDP)
signal.call(11, 0)
signal.call(10, 0)
$LOAD_PATH.unshift(*ARGV)
require 'ox'
Warning[:experimental] = false
module ClassCacheRactor; end
names = Array.new(60) do |r|
  Array.new(8) { |i| Array.new(12) { |k| "ClassCacheRactor::K#{r}X#{k}Y#{'a' * i}" } }
end
names.flatten.each { |n| ClassCacheRactor.const_set(n.split('::').last, Class.new) }
names = Ractor.make_shareable(names)
ractors = Array.new(8) do |i|
  Ractor.new(Ractor.current, i, names) do |main, id, all|
    wrong = []
    all.each do |round|
      at = Ractor.receive
      nil while Process.clock_gettime(Process::CLOCK_MONOTONIC) < at
      round[id].each do |n|
        got = Ox.load(%(<o c="#{n}"/>), mode: :object).class.name
        wrong << "#{n} gave #{got}" unless got == n
      end
      main.send(:done)
    end
    wrong
  end
end
names.size.times do
  at = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 0.002
  ractors.each { |r| r.send(at) }
  ractors.size.times { Ractor.receive }
end
wrong = ractors.flat_map { |r| r.respond_to?(:value) ? r.value : r.take }
names.flatten.each do |n|
  got = Ox.load(%(<o c="#{n}"/>), mode: :object).class.name
  wrong << "#{n} gave #{got} later" unless got == n
end
abort("#{wrong.size} wrong, first #{wrong.first}") unless wrong.empty?
