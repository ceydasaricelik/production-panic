# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/web_round'

class WebRoundTest < Minitest::Test
  class FakeClient
    attr_reader :calls

    def initialize(preferred: nil, failure: nil)
      @preferred = preferred
      @failure = failure
      @calls = Queue.new
    end

    def decide(state:, question:, criteria:)
      @calls << [state, question, criteria]
      raise @failure if @failure

      choice = @preferred || criteria.keys.first
      probabilities = criteria.to_h { |id, _| [id, id == choice ? 1.0 : 0.0] }
      DecisionClient::Decision.new('offline/web-test', choice, probabilities, 25)
    end
  end

  SCENARIO = { 'title' => 'Offline', 'intent' => 'Düşük gecikme', 'context' => 'CPU %35' }.freeze

  def test_each_request_starts_before_selection_and_results_are_private_until_report
    client = FakeClient.new
    round = WebRound.new(scenario: SCENARIO, client: client)
    screen = round.current_step
    choices = %w[performance resources caching]

    choices.each_with_index do |choice, index|
      state, _question, criteria = Timeout.timeout(2) { client.calls.pop }
      assert_equal index, screen.fetch(:step)
      assert_equal criteria, screen.fetch(:options).to_h { |option| option.values_at(:id, :description) }
      assert_equal [%i[intent context], %i[intent context problem], %i[intent context problem negative_impact]][index],
                   state.keys
      refute_match(/probability|offline\/web-test|latency_ms/, JSON.generate(screen))
      screen = round.choose(index, choice)
    end

    assert_equal 'report', screen.fetch(:status)
    result = screen.fetch(:report)
    assert_equal 30, result.fetch(:score)
    assert_equal 75, result.fetch(:latency_ms)
    assert_equal choices, result.fetch(:stages).map { |stage| stage.fetch(:user_choice) }
    assert_equal ['offline/web-test'], result.fetch(:models)
    assert_match(/Benchmark/, result.fetch(:benchmark))
  end

  def test_repeated_and_invalid_choices_do_not_start_another_request
    client = FakeClient.new
    round = WebRound.new(scenario: SCENARIO, client: client)
    Timeout.timeout(2) { client.calls.pop }
    assert_raises(WebRound::InvalidChoice) { round.choose(0, 'injected') }
    assert_raises(WebRound::InvalidChoice) { round.choose(0.0, 'performance') }
    assert_equal 'decision', round.choose(0, 'performance').fetch(:status)
    assert_raises(WebRound::Conflict) { round.choose(0, 'reliability') }
    Timeout.timeout(2) { client.calls.pop }
    assert client.calls.empty?
    assert_equal 'stopped', round.choose(1, 'other').fetch(:status)
  end

  def test_model_other_and_api_error_stop_without_a_report
    [
      FakeClient.new(preferred: 'other'),
      FakeClient.new(failure: OpenRouter::Error.new('Zaman aşımı'))
    ].each do |client|
      round = WebRound.new(scenario: SCENARIO, client: client)
      result = round.choose(0, 'performance')
      assert_equal 'stopped', result.fetch(:status)
      refute result.key?(:report)
    end
  end
end
