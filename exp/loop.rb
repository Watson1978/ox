# usage: ruby exp/loop.rb <case> <count> <timeout seconds>
# Runs one case count times, each in its own process, and fails if any run
# failed. A failed run's output goes into a collapsed group in the log.
require 'rbconfig'
require 'tmpdir'

CASES = {
  'ox-test' => [{}, ['test/load_ractor_test.rb', '-v']],
  'noox' => [{ 'KEEP' => '0' }, ['exp/noox.rb']],
  'noox-keep' => [{ 'KEEP' => '1' }, ['exp/noox.rb']],
  'ox-script' => [{}, ['exp/ox_ractors.rb']],
  'ox-nomain' => [{ 'MAIN' => 'none' }, ['exp/ox_ractors.rb']],
  'ox-8' => [{ 'RACTORS' => '8' }, ['exp/ox_ractors.rb']],
  'ox-atexit' => [{ 'AT_EXIT' => '1' }, ['exp/ox_ractors.rb']],
  'noox-test' => [{}, ['exp/noox_test.rb', '-v']],
  'oxt' => [{}, ['exp/ox_test.rb', '-v']],
  'oxt-fixed' => [{ 'NAMES' => 'fixed' }, ['exp/ox_test.rb', '-v']],
  'oxt-strkeys' => [{ 'KEYS' => 'str' }, ['exp/ox_test.rb', '-v']],
  'ox-requiretu' => [{ 'REQUIRE_TU' => '1' }, ['exp/ox_ractors.rb']],
  # Without bundler, so test-unit is the one Ruby bundles.
  'ox-test-unbundled' => [{}, ['test/load_ractor_test.rb', '-v'], { unbundled: true }]
}.freeze

def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

name, count, tmo = ARGV
env, args, opts = CASES.fetch(name)
opts ||= {}
args = ['-r', File.expand_path('wer.rb', __dir__)] + args if ENV['WER'] == '1'
count = Integer(count)
tmo = Integer(tmo)
fails = []
times = []
log = File.join(Dir.tmpdir, "exp-#{name}.log")

count.times do |i|
  t0 = now
  spawn = -> { Process.spawn(env, RbConfig.ruby, *args, out: log, err: %i[child out]) }
  pid = opts[:unbundled] && defined?(Bundler) ? Bundler.with_unbundled_env(&spawn) : spawn.call
  status = nil
  timed_out = false
  loop do
    _, status = Process.wait2(pid, Process::WNOHANG)
    break if status

    if now - t0 > tmo
      timed_out = true
      Process.kill(:KILL, pid)
      _, status = Process.wait2(pid)
      break
    end
    sleep 0.1
  end
  elapsed = now - t0
  times << elapsed
  out = File.binread(log).scrub
  ok = !timed_out && status.success? && out.match?(/\b0 failures, 0 errors/)
  printf("%3d %s %s %.2fs%s\n", i, ok ? 'ok' : 'FAIL', status.inspect, elapsed, timed_out ? ' TIMEOUT' : '')
  next if ok

  fails << i
  printf("    status 0x%08X exitstatus=%p termsig=%p\n", status.to_i & 0xFFFFFFFF, status.exitstatus, status.termsig)
  puts "    dumps so far: #{Dir.glob(File.join(ENV['DUMP_DIR'], '*.dmp')).size}" if ENV['DUMP_DIR']
  puts "::group::run #{i} output"
  puts out
  puts '::endgroup::'
end

summary = format('%s (Ruby %s): %d failures of %d, runs %s, seconds min/avg/max %.2f/%.2f/%.2f',
                 name, RUBY_VERSION, fails.size, count, fails.inspect, times.min, times.sum / times.size, times.max)
puts summary
File.write(ENV['GITHUB_STEP_SUMMARY'], "#{summary}\n", mode: 'a') if ENV['GITHUB_STEP_SUMMARY']
exit(fails.empty? ? 0 : 1)
