# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/triz_matrix'
require 'json'

class TrizMatrixTest < Minitest::Test
  def test_problem_set_and_same_feature_filter
    assert_equal %w[performance cost_efficiency security development_speed reliability other], TrizMatrix::PROBLEMS.keys

    TrizMatrix::SAME_FEATURE.each do |problem, impact|
      refute_includes TrizMatrix.impacts_for(problem), impact
      assert_includes TrizMatrix.impacts_for(problem), 'other'
    end
  end

  def test_matrix_for_every_pair
    TrizMatrix::PROBLEMS.each_key do |problem|
      TrizMatrix::IMPACTS.each_key do |impact|
        ids = TrizMatrix.solutions_for(problem, impact).keys
        declared = TrizMatrix::MATRIX.fetch([problem, impact], [])
        assert_equal declared + ['other'], ids
        assert_equal ids.uniq, ids
        assert_empty ids - TrizMatrix::SOLUTIONS.keys
        assert_includes TrizMatrix.impacts_for(problem), impact unless declared.empty?
      end
    end
  end

  def test_primary_scenario_pairs
    scenarios = JSON.parse(File.read(File.join(__dir__, '../data/scenarios.json'), encoding: 'UTF-8'))
    expected = [
      %w[performance resources caching], %w[cost_efficiency performance autoscaling],
      %w[security usability adaptive_auth], %w[development_speed quality risk_based_review],
      %w[reliability cost circuit_breaker]
    ]
    assert_equal expected.size, scenarios.size

    scenarios.zip(expected).each do |scenario, (problem, impact, solution)|
      refute_empty scenario.fetch('intent')
      assert_includes TrizMatrix.solutions_for(problem, impact), solution
      assert_equal 4, TrizMatrix.solutions_for(problem, impact).size
    end
  end

  def test_unknown_pair_fails_closed
    assert_equal ['other'], TrizMatrix.solutions_for('unknown', 'quality').keys
  end
end
