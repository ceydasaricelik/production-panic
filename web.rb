# frozen_string_literal: true

begin
  require 'webrick'
rescue LoadError
  warn 'Web arayüzü için WEBrick gerekli. Kurulum: gem install webrick --no-document'
  exit 1
end
require_relative 'lib/web_round'

class ProductionPanicWeb
  class InvalidRequest < StandardError; end

  ASSETS = {
    '/' => ['index.html', 'text/html'],
    '/style.css' => ['style.css', 'text/css'],
    '/app.js' => ['app.js', 'text/javascript']
  }.freeze
  ROUND_TTL = 1800
  MAX_ROUNDS = 16
  BODY_LIMIT = 8192

  def initialize(port:, client_factory: -> { DecisionClient.new })
    @origins = ["http://localhost:#{port}", "http://127.0.0.1:#{port}"]
    @hosts = @origins.map { |origin| URI(origin).authority }
    @scenarios = JSON.parse(File.read(Game::SCENARIOS_PATH, encoding: 'UTF-8'))
    @client_factory = client_factory
    @rounds = {}
    @mutex = Mutex.new
  end

  def serve(request, response)
    response['X-Content-Type-Options'] = 'nosniff'
    response['Referrer-Policy'] = 'no-referrer'
    response['Content-Security-Policy'] = "default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'"
    response['Cache-Control'] = 'no-store'

    unless @hosts.include?(request['host']) &&
           (request['origin'].nil? || @origins.include?(request['origin']))
      return json(response, 403, message: 'Yalnızca yerel arayüzden erişilebilir.')
    end

    method = request.request_method
    path = request.path
    if method == 'GET' && ASSETS.key?(path)
      file, type = ASSETS.fetch(path)
      response['Content-Type'] = "#{type}; charset=utf-8"
      response.body = File.binread(File.join(__dir__, 'web', file))
    elsif method == 'GET' && path == '/api/scenarios'
      json(response, 200, scenarios: @scenarios.map.with_index { |item, index| item.merge('id' => index) })
    elsif method == 'POST' && path == '/api/rounds'
      json(response, 201, new_round(read_json(request)).current_step)
    elsif method == 'POST' && (match = %r{\A/api/rounds/([a-f0-9]{32})/choice\z}.match(path))
      choose(response, match[1], read_json(request))
    else
      json(response, 404, message: 'Sayfa bulunamadı.')
    end
  rescue JSON::ParserError, InvalidRequest, WebRound::InvalidChoice => error
    message = error.is_a?(JSON::ParserError) ? 'Geçersiz JSON isteği.' : error.message
    json(response, 400, message: message)
  rescue WebRound::Conflict => error
    json(response, 409, message: error.message)
  rescue OpenRouter::Error => error
    json(response, 503, message: error.message)
  rescue StandardError
    json(response, 500, message: 'Tur güvenli biçimde durduruldu. Yeni bir tur başlatabilirsin.')
  end

  private

  def read_json(request)
    size = request['content-length'].to_i
    unless request['content-type']&.split(';', 2)&.first == 'application/json' &&
           size.between?(1, BODY_LIMIT) && request['transfer-encoding'].nil?
      raise InvalidRequest, 'Geçerli boyutta bir JSON isteği gönder.'
    end

    payload = JSON.parse(request.body)
    raise InvalidRequest, 'Bir JSON nesnesi gönder.' unless payload.is_a?(Hash)

    payload
  end

  def new_round(payload)
    scenario = if payload['scenario_id'].is_a?(Integer) && payload['scenario_id'].between?(0, @scenarios.size - 1)
                 @scenarios.fetch(payload['scenario_id'])
               elsif payload.key?('scenario_id')
                 raise InvalidRequest, 'Geçerli bir senaryo seç.'
               else
                 intent = payload['intent']
                 unless intent.is_a?(String) && !intent.strip.empty? && intent.length <= 1000
                   raise InvalidRequest, '1–1000 karakter arasında bir niyet gir.'
                 end
                 { 'title' => 'Kendi problemin', 'intent' => intent.strip, 'context' => 'Kullanıcının serbest niyeti.' }
               end

    @mutex.synchronize do
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      @rounds.delete_if { |_id, round| now - round.created_at > ROUND_TTL }
      raise WebRound::Conflict, 'Çok fazla açık tur var. Açık turlardan birini tamamla.' if @rounds.size >= MAX_ROUNDS

      round = WebRound.new(scenario: scenario, client: @client_factory.call)
      @rounds[round.id] = round
    end
  end

  def choose(response, id, payload)
    round = @mutex.synchronize { @rounds[id] }
    return json(response, 404, message: 'Tur bulunamadı. Yeni bir tur başlat.') unless round

    result = round.choose(payload['step'], payload['choice'])
    @mutex.synchronize { @rounds.delete(id) } if result.fetch(:status) != 'decision'
    json(response, 200, result)
  end

  def json(response, status, payload)
    response.status = status
    response['Content-Type'] = 'application/json; charset=utf-8'
    response.body = JSON.generate(payload)
  end
end

if $PROGRAM_NAME == __FILE__
  port = Integer(ENV.fetch('PORT', '4567'), 10)
  unless port.between?(1, 65_535)
    warn 'PORT 1–65535 arasında olmalı.'
    exit 1
  end
  app = ProductionPanicWeb.new(port: port)
  server = WEBrick::HTTPServer.new(
    BindAddress: '127.0.0.1', Port: port, AccessLog: [], Logger: WEBrick::Log.new(File::NULL),
    MaxClients: 24, RequestTimeout: 10
  )
  server.mount_proc('/') { |request, response| app.serve(request, response) }
  trap('INT') { server.shutdown }
  $stdout.sync = true
  puts "Production Panic Web: http://localhost:#{port}"
  server.start
end
