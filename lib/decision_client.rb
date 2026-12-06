# frozen_string_literal: true

require 'json'
require 'net/http'
require 'timeout'
require 'uri'

class OpenRouter
  class Error < StandardError; end

  KEY_HELP = 'OPENROUTER_API_KEY ortam değişkenini tanımla. Kurulum: README.md.'
  FREE_ROUTING = {
    allow_fallbacks: false,
    max_price: { prompt: 0, completion: 0, request: 0 }.freeze
  }.freeze

  def self.api_key
    key = ENV.fetch('OPENROUTER_API_KEY', '').strip
    raise Error, KEY_HELP if key.empty? || key.match?(/[[:cntrl:][:space:]]/)

    key
  end

  def initialize(api_key: self.class.api_key, transport: nil)
    @api_key = api_key
    @transport = transport || method(:send_request)
  end

  def post(path, payload)
    uri = URI("https://openrouter.ai#{path}")
    request = Net::HTTP::Post.new(uri)
    request['Authorization'] = "Bearer #{@api_key}"
    request['Content-Type'] = 'application/json'
    request.body = JSON.generate(payload)

    response = Timeout.timeout(20) { @transport.call(uri, request) }
    unless response.code == '200'
      message = case response.code
                when '401', '403' then 'OpenRouter erişimi reddetti. API anahtarını ve izinlerini kontrol et.'
                when '429' then 'OpenRouter veya sağlayıcı ücretsiz istek sınırına ulaştı. Daha sonra yeniden dene.'
                when /\A5\d\d\z/ then 'OpenRouter veya sağlayıcı geçici olarak yanıt veremiyor.'
                else 'OpenRouter isteği reddetti (HTTP %s).' % Integer(response.code)
                end
      raise Error, message
    end

    document = JSON.parse(response.body)
    raise Error, 'OpenRouter yanıtı geçersiz.' unless document.is_a?(Hash)
    raise Error, 'OpenRouter bir API hatası döndürdü.' if document.key?('error')

    usage = document['usage']
    if usage.is_a?(Hash) && usage.key?('cost') && usage['cost'] != 0
      raise Error, 'Yanıtın maliyeti sıfır olarak doğrulanamadı.'
    end

    document
  rescue JSON::ParserError
    raise Error, 'OpenRouter yanıtı geçerli JSON değil.'
  rescue Timeout::Error, Errno::ETIMEDOUT
    raise Error, 'OpenRouter isteği zaman aşımına uğradı.'
  rescue SocketError, SystemCallError, IOError, Net::ProtocolError
    raise Error, 'OpenRouter bağlantısı kurulamadı veya kesildi.'
  end

  private

  def send_request(uri, request)
    require 'openssl'
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 12,
                    write_timeout: 5, max_retries: 0) { |http| http.request(request) }
  rescue LoadError
    raise Error, 'Ruby OpenSSL yüklenemedi. Ruby 3.4 kurulumunu kontrol et.'
  rescue OpenSSL::SSL::SSLError
    raise Error, 'OpenRouter TLS bağlantısı kurulamadı.'
  end
end

class DecisionClient
  MODEL = 'antdigital/lingdt-decision-fast-1.0:free'
  PATH = '/api/alpha/decisions'
  QUESTION_ID = 'engineering_choice'
  PROBLEM_QUESTION = 'Bu niyeti en iyi hangi iyileştirme hedefi karşılıyor?'
  OTHER_INSTRUCTION = 'Yalnızca verilen seçenekleri değerlendir. Uygun aday yoksa other seç.'
  SUM_TOLERANCE = 0.01
  Decision = Data.define(:model, :choice, :probabilities, :latency_ms)

  def initialize(api: OpenRouter.new)
    @api = api
  end

  def decide(state:, question:, criteria:)
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    document = @api.post(PATH, {
      model: MODEL,
      state: state,
      questions: {
        QUESTION_ID => { type: 'choice', instructions: "#{question} #{OTHER_INSTRUCTION}", criteria: criteria }
      },
      provider: OpenRouter::FREE_ROUTING
    })
    model = document.fetch('model')
    answer = document.dig('answers', QUESTION_ID)
    invalid! unless model.is_a?(String) && model.match?(/\A[a-zA-Z0-9_.:~\/-]+\z/) &&
                    answer.is_a?(Hash) && answer['type'] == 'choice'

    probabilities = answer.fetch('probabilities')
    choice = answer.fetch('choice')
    invalid! unless probabilities.is_a?(Hash) && probabilities.keys.sort == criteria.keys.sort
    invalid! unless probabilities.values.all? { |value| value.is_a?(Numeric) && value.finite? && value.between?(0, 1) }
    invalid! unless (probabilities.values.sum - 1).abs <= SUM_TOLERANCE + Float::EPSILON
    invalid! unless probabilities.key?(choice) && probabilities.fetch(choice) == probabilities.values.max

    latency_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000
    Decision.new(model.freeze, choice.freeze, probabilities.freeze, latency_ms)
  rescue KeyError, TypeError
    invalid!
  end

  private

  def invalid!
    raise OpenRouter::Error, 'Decision API geçerli bir seçenek ve eksiksiz olasılık dağılımı döndürmedi.'
  end
end
