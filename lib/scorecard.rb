# frozen_string_literal: true

class Scorecard
  Stage = Data.define(:label, :criteria, :user_choice, :decision) do
    def ranked
      criteria.keys.sort_by { |id| [-decision.probabilities.fetch(id), id] }
    end

    def probability
      decision.probabilities.fetch(user_choice)
    end

    def penalty
      10 * (decision.probabilities.values.max - probability)
    end

    def score
      10 - penalty
    end
  end

  def initialize(stages)
    @stages = stages
  end

  def score
    @stages.sum(&:score)
  end

  def penalty
    @stages.sum(&:penalty)
  end

  def title
    case score
    when 27.. then 'Incident Commander'
    when 23.. then 'Senior SRE'
    when 18.. then 'System Engineer'
    when 12.. then 'Junior Engineer'
    else 'Debugging Intern'
    end
  end

  def latency_ms
    @stages.sum { |stage| stage.decision.latency_ms }
  end

  def average_latency_ms
    latency_ms.fdiv(@stages.size)
  end
end
