# frozen_string_literal: true

module TrizMatrix
  NONE = 'other'
  OTHER = 'Diğer / Hiçbiri — uygun seçenek yok.'
  PROBLEMS = {
    'performance' => 'Performans — yanıt süresini düşürme veya iş hacmini artırma.',
    'cost_efficiency' => 'Maliyet verimliliği — altyapı harcamasını veya kaynak israfını azaltma.',
    'security' => 'Güvenlik — yetkisiz erişim ve veri kaybı riskini azaltma.',
    'development_speed' => 'Geliştirme hızı — kodu inceleme ve teslim etme süresini kısaltma.',
    'reliability' => 'Güvenilirlik — kesintileri azaltma ve hizmeti ayakta tutma.',
    NONE => OTHER
  }.freeze

  IMPACTS = {
    'resources' => 'Kaynak tüketimi — bellek veya CPU kullanımının artması.',
    'quality' => 'Kalite — veri tutarlılığının, doğruluğun veya kod kalitesinin düşmesi.',
    'usability' => 'Kullanılabilirlik — kullanıcı deneyiminin veya erişilebilirliğin kötüleşmesi.',
    'maintainability' => 'Bakım kolaylığı — sistemin anlaşılmasının veya değiştirilmesinin zorlaşması.',
    'cost' => 'Maliyet — altyapı veya işletim harcamasının artması.',
    'performance' => 'Performans — yanıt süresinin uzaması veya iş hacminin azalması.',
    'reliability' => 'Hizmet sürekliliği — kesintilerin veya başarısız isteklerin artması.',
    NONE => OTHER
  }.freeze

  Solution = Data.define(:description, :principle, :risk)
  SOLUTIONS = {
    'caching' => Solution.new('Sınırlı önbellek — sık okunan veriyi kapasite sınırı, TTL ve geçersizleştirme ile sakla.', '10 — Preliminary Action', 'Eski veri veya yanlış geçersizleştirme.'),
    'parallelism' => Solution.new('Kontrollü paralelleştirme — bağımsız işleri sınırlı sayıda worker ile yürüt.', '1 — Segmentation', 'Yarış koşulu veya kaynak çekişmesi.'),
    'async_queue' => Solution.new('Asenkron kuyruk — ertelenebilir işleri sınırlı kuyrukta işle, aşırı yükte geri basınç uygula.', '24 — Intermediary', 'Kuyruk birikmesi ve sonuç gecikmesi.'),
    'autoscaling' => Solution.new('Kontrollü otomatik ölçeklendirme — ölçülen yüke göre kapasiteyi bütçe sınırları içinde değiştir.', '15 — Dynamics', 'Yanlış eşikler maliyet artışına veya yetersiz kapasiteye yol açabilir.'),
    'staged_validation' => Solution.new('Kademeli doğrulama — hızlı kontrolleri önce, kapsamlı kontrolleri riskli değişikliklerde uygula.', '3 — Local Quality', 'Riskli bir değişikliğin doğrulama dışında kalması.'),
    'risk_based_review' => Solution.new('Risk tabanlı kod inceleme — hassas değişikliklere kapsamlı insan incelemesi ayır.', '23 — Feedback', 'Hatalı risk sınıflandırması nedeniyle kusurlar gözden kaçabilir.'),
    'circuit_breaker' => Solution.new('Circuit breaker — hata veren bağımlılığa istekleri geçici durdur ve kontrollü yeniden dene.', '11 — Beforehand Cushioning', 'Yanlış eşik nedeniyle geçici hizmet reddi.'),
    'rate_limiting' => Solution.new('Rate limiting — yoğun istekleri kullanıcı ve işlem türüne göre sınırla.', '35 — Parameter Changes', 'Meşru kullanıcıların yanlışlıkla engellenmesi.'),
    'lazy_loading' => Solution.new('Lazy loading — isteğe bağlı veriyi ve bileşenleri erişilene kadar yükleme.', '15 — Dynamics', 'İlk erişimde ek gecikme.'),
    'modularization' => Solution.new('Modülerleştirme — değişen parçaları ayır ve aralarındaki sözleşmeleri test et.', '1 — Segmentation', 'Entegrasyon ve sürüm uyumu karmaşıklığı.'),
    'adaptive_auth' => Solution.new('Risk tabanlı kimlik doğrulama — ek doğrulamayı riskli oturum ve işlemlerde iste.', '3 — Local Quality', 'Riskli oturumun yanlışlıkla düşük riskli sayılması.'),
    NONE => Solution.new('Diğer / Hiçbiri — uygun çözüm yok.', 'Uygulanamaz', 'Karar ertelenir.')
  }.freeze

  MATRIX = {
    %w[performance resources] => %w[caching parallelism lazy_loading],
    %w[performance quality] => %w[caching staged_validation async_queue],
    %w[cost_efficiency performance] => %w[caching autoscaling lazy_loading],
    %w[cost_efficiency reliability] => %w[autoscaling circuit_breaker async_queue],
    %w[cost_efficiency resources] => %w[lazy_loading autoscaling async_queue],
    %w[security usability] => %w[adaptive_auth staged_validation rate_limiting],
    %w[security performance] => %w[adaptive_auth staged_validation rate_limiting],
    %w[development_speed quality] => %w[risk_based_review staged_validation modularization],
    %w[development_speed maintainability] => %w[risk_based_review modularization staged_validation],
    %w[reliability cost] => %w[autoscaling circuit_breaker rate_limiting],
    %w[reliability resources] => %w[circuit_breaker rate_limiting async_queue]
  }.freeze

  SAME_FEATURE = { 'performance' => 'performance', 'reliability' => 'reliability',
                   'cost_efficiency' => 'cost' }.freeze

  def self.impacts_for(problem)
    IMPACTS.reject { |id, _description| id == SAME_FEATURE[problem] }
  end

  def self.solutions_for(problem, impact)
    ids = MATRIX.fetch([problem, impact], [])
    (ids + [NONE]).to_h { |id| [id, SOLUTIONS.fetch(id).description] }
  end
end
