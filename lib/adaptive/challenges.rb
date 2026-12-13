# frozen_string_literal: true

require 'json'

module CyberPanic
  DATA = File.expand_path('../../data', __dir__)
  LEVELS = JSON.parse(File.read(File.join(DATA, 'difficulty_levels.json'), encoding: 'UTF-8'))
               .to_h { |level| [level.fetch('level'), level.freeze] }.freeze

  class Challenges
    CODE_CHARACTERS = %w[K M N P R T V X 2 3 4 6 7 8 9].freeze

    Task = Data.define(:number, :kind, :prompt, :answer, :hint, :level, :seconds) do
      def public_data
        to_h.reject { |key, _| key == :answer }
      end
    end

    def initialize(seed)
      @seed = seed
    end

    def build(number, level)
      settings = LEVELS.fetch(level)
      random = Random.new(@seed + number * 101)
      kind = number.odd? ? 'pattern' : 'code'
      prompt, answer, hint = kind == 'pattern' ? pattern(settings, random) : code(settings, random)
      Task.new(number, kind, prompt, answer, hint, level, settings.fetch('seconds'))
    end

    private

    def pattern(settings, random)
      length = settings.fetch('pattern_length')
      level = settings.fetch('level')
      letter = random.rand(26)
      digit = random.rand(10)
      letter_step = level >= 4 ? 2 : 1
      digit_step = level >= 3 ? 2 : 1
      terms = (0..length).map do |index|
        symbol = (65 + (letter + index * letter_step) % 26).chr
        suffix = (digit + index * digit_step) % 10
        "#{symbol}#{suffix}"
      end
      answer = terms.pop
      hint = "Harfler +#{letter_step}, rakamlar +#{digit_step} ilerler. Z → A ve 9 → 0."
      [(terms + ['?']).join('  '), answer, hint]
    end

    def code(settings, random)
      length = settings.fetch('code_length')
      alphabet = settings.fetch('level') < 3 ? CODE_CHARACTERS.take(8) : CODE_CHARACTERS
      answer = Array.new(length) { alphabet.fetch(random.rand(alphabet.length)) }.join
      [answer, answer, 'Kodu ezberle. Gizlendikten sonra aynı karakterleri gir.']
    end
  end
end
