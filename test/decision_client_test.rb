# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/decision_client'

class DecisionClientTest < Minitest::Test
  Response = Data.define(:code, :body)
  CRITERIA = { 'caching' => 'Sınırlı önbellek', 'other' => 'Hiçbiri' }.freeze
  STATE = { 'intent' => 'Gecikmeyi düşürmek', 'context' => 'Sorgular tekrarlanıyor' }.freeze

  def response_document
    {
      'model' => DecisionClient::MODEL,
      'answers' => {
        DecisionClient::QUESTION_ID => {
          'type' => 'choice', 'choice' => 'caching',
          'probabilities' => { 'caching' => 0.8, 'other' => 0.2 }, 'confidence' => 0.6
        }
      },
      'usage' => { 'input_tokens' => 160, 'output_tokens' => 10, 'cost' => 0 }
    }
  end

  def decide(document: response_document, code: '200', body: nil, transport: nil)
    transport ||= ->(_uri, _request) { Response.new(code, body || JSON.generate(document)) }
    api = OpenRouter.new(api_key: 'offline-test', transport: transport)
    DecisionClient.new(api: api).decide(state: STATE, question: 'En iyi çözüm hangisi?', criteria: CRITERIA)
  end

  def test_request_shape_and_response
    result = decide(transport: lambda do |uri, request|
      assert_equal 'https://openrouter.ai/api/alpha/decisions', uri.to_s
      assert_equal 'Bearer offline-test', request['Authorization']
      payload = JSON.parse(request.body)
      assert_equal DecisionClient::MODEL, payload.fetch('model')
      assert_equal STATE, payload.fetch('state')
      question = payload.dig('questions', DecisionClient::QUESTION_ID)
      assert_equal 'choice', question.fetch('type')
      assert_equal CRITERIA, question.fetch('criteria')
      assert_includes question.fetch('instructions'), 'other'
      assert_equal false, payload.dig('provider', 'allow_fallbacks')
      assert_equal 0, payload.dig('provider', 'max_price', 'prompt')
      Response.new('200', JSON.generate(response_document))
    end)

    assert_equal({ 'caching' => 0.8, 'other' => 0.2 }, result.probabilities)
    assert_equal 'caching', result.choice
    assert_equal DecisionClient::MODEL, result.model
    assert_operator result.latency_ms, :>=, 0
  end

  def test_invalid_json_and_wrong_container_types
    ['{bad json', 'null', '[]'].each do |body|
      assert_raises(OpenRouter::Error) { decide(body: body) }
    end

    assert_raises(OpenRouter::Error) { decide(document: response_document.merge('answers' => [])) }
  end

  def test_missing_and_unknown_candidates
    [
      { 'caching' => 1 },
      { 'caching' => 0.8, 'other' => 0.1, 'unexpected' => 0.1 },
      nil
    ].each do |probabilities|
      document = response_document
      document.dig('answers', DecisionClient::QUESTION_ID)['probabilities'] = probabilities
      assert_raises(OpenRouter::Error) { decide(document: document) }
    end
  end

  def test_invalid_values_and_total
    [-0.1, 1.1, '0.8', nil, 0.4].each do |value|
      document = response_document
      document.dig('answers', DecisionClient::QUESTION_ID, 'probabilities')['caching'] = value
      assert_raises(OpenRouter::Error) { decide(document: document) }
    end

    %w[NaN Infinity 1e999].each do |value|
      assert_raises(OpenRouter::Error) { decide(body: JSON.generate(response_document).sub('0.8', value)) }
    end
  end

  def test_rounded_probabilities_are_preserved
    document = response_document
    document.dig('answers', DecisionClient::QUESTION_ID, 'probabilities')['other'] = 0.19
    assert_equal 0.19, decide(document: document).probabilities.fetch('other')
  end

  def test_other_wins_and_inconsistent_choice_is_rejected
    document = response_document
    answer = document.dig('answers', DecisionClient::QUESTION_ID)
    answer['choice'] = 'other'
    assert_raises(OpenRouter::Error) { decide(document: document) }
    answer['probabilities'] = { 'other' => 0.75, 'caching' => 0.25 }
    assert_equal 'other', decide(document: document).choice
  end

  def test_refusal_or_positive_cost_is_rejected
    document = response_document
    document['answers'][DecisionClient::QUESTION_ID] = { 'type' => 'refusal' }
    assert_raises(OpenRouter::Error) { decide(document: document) }
    document = response_document
    document['usage']['cost'] = 0.01
    assert_raises(OpenRouter::Error) { decide(document: document) }
  end

  def test_http_errors_hide_response_body
    %w[400 401 403 404 429 500 503].each do |code|
      error = assert_raises(OpenRouter::Error) { decide(code: code, body: 'private response data') }
      refute_includes error.message, 'private response data'
    end
  end

  def test_timeout_and_network_failure
    [Net::ReadTimeout, SocketError, Errno::ECONNRESET].each do |exception|
      calls = 0
      error = assert_raises(OpenRouter::Error) do
        decide(transport: lambda do |*_args|
          calls += 1
          raise exception, 'private connection data'
        end)
      end
      assert_equal 1, calls
      refute_includes error.message, 'private connection data'
    end
  end
end
