# frozen_string_literal: true

require_relative 'lib/adaptive/game'

module CyberPanic
  class Terminal
    RESULTS = File.join(__dir__, 'results', 'summary.json')
    LABELS = { 'correct' => 'Doğru ve zamanında', 'late' => 'Doğru fakat geç', 'wrong' => 'Yanlış',
               'completed' => 'Operasyon tamamlandı', 'failed' => 'Operasyon başarısız',
               'abandoned' => 'Operasyondan ayrıldın' }.freeze

    def initialize(input: $stdin, output: $stdout)
      @input = input
      @output = output
      @color = output.tty? && ENV['TERM'] != 'dumb' && !ENV.key?('NO_COLOR')
    end

    def run
      @output.puts title('CYBER PANIC / ADAPTIVE DIFFICULTY ENGINE')
      loop do
        @output.puts "\n[1] Adaptif oyun — Canlı System 1", '[2] Sabit zorluk — Karşılaştırma',
                     '[3] Deney sonuçları', '[0] Çıkış'
        case @input.gets&.strip
        when '1' then play(Game.new(controller: DifficultyController.new))
        when '2' then play(Game.new)
        when '3' then show_experiment
        when '0', nil then break
        else @output.puts 'Geçerli bir menü seçeneği gir.'
        end
      end
    end

    private

    def play(game)
      while game.status == 'active'
        task = game.task
        @output.puts "\n#{title(task.kind == 'pattern' ? 'THREAT PATTERN' : 'ACCESS CODE')} #{task.number}/#{Game::TOTAL}",
                     "Zorluk #{task.level}/5 · #{LEVELS.fetch(task.level).fetch('title')} | Can #{game.lives}/3 | XP #{game.xp}",
                     "Hedef: #{task.seconds} s | Çıkmak için /q", task.hint, task.prompt
        if task.kind == 'code'
          @output.flush
          sleep Game::REVEAL_SECONDS
          @output.print @color ? "\e[1A\e[2K" : "\n" * 16
        end
        @output.print 'Cevabın: '
        @output.flush
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        input = @input.gets
        if input.nil? || input.strip == '/q'
          game.quit
          break
        end

        seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
        before = game.decisions.size
        attempt = game.answer(input, seconds: seconds, on_feedback: -> { @output.puts 'System 1 verileri değerlendiriyor…' })
        @output.puts format('%s · Cevap süresi %.1f ms', LABELS.fetch(attempt.fetch(:outcome)), seconds * 1000)
        show_decision(game.decisions.last) if game.decisions.size > before
      end
      show_report(game.report)
    end

    def show_decision(decision)
      @output.puts title('SYSTEM 1 / DIFFICULTY ANALYSIS')
      if decision[:probabilities]
        decision.fetch(:probabilities).each do |id, probability|
          @output.puts format('%s: %.2f%%', name(id), probability * 100)
        end
        @output.puts format('API karar süresi: %.1f ms', decision.fetch(:latency_ms))
      end
      status = decision.fetch(:status)
      message = case status
                when 'applied' then "Model kararı: #{name(decision.fetch(:choice))}"
                when 'other' then 'Hiçbiri. Zorluk korunuyor.'
                when 'uncertain' then 'Düşük güven. Zorluk korunuyor.'
                else "Zorluk korunuyor. #{decision.fetch(:message)}"
                end
      @output.puts message, 'TRIZ #15 Dinamiklik + #23 Geri besleme',
                   "Seviye #{settings(decision.fetch(:before))} → #{settings(decision.fetch(:after))}"
    end

    def show_report(report)
      attempts = report.fetch(:attempts)
      @output.puts "\n#{title('OPERASYON KARNESİ')}", LABELS.fetch(report.fetch(:status)),
                   "Görev #{attempts.size}/#{Game::TOTAL} | XP #{report.fetch(:xp)} | Can #{report.fetch(:lives)}/3",
                   "Doğru #{attempts.count { |a| a[:outcome] == 'correct' }} | Yanlış #{attempts.count { |a| a[:outcome] == 'wrong' }} | Geç #{attempts.count { |a| a[:outcome] == 'late' }}",
                   "Zorluk #{report.fetch(:initial_level)} → #{report.fetch(:level)}"
      average = report.fetch(:average_seconds)
      @output.puts format('Ortalama cevap %.1f ms', average * 1000) if average
      decisions = report.fetch(:decisions)
      @output.puts "Hiçbiri: #{decisions.count { |d| d[:status] == 'other' }} | Düşük güven: #{decisions.count { |d| d[:status] == 'uncertain' }} | API hatası: #{decisions.count { |d| d[:status] == 'error' }}"
      decisions.each do |entry|
        @output.puts "\nGörev #{entry.fetch(:task)} sonrası"
        show_decision(entry)
      end
      show_experiment if File.file?(RESULTS)
    end

    def show_experiment
      result = JSON.parse(File.read(RESULTS, encoding: 'UTF-8'))
      @output.puts "\n#{title('SENTETİK OYUNCU DENEYİ')} · #{result.fetch('measured_at')}"
      labels = { 'medium' => 'Sabit orta', 'high' => 'Sabit zor', 'adaptive' => 'Adaptif' }
      result.fetch('summary').each do |condition, row|
        metrics = %w[challenge_pct dropout_pct completion_pct].map do |metric|
          value = row.fetch(metric)
          value ? format('%.1f%%', value) : '—'
        end
        @output.puts "#{labels.fetch(condition)} (n=#{row.fetch('runs')}): meydan okuma #{metrics[0]} | ayrılma #{metrics[1]} | tamamlama #{metrics[2]}"
      end
    rescue Errno::ENOENT
      @output.puts 'Deney kaydı henüz yok. ruby simulate.rb ile ölç.'
    end

    def settings(level)
      config = LEVELS.fetch(level)
      "#{level} [örüntü #{config.fetch('pattern_length')}, kod #{config.fetch('code_length')}, #{config.fetch('seconds')} s]"
    end

    def name(id)
      DifficultyController::OPTIONS.fetch(id).split('.').first
    end

    def title(text)
      @color ? "\e[1;36m#{text}\e[0m" : text
    end
  end
end

if $PROGRAM_NAME == __FILE__
  $stdin.set_encoding(Encoding::UTF_8)
  $stdout.set_encoding(Encoding::UTF_8)
  CyberPanic::Terminal.new.run
end
