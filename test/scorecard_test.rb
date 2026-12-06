# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/scorecard'

class ScorecardTest < Minitest::Test
  Decision = Data.define(:probabilities, :latency_ms)

  def stage(choice, probabilities = { 'caching' => 0.8, 'parallelism' => 0.15, 'other' => 0.05 })
    Scorecard::Stage.new('Çözüm', probabilities, choice, Decision.new(probabilities, 235))
  end

  def test_best_choice_has_no_penalty
    assert_equal 0, stage('caching').penalty
    assert_equal 10, stage('caching').score
  end

  def test_penalty_and_rank
    result = stage('parallelism')
    assert_in_delta 6.5, result.penalty
    assert_in_delta 3.5, result.score
    assert_equal %w[caching parallelism], result.ranked.first(2)
  end

  def test_ties_and_invalid_choice
    result = stage('b', { 'b' => 0.5, 'a' => 0.5 })
    assert_equal 0, result.penalty
    assert_equal %w[a b], result.ranked
    assert_raises(KeyError) { stage('missing').score }
  end

  def test_total_bounds_and_latency
    probabilities = { 'a' => 1.0, 'b' => 0.0 }
    minimum = Scorecard.new([stage('b', probabilities)] * 3)
    maximum = Scorecard.new([stage('a', probabilities)] * 3)
    assert_equal 0, minimum.score
    assert_equal 30, maximum.score
    assert_equal 30, minimum.penalty
    assert_equal 705, maximum.latency_ms
    assert_equal 235, maximum.average_latency_ms
  end

  def test_titles_at_and_below_each_threshold
    expected = {
      30 => 'Incident Commander', 27 => 'Incident Commander', 26.99 => 'Senior SRE',
      23 => 'Senior SRE', 22.99 => 'System Engineer', 18 => 'System Engineer',
      17.99 => 'Junior Engineer', 12 => 'Junior Engineer', 11.99 => 'Debugging Intern'
    }
    stage_type = Data.define(:score)
    expected.each { |score, title| assert_equal title, Scorecard.new([stage_type.new(score)]).title }
  end
end
