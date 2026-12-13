# Production Panic

Production Panic, TRIZ çelişkilerini ve gerçek System 1 kararlarını karşılaştıran bir Ruby 3.4 terminal oyunudur.

- `yenilik.rb` giriş noktasıdır. `lib/game.rb` oyun ve karne akışını, `lib/decision_client.rb` API istemcisini yönetir.
- `lib/triz_matrix.rb` adayları ve eşleşmeleri, `lib/scorecard.rb` puanlamayı, `data/scenarios.json` hazır senaryoları içerir.
- `ruby yenilik.rb` ile oyna. `ruby benchmark.rb` ile canlı gecikme karşılaştırmasını çalıştır.
- Ağı kullanmayan testler için `ruby -Itest -e "Dir.glob('test/**/*_test.rb').sort.each { |f| require_relative f }"` komutunu çalıştır.
- Kararları gerçek Decision API olasılıklarına dayandır. Yalnızca ücretsiz modelleri kullan. Fake istemcileri ve yanıtları testlerle sınırla.
- Anahtarı `ENV.fetch("OPENROUTER_API_KEY")` ile oku. Anahtarları ve kimlik bilgilerini dosyalara, loglara veya Git geçmişine koyma.
- Geçersiz API cevabı, ağ hatası, `other` veya desteklenmeyen çelişki durumunda turu puansız kapat.
- Monkey patch ve `method_missing` kullanma.
- Küçük, geri alınabilir değişiklikler yap. Her aşamada ilgili testleri, teslimden önce tüm testleri tekrar çalıştır.
- Commit ve push öncesinde durum, staged diff ve secret kontrolü yap. Push sonrasında uzak ref'i doğrula.
- Ölçümleri ve kaynakları doğrula. Gerçekleşmeyen sonuçları gerçekleşmiş gibi sunma.

## Cyber Panic · YZM379 vaka 20

- `ruby uygulama.rb` tek vaka olan oyun zorluğunu çalıştırır. Sunum için `ruby cyber_web.rb` aynı oyun motorunu kullanır.
- TRIZ #15 ve #23 ile gerçek ücretsiz Decision kararını bir sonraki göreve uygula. Cyber Panic'te Hiçbiri, düşük güven ve API hatasında son geçerli zorluğu koru ve nedeni bildir.
- `ruby simulate.rb` ile her koşulda en az beş eşleştirilmiş koşu ölç. Sentetik oyuncu çıktıları ve gerçek oyuncu verisinin arasındaki ayrımı belgelerde belirt. Ölçüm uydurma.
- Yeni testlerle birlikte önceki CLI ve web testlerini çalıştır. `yenilik.rb` ve önceki Production Panic araştırmasını koru.
