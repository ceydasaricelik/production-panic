# frozen_string_literal: true

require 'tempfile'
require 'time'
require_relative 'decision_client'
require_relative 'triz_matrix'

class LatencyBenchmark
  CHAT_MODEL = 'baidu/ernie-5.5-flash-preview:free'
  CHAT_PATH = '/api/v1/chat/completions'
  OUTPUT_PATH = File.expand_path('../benchmark_results.json', __dir__)
  HISTORICAL_PATH = File.expand_path('../data/benchmark_history.json', __dir__)
  SCENARIOS_PATH = File.expand_path('../data/scenarios.json', __dir__)
  SAMPLE_COUNT = 3

  def initialize(api: OpenRouter.new, path: OUTPUT_PATH)
    @api = api
    @client = DecisionClient.new(api: api)
    @path = path
  end

  def run(samples: SAMPLE_COUNT)
    unless samples.is_a?(Integer) && samples.between?(1, SAMPLE_COUNT)
      raise ArgumentError, 'Örnek sayısı 1–3 arasında olmalı.'
    end

    scenario = JSON.parse(File.read(SCENARIOS_PATH, encoding: 'UTF-8')).first
    state = scenario.slice('intent', 'context')
    question = DecisionClient::PROBLEM_QUESTION
    criteria = TrizMatrix::PROBLEMS
    decision = []
    chat = []

    samples.times do
      result = @client.decide(state: state, question: question, criteria: criteria)
      decision << { 'model' => result.model, 'ms' => result.latency_ms }
      chat << chat_sample(state, question, criteria)
    end

    record = {
      'measured_at' => Time.now.utc.iso8601, 'scenario' => scenario.fetch('title'),
      'decision' => decision, 'chat' => chat
    }
    Tempfile.create(['.benchmark-', '.json'], File.dirname(@path)) do |file|
      file.write(JSON.pretty_generate(record) + "\n")
      file.close
      File.rename(file.path, @path)
    end
    record
  end

  def self.saved_summary(path = OUTPUT_PATH, historical_path: HISTORICAL_PATH)
    local = read_summary(path)
    return local if local

    historical = read_summary(historical_path)
    return "Geçmiş ölçüm | #{historical}" if historical

    'Kayıtlı benchmark yok. Ölçmek için ruby benchmark.rb çalıştır.'
  end

  def self.read_summary(path)
    summary(JSON.parse(File.read(path, encoding: 'UTF-8')))
  rescue SystemCallError, JSON::ParserError, ArgumentError, KeyError, TypeError
    nil
  end
  private_class_method :read_summary

  def self.summary(record)
    raise ArgumentError, 'Geçersiz benchmark kaydı.' unless record.is_a?(Hash)

    date = Time.iso8601(record.fetch('measured_at')).utc.iso8601
    decision = describe('Decision', record.fetch('decision'))
    chat = describe('Generative LLM', record.fetch('chat'))
    "Benchmark #{date} | #{decision} | #{chat}"
  end

  def self.describe(label, samples)
    unless samples.is_a?(Array) && samples.size.between?(1, SAMPLE_COUNT) &&
           samples.all? { |sample| sample.is_a?(Hash) }
      raise ArgumentError, 'Geçersiz benchmark örnekleri.'
    end

    models = samples.map { |sample| sample.fetch('model') }.uniq
    times = samples.map { |sample| sample.fetch('ms') }
    unless models.all? { |model| model.is_a?(String) && model.match?(/\A[a-zA-Z0-9_.:~\/-]+\z/) } &&
           times.all? { |ms| ms.is_a?(Numeric) && ms.finite? && ms >= 0 }
      raise ArgumentError, 'Geçersiz benchmark kaydı.'
    end

    format('%s %s: ort. %.1f ms (n=%d)', label, models.join(', '), times.sum.fdiv(times.size), times.size)
  end
  private_class_method :describe

  private

  def chat_sample(state, question, criteria)
    task = JSON.generate(state: state, question: question, criteria: criteria)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    response = @api.post(CHAT_PATH, {
      model: CHAT_MODEL,
      messages: [{ role: 'user', content: "#{task}\n#{DecisionClient::OTHER_INSTRUCTION} Seçenek kimliğini ve tek cümlelik gerekçeni yaz." }],
      reasoning: { enabled: false }, max_tokens: 80, stream: false,
      provider: OpenRouter::FREE_ROUTING
    })
    model = response.fetch('model')
    text = response.dig('choices', 0, 'message', 'content')
    unless model.is_a?(String) && model.match?(/\A[a-zA-Z0-9_.:~\/-]+\z/) && text.is_a?(String) && !text.strip.empty?
      raise OpenRouter::Error, 'Generative LLM geçerli metin döndürmedi.'
    end

    { 'model' => model, 'ms' => (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000 }
  rescue KeyError, TypeError
    raise OpenRouter::Error, 'Generative LLM yanıt şeması geçersiz.'
  end
end
