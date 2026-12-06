# frozen_string_literal: true

require_relative 'decision_client'
require_relative 'triz_matrix'
require_relative 'scorecard'
require_relative 'latency_benchmark'

class Game
  class RoundStopped < StandardError; end

  SCENARIOS_PATH = File.expand_path('../data/scenarios.json', __dir__)
  IMPACT_QUESTION = 'Seçilen hedef iyileştirilirken hangi özellik en çok zarar görebilir?'
  SOLUTION_QUESTION = 'Seçilen hedefi iyileştirirken bu olumsuz etkiyi en iyi hangi çözüm sınırlar?'

  def initialize(input: $stdin, output: $stdout, client: nil)
    @input = input
    @output = output
    @client = client
    @color = output.tty? && ENV['TERM'] != 'dumb' && !ENV.key?('NO_COLOR')
    @scenarios = JSON.parse(File.read(SCENARIOS_PATH, encoding: 'UTF-8'))
  end

  def run
    @output.puts heading('PRODUCTION PANIC · ENGINEER vs SYSTEM 1')
    @output.puts 'Every solution creates a new problem.'
    @output.puts "Ücretsiz karar modeli: #{DecisionClient::MODEL}"

    catch(:quit) do
      loop do
        state = select_scenario
        @client ||= DecisionClient.new
        play_round(state)
      end
    end
    @output.puts 'Oyun kapandı.'
    0
  rescue OpenRouter::Error => error
    @output.puts error.message
    1
  rescue Interrupt
    @output.puts "\nOyun kapandı."
    130
  end

  private

  def select_scenario
    labels = @scenarios.map { |scenario| scenario.fetch('title') }
    index = menu('Senaryonu seç', labels + ['Kendi problemini yaz'])
    if index == @scenarios.size
      return { intent: read_intent, context: 'Kullanıcının serbest niyeti.' }
    end

    scenario = @scenarios.fetch(index)
    state = { intent: scenario.fetch('intent'), context: scenario.fetch('context') }
    @output.puts "\nBağlam: #{state.fetch(:context)}", "Niyet: #{state.fetch(:intent)}"
    state
  end

  def read_intent
    loop do
      @output.print 'Niyetin (çıkış için 0): '
      intent = read_line
      return intent unless intent.empty?

      @output.puts 'Geçerli, boş olmayan bir niyet gir.'
    end
  end

  def play_round(state)
    problem = stage('01 / Problem', state, DecisionClient::PROBLEM_QUESTION, TrizMatrix::PROBLEMS)
    problem_id = problem.user_choice
    state = state.merge(problem: problem.criteria.fetch(problem_id))
    impact = stage('02 / Çelişki', state, IMPACT_QUESTION, TrizMatrix.impacts_for(problem_id))
    criteria = TrizMatrix.solutions_for(problem_id, impact.user_choice)
    raise RoundStopped, 'Bu çelişki için matriste desteklenen çözüm yok.' if criteria.size == 1

    state = state.merge(negative_impact: impact.criteria.fetch(impact.user_choice))
    solution = stage('03 / TRIZ çözümü', state, SOLUTION_QUESTION, criteria)
    report([problem, impact, solution])
  rescue RoundStopped, OpenRouter::Error => error
    @output.puts "\nTur puansız kapandı. #{error.message}"
  end

  def stage(label, state, question, criteria)
    worker = Thread.new do
      Thread.current.report_on_exception = false
      @client.decide(state: state, question: question, criteria: criteria)
    rescue OpenRouter::Error => error
      error
    end

    @output.puts "\n#{question}"
    index = menu(label, criteria.values)
    user_choice = criteria.keys.fetch(index)
    raise RoundStopped, 'Uygun seçenek bulunamadı.' if user_choice == TrizMatrix::NONE

    @output.puts 'Model yanıtı bekleniyor…' if worker.alive?
    decision = worker.value
    raise decision if decision.is_a?(OpenRouter::Error)

    if decision.probabilities.fetch(TrizMatrix::NONE) == decision.probabilities.values.max
      raise RoundStopped, 'Model uygun bir seçenek belirleyemedi.'
    end

    Scorecard::Stage.new(label, criteria, user_choice, decision)
  ensure
    if worker&.alive?
      worker.kill
      worker.join
    end
  end

  def menu(title, labels)
    @output.puts "\n#{heading(title)}"
    labels.each.with_index(1) { |label, number| @output.puts "[#{number}] #{label}" }
    @output.puts '[0] Çıkış'

    loop do
      @output.print 'Seçim: '
      choice = read_line
      return choice.to_i - 1 if choice.match?(/\A[1-9][0-9]*\z/) && choice.to_i <= labels.size

      @output.puts "1–#{labels.size} arasında bir seçim veya 0 gir."
    end
  end

  def read_line
    raw_line = @input.gets
    throw :quit if raw_line.nil?
    return '' unless raw_line.valid_encoding?

    line = raw_line.strip
    throw :quit if line == '0'
    line
  end

  def report(stages)
    card = Scorecard.new(stages)
    @output.puts "\n#{heading('INCIDENT REPORT')}"
    @output.puts "Model: #{stages.map { |stage| stage.decision.model }.uniq.join(', ')}"

    stages.each do |stage|
      @output.puts "\n#{heading(stage.label)}"
      @output.puts format('Sen: %s (%s)', short_name(stage.criteria.fetch(stage.user_choice)), percent(stage.probability))
      stage.ranked.first(2).each.with_index(1) do |id, rank|
        @output.puts format('Model %d: %s (%s)', rank, short_name(stage.criteria.fetch(id)),
                            percent(stage.decision.probabilities.fetch(id)))
      end
      @output.puts format('Ceza %.2f | Puan %.2f/10 | API %.1f ms', stage.penalty, stage.score, stage.decision.latency_ms)
    end

    solution = TrizMatrix::SOLUTIONS.fetch(stages.last.user_choice)
    @output.puts "\n#{heading('Modelle Karar Uyum Puanı')}"
    @output.puts format('%.2f/30 | Toplam ceza %.2f | %s', card.score, card.penalty, card.title)
    @output.puts format('Decision API: toplam %.1f ms | ortalama %.1f ms', card.latency_ms, card.average_latency_ms)
    @output.puts LatencyBenchmark.saved_summary
    @output.puts "TRIZ: #{solution.principle}", "Yeni risk: #{solution.risk}"
    @output.puts 'Bu puan, seçilen modelin kararlarıyla uyumu gösterir. Model yanılabilir.'
  end

  def short_name(description)
    description.split(' — ', 2).first
  end

  def percent(probability)
    format('%%%.2f', probability * 100)
  end

  def heading(text)
    @color ? "\e[1;36m#{text}\e[0m" : text
  end
end
