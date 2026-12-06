# frozen_string_literal: true

require 'securerandom'
require_relative 'game'

class WebRound
  class InvalidChoice < StandardError; end
  class Conflict < StandardError; end

  STEPS = [
    ['Problem', DecisionClient::PROBLEM_QUESTION].freeze,
    ['Çelişki', Game::IMPACT_QUESTION].freeze,
    ['TRIZ çözümü', Game::SOLUTION_QUESTION].freeze
  ].freeze

  attr_reader :id, :created_at

  def initialize(scenario:, client:)
    @id = SecureRandom.hex(16)
    @created_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    @scenario = scenario
    @client = client
    @mutex = Mutex.new
    @stages = []
    @state = { intent: scenario.fetch('intent'), context: scenario.fetch('context') }
    @criteria = TrizMatrix::PROBLEMS
    start_decision
  end

  def current_step
    label, question = STEPS.fetch(@stages.size)
    {
      status: 'decision', id: id, step: @stages.size, label: label, question: question,
      incident: @scenario, options: @criteria.map { |option, description| { id: option, description: description } }
    }
  end

  def choose(step, choice)
    raise Conflict, 'Bu seçim işleniyor.' unless @mutex.try_lock

    begin
      raise InvalidChoice, 'Geçerli bir aşama seç.' unless step.is_a?(Integer)
      raise Conflict, 'Bu aşama artık açık değil.' if @closed || step != @stages.size
      raise InvalidChoice, 'Menüden geçerli bir seçenek seç.' unless @criteria.key?(choice)
      return stop('Uygun seçenek bulunamadı.') if choice == TrizMatrix::NONE

      decision = @worker.value
      return stop(decision.message) if decision.is_a?(OpenRouter::Error)

      if decision.probabilities.fetch(TrizMatrix::NONE) == decision.probabilities.values.max
        return stop('Model uygun bir seçenek belirleyemedi.')
      end

      @stages << Scorecard::Stage.new(STEPS.fetch(step).first, @criteria, choice, decision)
      advance(choice)
    ensure
      @mutex.unlock
    end
  end

  private

  def start_decision
    question = STEPS.fetch(@stages.size).last
    @worker = Thread.new(@state, question, @criteria) do |state, prompt, criteria|
      Thread.current.report_on_exception = false
      @client.decide(state: state, question: prompt, criteria: criteria)
    rescue OpenRouter::Error => error
      error
    end
  end

  def advance(choice)
    case @stages.size
    when 1
      @problem = choice
      @state = @state.merge(problem: @criteria.fetch(choice))
      @criteria = TrizMatrix.impacts_for(choice)
    when 2
      @state = @state.merge(negative_impact: @criteria.fetch(choice))
      @criteria = TrizMatrix.solutions_for(@problem, choice)
      return stop('Bu çelişki için matriste desteklenen çözüm yok.') if @criteria.size == 1
    else
      @closed = true
      return { status: 'report', report: report(choice) }
    end

    start_decision
    current_step
  end

  def stop(message)
    @closed = true
    if @worker.alive?
      @worker.kill
      @worker.join
    end
    { status: 'stopped', message: message }
  end

  def report(choice)
    card = Scorecard.new(@stages)
    solution = TrizMatrix::SOLUTIONS.fetch(choice)
    {
      incident: @scenario, models: @stages.map { |stage| stage.decision.model }.uniq,
      score: card.score, penalty: card.penalty, title: card.title,
      latency_ms: card.latency_ms, average_latency_ms: card.average_latency_ms,
      benchmark: LatencyBenchmark.saved_summary, principle: solution.principle, risk: solution.risk,
      stages: @stages.map { |stage| stage_report(stage) }
    }
  end

  def stage_report(stage)
    {
      label: stage.label, user_choice: stage.user_choice, score: stage.score,
      penalty: stage.penalty, latency_ms: stage.decision.latency_ms,
      options: stage.ranked.map do |id|
        { id: id, name: stage.criteria.fetch(id).split(' — ', 2).first,
          probability: stage.decision.probabilities.fetch(id) }
      end
    }
  end
end
