# frozen_string_literal: true

require 'minitest/autorun'
require 'stringio'
require_relative '../lib/game'

class GameTest < Minitest::Test
  class FakeClient
    attr_reader :calls, :snapshots

    def initialize(output, choices)
      @output = output
      @choices = choices
      @calls = []
      @snapshots = []
    end

    def decide(state:, question:, criteria:)
      @calls << [state, question, criteria]
      @snapshots << @output.string.dup
      choice = @choices.shift || criteria.keys.first
      raise choice if choice.is_a?(Exception)

      probabilities = criteria.to_h { |id, _| [id, id == choice ? 1.0 : 0.0] }
      DecisionClient::Decision.new('offline/test-model', choice, probabilities, 24)
    end
  end

  def run_game(lines, choices: [])
    output = StringIO.new
    client = FakeClient.new(output, choices)
    input = StringIO.new(lines.join("\n"))
    assert_equal 0, Game.new(input: input, output: output, client: client).run
    [output.string, client]
  end

  def test_complete_round_compares_identical_candidates_and_hides_result
    output, client = run_game(%w[1 1 1 1 0])
    assert_includes output, 'INCIDENT REPORT'
    assert_includes output, '30.00/30'
    assert_includes output, '72.0 ms'
    assert_includes output, 'Preliminary Action'
    assert_includes output, 'Yeni risk'
    assert_includes output, 'Model 2:'
    assert_equal 3, client.calls.size

    expected = [
      TrizMatrix::PROBLEMS,
      TrizMatrix.impacts_for('performance'),
      TrizMatrix.solutions_for('performance', 'resources')
    ]
    assert_equal expected, client.calls.map(&:last)
    report_index = output.index('INCIDENT REPORT')
    expected.each { |criteria| criteria.each_value { |description| assert_includes output[0...report_index], description } }
    client.snapshots.each do |snapshot|
      refute_includes snapshot, 'offline/test-model'
      refute_includes snapshot, 'Model 1:'
      refute_includes snapshot, 'INCIDENT REPORT'
    end

    states = client.calls.map(&:first)
    assert_equal %i[intent context], states[0].keys
    assert_equal %i[intent context problem], states[1].keys
    assert_equal %i[intent context problem negative_impact], states[2].keys
    assert_equal TrizMatrix::PROBLEMS.fetch('performance'), states[1].fetch(:problem)
    assert_equal TrizMatrix::IMPACTS.fetch('resources'), states[2].fetch(:negative_impact)
  end

  def test_invalid_input_reuses_same_request_and_free_intent_accepts_utf8
    output, client = run_game(['6', '    ', "\xFF", 'Çok yavaş.', 'x', '9', '1', '1', '1', '0'])
    assert_equal 2, output.scan('boş olmayan').size
    assert_equal 2, output.scan('arasında bir seçim').size
    assert_equal 3, client.calls.size
    assert_equal 'Çok yavaş.', client.calls.first.first.fetch(:intent)
  end

  def test_user_other_and_eof_close_without_score
    output, = run_game(%w[1 6 0])
    assert_includes output, 'Uygun seçenek bulunamadı'
    refute_includes output, 'INCIDENT REPORT'
    output, = run_game(%w[1])
    assert_includes output, 'Oyun kapandı.'
    refute_includes output, 'INCIDENT REPORT'
  end

  def test_model_other_ends_round_and_allows_replay
    output, client = run_game(%w[1 1 1 1 1 1 0], choices: ['other'])
    assert_includes output, 'Model uygun bir seçenek belirleyemedi'
    assert_equal 1, output.scan('INCIDENT REPORT').size
    assert_equal 4, client.calls.size
  end

  def test_unsupported_pair_does_not_request_solution
    output, client = run_game(%w[1 1 3 0])
    assert_includes output, 'desteklenen çözüm yok'
    refute_includes output, 'INCIDENT REPORT'
    assert_equal 2, client.calls.size
  end

  def test_api_error_is_safe_and_limited_to_current_round
    output, client = run_game(%w[1 1 0], choices: [OpenRouter::Error.new('Ağ hatası')])
    assert_includes output, 'Tur puansız kapandı. Ağ hatası'
    refute_includes output, 'INCIDENT REPORT'
    assert_equal 1, client.calls.size
  end

  def test_multiple_completed_scenarios
    output, client = run_game(%w[1 1 1 1 5 5 5 1 0])
    assert_equal 2, output.scan('INCIDENT REPORT').size
    assert_includes output, 'Midnight Outage'
    assert_equal 6, client.calls.size
  end

  def test_model_call_is_in_progress_while_the_player_can_answer
    output = StringIO.new
    started = Queue.new
    release = Queue.new
    fake = FakeClient.new(output, ['other'])
    client = Object.new
    client.define_singleton_method(:decide) do |**args|
      started << Thread.current
      release.pop
      fake.decide(**args)
    end

    input = StringIO.new("1\n1\n0\n")
    question_reads = 0
    input.define_singleton_method(:gets) do
      question_reads += 1
      if question_reads == 2
        worker = Timeout.timeout(2) { started.pop }
        raise 'Expected a worker thread' if worker == Thread.current
        release << true
      end
      super()
    end

    assert_equal 0, Game.new(input: input, output: output, client: client).run
    assert_includes output.string, 'Model uygun bir seçenek belirleyemedi'
  end
end
