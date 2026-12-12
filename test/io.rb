require "tmpdir"
require "timeout"

streem, faults = ARGV.map { |path| File.expand_path(path) }
failures = []
Dir.mktmpdir do |dir|
  run = lambda do |name, bin, *args, expected: "", success: true, env: {}|
    settings = {"STRM_WORKER_MAX" => "1", "TEST_EINTR" => nil, "TEST_NO_MMAP" => nil}
    pid = Process.spawn(settings.merge(env), bin, *args, chdir: dir,
                        out: File.join(dir, "stdout"), err: File.join(dir, "stderr"))
    status = Timeout.timeout(5) { Process.wait2(pid).last }
    output = File.binread(File.join(dir, "stdout"))
    unless status.success? == success && output == expected
      failures << "#{name}: #{status}, stdout=#{output.inspect}"
    end
  rescue Timeout::Error
    Process.kill("KILL", pid)
    Process.wait(pid)
    failures << "#{name}: timed out"
  end

  input = File.join(dir, "input")
  output = File.join(dir, "output")
  File.write(input, "one\ntwo")
  run.call("unterminated line", faults, "-e", 'fread("input") | stdout', expected: "one\ntwo\n")
  File.write(input, "one\nunterminated")
  run.call("mmap fallback", faults, "-e", 'fread("input") | stdout',
           expected: "one\nunterminated\n", env: {"TEST_NO_MMAP" => "1"})
  File.write(input, "")
  run.call("empty file", faults, "-e", 'fread("input") | stdout')
  File.write(output, "old contents\n")
  run.call("overwrite", streem, "-e", '["new"] | fwrite("output")')
  failures << "stale output" unless File.binread(output) == "new\n"
  run.call("short write", faults, "-e", '["abcd", ""] | stdout', expected: "abcd\n\n")
  run.call("interrupted write", faults, "-e", '["x"] | stdout', expected: "x\n", env: {"TEST_EINTR" => "1"})
  run.call("missing source", streem, "-c", "missing.strm", success: false, expected: "Syntax NG\n")
end
abort failures.join("\n") unless failures.empty?
puts "I/O tests passed"
