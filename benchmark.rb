# frozen_string_literal: true

require_relative 'lib/latency_benchmark'

if $PROGRAM_NAME == __FILE__
  $stdout.set_encoding(Encoding::UTF_8)
  $stderr.set_encoding(Encoding::UTF_8)

  begin
    samples = case ARGV
              when [] then LatencyBenchmark::SAMPLE_COUNT
              when ['--smoke'] then 1
              else
                warn 'Kullanım: ruby benchmark.rb [--smoke]'
                exit 2
              end
    record = LatencyBenchmark.new.run(samples: samples)
    puts LatencyBenchmark.summary(record)
    puts 'Ölçüm, ağ ve yanıt doğrulaması dahil uçtan uca süredir.'
    puts "Ölçümler #{File.basename(LatencyBenchmark::OUTPUT_PATH)} dosyasına kaydedildi."
  rescue OpenRouter::Error, SystemCallError => error
    warn "Benchmark tamamlanamadı. #{error.message}"
    exit 1
  end
end
