# frozen_string_literal: true

require_relative '../decision_client'
require_relative 'challenges'

module CyberPanic
  class DifficultyController
    OPTIONS = JSON.parse(File.read(File.join(DATA, 'player_states.json'), encoding: 'UTF-8')).freeze
    QUESTION = 'Verilen görev performansı ve mevcut oyun zorluğuna göre oyuncunun davranışsal durumu en iyi hangi seçenekle açıklanır?'
    THRESHOLD = 0.70
    MOVEMENT = { 'bored' => 1, 'flow' => 0, 'overwhelmed' => -1 }.freeze

    def initialize(client: nil)
      @client = client
    end

    def evaluate(telemetry)
      level = telemetry.fetch(:level)
      @client ||= DecisionClient.new
      result = @client.decide(state: telemetry, question: QUESTION, criteria: OPTIONS)
      probabilities = result.probabilities
      unless probabilities.is_a?(Hash) && probabilities.size == OPTIONS.size &&
             OPTIONS.each_key.all? { |id| probabilities.key?(id) } &&
             probabilities.values.all? { |value| value.is_a?(Numeric) && value.finite? && value.between?(0, 1) } &&
             (probabilities.values.sum - 1).abs <= DecisionClient::SUM_TOLERANCE + Float::EPSILON &&
             probabilities[result.choice] == probabilities.values.max
        raise OpenRouter::Error, 'Durum dağılımı geçersiz.'
      end

      highest = probabilities.values.max
      status = if probabilities.fetch('other') == highest
                 'other'
               elsif highest < THRESHOLD
                 'uncertain'
               else
                 'applied'
               end
      next_level = status == 'applied' ? (level + MOVEMENT.fetch(result.choice)).clamp(1, 5) : level
      {
        status: status, before: level, after: next_level, model: result.model, choice: result.choice,
        probabilities: probabilities, latency_ms: result.latency_ms
      }
    rescue OpenRouter::Error => error
      { status: 'error', before: level, after: level, message: error.message }
    end
  end
end
