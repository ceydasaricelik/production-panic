# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../lib/latency_benchmark'

class LatencyBenchmarkTest < Minitest::Test
  def test_requests_use_same_task_and_save_only_measurements
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'benchmark_results.json')
      api, calls = fake_api
      record = LatencyBenchmark.new(api: api, path: path).run

      assert_equal [DecisionClient::PATH, LatencyBenchmark::CHAT_PATH] * 3, calls.map(&:first)
      decision = calls.fetch(0).last
      chat = calls.fetch(1).last
      question = decision.fetch(:questions).fetch(DecisionClient::QUESTION_ID)
      chat_task = JSON.parse(chat.fetch(:messages).first.fetch(:content).lines.first)
      assert_equal decision.fetch(:state), chat_task.fetch('state')
      assert_equal question.fetch(:criteria), chat_task.fetch('criteria')
      assert_equal DecisionClient::PROBLEM_QUESTION, chat_task.fetch('question')
      assert_equal LatencyBenchmark::CHAT_MODEL, chat.fetch(:model)
      assert_equal OpenRouter::FREE_ROUTING, chat.fetch(:provider)
      assert_equal record, JSON.parse(File.read(path))
      assert_equal %w[chat decision measured_at scenario], record.keys.sort
      assert_equal 3, record.fetch('chat').size
      assert_equal 3, record.fetch('decision').size
      assert_includes LatencyBenchmark.saved_summary(path), 'n=3'

      refreshed = LatencyBenchmark.new(api: api, path: path).run(samples: 1)
      assert_equal refreshed, JSON.parse(File.read(path))
      assert_includes LatencyBenchmark.saved_summary(path), 'n=1'
    end
  end

  def test_failed_measurement_preserves_previous_record
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'benchmark_results.json')
      File.write(path, 'previous data')
      api, = fake_api(chat_content: '')
      assert_raises(OpenRouter::Error) { LatencyBenchmark.new(api: api, path: path).run }
      assert_equal 'previous data', File.read(path)
    end
  end

  def test_invalid_and_missing_records_show_setup
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'benchmark_results.json')
      missing_history = File.join(directory, 'missing.json')
      assert_includes LatencyBenchmark.saved_summary(path, historical_path: missing_history), 'ruby benchmark.rb'
      ['{broken', 'null', '{"measured_at":"2026-12-06T00:00:00Z","decision":[null]}'].each do |content|
        File.write(path, content)
        assert_includes LatencyBenchmark.saved_summary(path, historical_path: missing_history), 'ruby benchmark.rb'
      end
    end
  end

  def test_bundled_history_is_dated_and_used_when_local_results_are_unavailable
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'benchmark_results.json')
      missing_local = LatencyBenchmark.saved_summary(path)
      assert_match(/\AGeçmiş ölçüm \| Benchmark 2026-12-06T17:35:21Z/, missing_local)
      assert_includes missing_local, '1857.8 ms (n=3)'
      assert_includes missing_local, '1697.2 ms (n=3)'

      File.write(path, '{invalid')
      assert_equal missing_local, LatencyBenchmark.saved_summary(path)

      api, = fake_api
      LatencyBenchmark.new(api: api, path: path).run(samples: 1)
      refute_includes LatencyBenchmark.saved_summary(path), 'Geçmiş ölçüm'
      assert_includes LatencyBenchmark.saved_summary(path), 'n=1'
    end
  end

  private

  def fake_api(chat_content: 'performance — Yanıt süresini azaltır.')
    calls = []
    api = Object.new
    api.define_singleton_method(:post) do |path, payload|
      calls << [path, payload]
      if path == DecisionClient::PATH
        criteria = payload.dig(:questions, DecisionClient::QUESTION_ID, :criteria)
        probabilities = criteria.transform_keys(&:to_s).transform_values { 0 }
        probabilities['performance'] = 1
        {
          'model' => DecisionClient::MODEL,
          'answers' => { DecisionClient::QUESTION_ID => {
            'type' => 'choice', 'choice' => 'performance', 'probabilities' => probabilities
          } }
        }
      else
        { 'model' => LatencyBenchmark::CHAT_MODEL, 'choices' => [{ 'message' => { 'content' => chat_content } }] }
      end
    end
    [api, calls]
  end
end
