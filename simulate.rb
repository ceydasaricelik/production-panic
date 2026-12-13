# frozen_string_literal: true

require 'csv'
require 'time'
require 'fileutils'
require_relative 'lib/adaptive/simulator'

if $PROGRAM_NAME == __FILE__
  $stdout.set_encoding(Encoding::UTF_8)
  runs = CyberPanic::Simulator.new.run
  summary = CyberPanic::Simulator.aggregate(runs)
  directory = File.join(__dir__, 'results')
  FileUtils.mkdir_p(directory)
  metadata = { measured_at: Time.now.utc.iso8601, source: 'synthetic_players_live_decision',
               requested_model: DecisionClient::MODEL, summary: summary, runs: runs }
  File.write(File.join(directory, 'summary.json'), JSON.pretty_generate(metadata) + "\n", encoding: 'UTF-8')
  CSV.open(File.join(directory, 'runs.csv'), 'w:UTF-8') do |csv|
    csv << %w[condition profile seed skill status valid attempted suitable challenge_pct planned_challenge_pct
              voluntary_dropout decision_calls average_decision_ms level_history]
    runs.each do |run|
      attempts = run.fetch(:attempts)
      decisions = run.fetch(:decisions)
      csv << [
        *run.values_at(:condition, :profile, :seed, :skill, :status, :valid), attempts.size, run.fetch(:suitable),
        CyberPanic::Simulator.pct(run.fetch(:suitable), attempts.size),
        CyberPanic::Simulator.pct(run.fetch(:suitable), CyberPanic::Game::TOTAL),
        run.fetch(:status) == 'abandoned', decisions.size,
        CyberPanic::Simulator.mean(decisions.filter_map { |item| item[:latency_ms] }),
        attempts.map { |attempt| attempt.fetch(:level) }.join('-')
      ]
    end
  end

  puts JSON.pretty_generate(summary)
  exit(summary.values.all? { |group| group.fetch(:runs) >= 5 } ? 0 : 1)
end
