# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/adaptive/simulator'

class AdaptiveTest < Minitest::Test
  class FakeDecision
    attr_reader :states

    def initialize(choice: 'bored', confidence: 0.94, probabilities: nil)
      @choice = choice
      @confidence = confidence
      @probabilities = probabilities
      @states = []
    end

    def decide(state:, question:, criteria:)
      @states << state
      distribution = @probabilities || criteria.to_h do |id, _|
        [id, id == @choice ? @confidence : (1 - @confidence) / 3]
      end
      DecisionClient::Decision.new('offline/player', @choice, distribution, 42.0)
    end
  end

  def evaluate(choice, level, **options)
    fake = FakeDecision.new(choice: choice, **options)
    CyberPanic::DifficultyController.new(client: fake).evaluate(level: level)
  end

  def test_closed_choice_movement_and_limits
    assert_equal 4, evaluate('bored', 3).fetch(:after)
    assert_equal 3, evaluate('flow', 3).fetch(:after)
    assert_equal 2, evaluate('overwhelmed', 3).fetch(:after)
    assert_equal 5, evaluate('bored', 5).fetch(:after)
    assert_equal 1, evaluate('overwhelmed', 1).fetch(:after)
    assert_equal 'other', evaluate('other', 3).fetch(:status)
    assert_equal 3, evaluate('other', 3).fetch(:after)
    assert_equal 'uncertain', evaluate('bored', 3, confidence: 0.55).fetch(:status)
    assert_equal 'error', evaluate('bored', 3, probabilities: { 'bored' => 1 }).fetch(:status)
  end

  def test_api_error_keeps_level
    fake = Object.new
    fake.define_singleton_method(:decide) { |**| raise OpenRouter::Error, 'timeout' }
    decision = CyberPanic::DifficultyController.new(client: fake).evaluate(level: 3)
    assert_equal ['error', 3, 3], decision.values_at(:status, :before, :after)
  end

  def test_seeded_challenges_have_real_parameters
    generator = CyberPanic::Challenges.new(99)
    assert_equal generator.build(1, 3), CyberPanic::Challenges.new(99).build(1, 3)
    CyberPanic::LEVELS.each do |id, settings|
      pattern = generator.build(1, id)
      code = generator.build(2, id)
      assert_equal settings.fetch('pattern_length'), pattern.prompt.split.length - 1
      assert_equal settings.fetch('code_length'), code.answer.length
      assert_equal settings.fetch('seconds'), pattern.seconds
      assert_equal settings.fetch('seconds'), code.seconds
      previous = pattern.prompt.split[-2]
      expected = (65 + (previous[0].ord - 65 + (id >= 4 ? 2 : 1)) % 26).chr
      expected += ((previous[1].to_i + (id >= 3 ? 2 : 1)) % 10).to_s
      assert_equal expected, pattern.answer
    end
  end

  def test_feedback_changes_the_next_task_and_stops_after_six
    fake = FakeDecision.new
    game = CyberPanic::Game.new(seed: 99, controller: CyberPanic::DifficultyController.new(client: fake))
    2.times { game.answer(game.task.answer, seconds: 2) }

    assert_equal 4, game.level
    assert_equal 8, game.task.seconds
    assert_equal 6, game.task.prompt.split.length - 1
    assert_equal 3, fake.states.first.fetch(:level)
    assert_equal [0.2, 0.2], fake.states.first.fetch(:normalized_seconds)
    assert_equal 2, fake.states.first.fetch(:consecutive_correct)

    4.times { game.answer(game.task.answer, seconds: 2) }
    assert_equal [2, 4], game.decisions.map { |decision| decision.fetch(:task) }
    assert_equal({ before: 3, after: 4 }, fake.states.last.fetch(:previous_change))
    assert_equal 'completed', game.status
    assert_equal 600, game.xp
  end

  def test_late_wrong_and_voluntary_exit_are_distinct
    game = CyberPanic::Game.new(seed: 99)
    assert_equal 'late', game.answer(game.task.answer, seconds: 11).fetch(:outcome)
    assert_equal 'wrong', game.answer('incorrect', seconds: 1).fetch(:outcome)
    assert_equal 1, game.lives
    game.quit
    assert_equal 'abandoned', game.status
    assert_equal 0, game.xp
    assert_nil CyberPanic::Game.new.report.fetch(:average_seconds)
  end

  def test_simulator_pairs_inputs_and_uses_correct_denominators
    simulator = CyberPanic::Simulator.new(controller: CyberPanic::DifficultyController.new(client: FakeDecision.new))
    runs = simulator.run
    summary = CyberPanic::Simulator.aggregate(runs)

    assert_equal 15, runs.size
    assert runs.group_by { |run| run.fetch(:seed) }.values.all? { |group| group.size == 3 }
    assert_equal [3], runs.select { |run| run.fetch(:condition) == :medium }
                          .flat_map { |run| run.fetch(:attempts).map { |attempt| attempt.fetch(:level) } }.uniq
    assert_operator summary.fetch(:adaptive).fetch(:changes), :>, 0
    assert_equal 48.0, summary.fetch(:medium).fetch(:challenge_pct)
    assert_equal 20.0, summary.fetch(:medium).fetch(:dropout_pct)
    assert_equal 1, summary.fetch(:medium).fetch(:failed)
    empty = CyberPanic::Simulator.aggregate([]).fetch(:medium)
    assert_nil empty.fetch(:challenge_pct)
    assert_nil empty.fetch(:dropout_pct)
    assert_nil empty.fetch(:decision_ms)
    incomplete = CyberPanic::Simulator.aggregate([runs.first.merge(valid: false)]).fetch(:medium)
    assert_equal 0, incomplete.fetch(:runs)
    assert_equal 1, incomplete.fetch(:incomplete_runs)
  end
end
