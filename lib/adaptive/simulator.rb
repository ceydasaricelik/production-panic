# frozen_string_literal: true

require_relative 'game'

module CyberPanic
  class Simulator
    Profile = Data.define(:name, :seed, :skill, :speed, :patience)
    PROFILES = [
      Profile.new('Başlangıç A', 211, 1, 1.08, 2.8),
      Profile.new('Başlangıç B', 307, 2, 0.96, 2.6),
      Profile.new('Orta', 419, 3, 1.00, 3.2),
      Profile.new('İleri A', 523, 4, 0.86, 3.0),
      Profile.new('İleri B', 631, 5, 0.76, 2.8)
    ].freeze
    CONDITIONS = { medium: 3, high: 5, adaptive: 3 }.freeze

    def initialize(controller: DifficultyController.new)
      @controller = controller
    end

    def run
      PROFILES.flat_map do |profile|
        CONDITIONS.map { |condition, level| record(profile, condition, level) }
      end
    end

    def record(profile, condition, level)
      random = Random.new(profile.seed)
      draws = Array.new(Game::TOTAL) { [random.rand, random.rand] }
      game = Game.new(seed: profile.seed, level: level, controller: condition == :adaptive ? @controller : nil)
      frustration = 0.0

      while game.status == 'active'
        task = game.task
        accuracy_roll, speed_roll = draws.fetch(task.number - 1)
        gap = task.level - profile.skill
        probability = (0.92 - [gap, 0].max * 0.17).clamp(0.18, 0.98)
        seconds = (4.3 + 2.8 * speed_roll + gap * 1.15 + (task.kind == 'code' ? 0.55 : 0)) * profile.speed
        seconds = seconds.clamp(0.7, 30).round(3)
        reply = accuracy_roll < probability ? task.answer : ''
        game.answer(reply, seconds: seconds, quit_after: lambda do |attempt|
          frustration += frustration_change(gap, attempt.fetch(:outcome))
          frustration = [frustration, 0.0].max
          frustration >= profile.patience
        end)
        break if game.decisions.last&.fetch(:status) == 'error'
      end

      result = game.report
      valid = result.fetch(:status) != 'active' && result.fetch(:decisions).none? { |decision| decision.fetch(:status) == 'error' }
      result.merge(condition: condition, profile: profile.name, seed: profile.seed, skill: profile.skill,
                   valid: valid, suitable: result.fetch(:attempts).count { |attempt| (attempt.fetch(:level) - profile.skill).between?(0, 1) })
    end

    def self.aggregate(runs)
      CONDITIONS.keys.to_h do |condition|
        group = runs.select { |run| run.fetch(:condition) == condition }
        valid = group.select { |run| run.fetch(:valid) }
        attempts = valid.flat_map { |run| run.fetch(:attempts) }
        suitable = valid.sum { |run| run.fetch(:suitable) }
        decisions = group.flat_map { |run| run.fetch(:decisions) }
        latencies = decisions.filter_map { |decision| decision[:latency_ms] }
        dropped = valid.count { |run| run.fetch(:status) == 'abandoned' }
        completed = valid.count { |run| run.fetch(:status) == 'completed' }
        [
          condition,
          {
            runs: valid.size, incomplete_runs: group.size - valid.size, attempted: attempts.size, suitable: suitable,
            challenge_pct: pct(suitable, attempts.size), planned_challenge_pct: pct(suitable, valid.size * Game::TOTAL),
            dropout_pct: pct(dropped, valid.size), completion_pct: pct(completed, valid.size),
            dropout: dropped, completed: completed, failed: valid.size - dropped - completed,
            success_pct: pct(attempts.count { |attempt| attempt.fetch(:outcome) == 'correct' }, attempts.size),
            average_level: mean(attempts.map { |attempt| attempt.fetch(:level) }),
            average_response_seconds: mean(attempts.map { |attempt| attempt.fetch(:seconds) }),
            changes: decisions.count { |decision| decision.fetch(:before) != decision.fetch(:after) },
            decision_calls: decisions.size, valid_decisions: latencies.size, decision_ms: mean(latencies),
            uncertain: decisions.count { |decision| %w[other uncertain].include?(decision.fetch(:status)) }
          }
        ]
      end
    end

    def self.pct(count, total)
      total.zero? ? nil : count.fdiv(total) * 100
    end

    def self.mean(values)
      values.empty? ? nil : values.sum.fdiv(values.size)
    end

    private

    def frustration_change(gap, outcome)
      return 0.86 if gap <= -2
      return 1.22 if outcome != 'correct' && gap >= 2
      return 0.75 if outcome != 'correct'

      -0.45
    end
  end
end
