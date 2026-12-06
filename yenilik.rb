# frozen_string_literal: true

require_relative 'lib/game'

if $PROGRAM_NAME == __FILE__
  $stdin.set_encoding(Encoding::UTF_8)
  $stdout.set_encoding(Encoding::UTF_8)
  $stderr.set_encoding(Encoding::UTF_8)
  $stdout.sync = true
  exit Game.new.run
end
