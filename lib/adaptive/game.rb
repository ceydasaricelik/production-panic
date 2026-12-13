# frozen_string_literal: true

require_relative 'difficulty_controller'

module CyberPanic
  class Game
    TOTAL = 6
    LIVES = 3
    REVEAL_SECONDS = 2

    attr_reader :level, :lives, :xp, :attempts, :decisions, :status

    def initialize(seed: Random.new_seed, level: 3, controller: nil)
      @initial_level = @level = level
      @lives = LIVES
      @xp = 0
      @status = 'active'
      @attempts = []
      @decisions = []
      @controller = controller
      @challenges = Challenges.new(seed)
    end

    def task
      raise ArgumentError, 'Oyun sona erdi.' unless status == 'active'

      @task ||= @challenges.build(attempts.size + 1, level)
    end

    def answer(input, seconds:, on_feedback: nil, quit_after: nil)
      challenge = task
      correct = input.strip.upcase == challenge.answer
      outcome = if !correct
                  'wrong'
                elsif seconds > challenge.seconds
                  'late'
                else
                  'correct'
                end
      if outcome == 'correct'
        @xp += 100
      else
        @lives -= 1
      end
      attempt = { number: challenge.number, level: level, kind: challenge.kind,
                  outcome: outcome, correct: correct, seconds: seconds, target: challenge.seconds }
      attempts << attempt
      @task = nil

      if lives.zero?
        @status = 'failed'
      elsif attempts.size == TOTAL
        @status = 'completed'
      elsif quit_after&.call(attempt)
        @status = 'abandoned'
      elsif @controller && attempts.size.even?
        on_feedback&.call
        change = @controller.evaluate(telemetry)
        decisions << change.merge(task: attempts.size)
        @level = change.fetch(:after)
      end
      attempt
    end

    def quit
      @status = 'abandoned' if status == 'active'
    end

    def report
      seconds = attempts.map { |attempt| attempt.fetch(:seconds) }
      {
        status: status, initial_level: @initial_level, level: level, attempts: attempts,
        decisions: decisions, lives: lives, xp: xp, total: TOTAL,
        average_seconds: seconds.empty? ? nil : seconds.sum.fdiv(seconds.size)
      }
    end

    private

    def telemetry
      recent = attempts.last(2)
      streak = attempts.reverse.take_while { |attempt| attempt.fetch(:correct) == attempts.last.fetch(:correct) }.size
      {
        level: level, accuracy: recent.count { |attempt| attempt.fetch(:correct) }.fdiv(recent.size),
        average_seconds: recent.sum { |attempt| attempt.fetch(:seconds) }.fdiv(recent.size).round(3),
        normalized_seconds: recent.map { |attempt| attempt.fetch(:seconds).fdiv(attempt.fetch(:target)).round(3) },
        consecutive_correct: attempts.last.fetch(:correct) ? streak : 0,
        consecutive_wrong: attempts.last.fetch(:correct) ? 0 : streak,
        remaining_lives: lives, completed_tasks: attempts.size,
        previous_change: decisions.last&.slice(:before, :after)
      }
    end
  end
end
