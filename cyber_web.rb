# frozen_string_literal: true

require_relative 'web'
require_relative 'lib/adaptive/game'
require 'securerandom'

module CyberPanic
  class Web < ProductionPanicWeb
    ASSETS = {
      '/' => ['index.html', 'text/html'], '/style.css' => ['style.css', 'text/css'],
      '/app.js' => ['app.js', 'text/javascript']
    }.freeze
    Session = Struct.new(:game, :available_at, :number, :touched_at)
    EXPERIMENT = File.join(__dir__, 'results', 'summary.json')

    def initialize(port:)
      super
      @sessions = {}
    end

    def serve(request, response)
      response['X-Content-Type-Options'] = 'nosniff'
      response['Referrer-Policy'] = 'no-referrer'
      response['Cache-Control'] = 'no-store'
      response['Content-Security-Policy'] = "default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'"
      unless @hosts.include?(request['host']) && (request['origin'].nil? || @origins.include?(request['origin']))
        return json(response, 403, message: 'Yalnızca yerel arayüzden erişilebilir.')
      end

      path = request.path
      method = request.request_method
      if method == 'GET' && ASSETS.key?(path)
        file, type = ASSETS.fetch(path)
        response['Content-Type'] = "#{type}; charset=utf-8"
        response.body = File.binread(File.join(__dir__, 'cyber_web', file))
      elsif method == 'GET' && path == '/api/experiment'
        record = File.file?(EXPERIMENT) ? JSON.parse(File.read(EXPERIMENT, encoding: 'UTF-8')) : nil
        json(response, 200, experiment: record&.slice('measured_at', 'source', 'summary'))
      elsif method == 'POST' && path == '/api/play'
        payload = read_json(request)
        @mutex.synchronize { json(response, 201, start(payload.fetch('mode', nil))) }
      elsif method == 'POST' && (match = %r{\A/api/play/([a-f0-9]{32})\z}.match(path))
        payload = read_json(request)
        @mutex.synchronize { json(response, 200, answer(match[1], payload)) }
      else
        json(response, 404, message: 'Sayfa bulunamadı.')
      end
    rescue JSON::ParserError
      json(response, 400, message: 'Geçersiz JSON isteği.')
    rescue InvalidRequest => error
      json(response, 400, message: error.message)
    rescue StandardError
      json(response, 500, message: 'İstek işlenemedi. Yeni bir operasyon başlatabilirsin.')
    end

    private

    def start(mode)
      raise InvalidRequest, 'Geçerli bir oyun modu seç.' unless %w[adaptive medium high].include?(mode)

      now = clock
      @sessions.delete_if { |_id, session| now - session.touched_at > ROUND_TTL }
      raise InvalidRequest, 'Açık operasyon sınırına ulaşıldı.' if @sessions.size >= MAX_ROUNDS

      controller = DifficultyController.new if mode == 'adaptive'
      game = Game.new(level: mode == 'high' ? 5 : 3, controller: controller)
      id = SecureRandom.hex(16)
      @sessions[id] = Session.new(game, now, nil, now)
      screen(id)
    end

    def screen(id, attempt: nil)
      session = @sessions.fetch(id)
      game = session.game
      data = { id: id, report: game.report, last_attempt: attempt }
      if game.status == 'active'
        task = game.task
        reveal = task.kind == 'code' ? Game::REVEAL_SECONDS : 0
        session.available_at = clock + reveal
        session.number = task.number
        session.touched_at = clock
        data[:task] = task.public_data.merge(reveal_seconds: reveal)
      else
        @sessions.delete(id)
      end
      data
    end

    def answer(id, payload)
      session = @sessions[id]
      raise InvalidRequest, 'Operasyon bulunamadı. Yeni bir tur başlat.' unless session

      if payload['quit'] == true
        session.game.quit
        return screen(id)
      end

      reply = payload['answer']
      unless payload['number'] == session.number && reply.is_a?(String) && reply.length <= 24
        raise InvalidRequest, 'Geçerli ve açık bir görev seç.'
      end

      elapsed = clock - session.available_at
      raise InvalidRequest, 'Gösterim süresi henüz sona ermedi.' if elapsed.negative?

      attempt = session.game.answer(reply, seconds: elapsed)
      screen(id, attempt: attempt)
    end

    def clock
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end

if $PROGRAM_NAME == __FILE__
  port = 4568
  app = CyberPanic::Web.new(port: port)
  server = WEBrick::HTTPServer.new(BindAddress: '127.0.0.1', Port: port, AccessLog: [],
                                   Logger: WEBrick::Log.new(File::NULL), MaxClients: 12, RequestTimeout: 10)
  server.mount_proc('/') { |request, response| app.serve(request, response) }
  trap('INT') { server.shutdown }
  $stdout.sync = true
  puts "Cyber Panic: http://localhost:#{port}"
  server.start
end
