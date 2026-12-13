# Cyber Panic — Adaptive Cybersecurity Challenge

**YZM379 · Vaka 20 · Halide Ceyda Sarıçelik**

## Vaka kartı

- **Problem ve oyuncular.** Sabit zorluk yeni başlayanları bunaltabilir, deneyimli oyuncuları yeterince zorlamayabilir.
- **İyileşen parametre.** Dengeli meydan okuma (%), denenen görevlerin oyuncu yeteneğine göre ulaşılabilir bir zorluk bandında kalma oranı.
- **Bozulan parametre.** Simüle oyuncu kaybı (%), operasyonu gönüllü bırakan oyuncuların oranı. Canı biten oyuncular ayrıca sayılır.
- **TRIZ #15 Dinamiklik.** Bir karar en fazla bir seviye değiştirir. Yeni seviye sonraki görevin örüntü uzunluğunu, erişim kodunu ve hedef süresini belirler.
- **TRIZ #23 Geri besleme.** İkinci ve dördüncü görevlerde son oyun davranışı System 1 kararına girer. Sonraki telemetri değişen parametrelerle oluşur.
- **Decision karar noktası.** Görev performansı ve mevcut zorluk oyuncunun davranışını nasıl açıklıyor? **Sıkıldı / Akışta / Bunaldı / Hiçbiri**.

## Öncesi ve sonrası

13 Aralık 2026 saat 16.38 TSİ. Her koşulda beş eşleştirilmiş sentetik oyuncu. Adaptif koşulda sekiz gerçek LingDT Decision isteği.

| Ölçüm | Önce · Sabit 3 | Ek · Sabit 5 | Sonra · Adaptif |
|---|---:|---:|---:|
| Dengeli meydan okuma · denenen görevler | %48,0 (12/25) | %57,1 (12/21) | %52,0 (13/25) |
| Dengeli meydan okuma · planlanan görevler | %40,0 (12/30) | %40,0 (12/30) | %43,3 (13/30) |
| Gönüllü oyuncu kaybı | %20 (1/5) | %0 (0/5) | %20 (1/5) |
| Tamamlama | %60 (3/5) | %20 (1/5) | %60 (3/5) |
| Canı biten oyuncu | 1 | 4 | 1 |
| Ortalama canlı API karar süresi | — | — | 1.892,0 ms |

Adaptif koşulda dengeli meydan okuma sabit orta seviyeye göre 4 yüzde puan yükseldi. Gönüllü ayrılma aynı kaldı. Sabit zor koşulda dört oyuncu canlarını tüketti. Denenen görev paydası küçüldüğünde %57,1 olan oran, planlanan görevler üzerinden %40,0 oldu.

## Çalıştırma

**Terminal demosu:** `ruby uygulama.rb` terminalde açılır ve seçimleri klavyeden alır. **Tarayıcı sunumu:** `ruby cyber_web.rb` yerel sunucuyu başlatır. Ardından [http://localhost:4568](http://localhost:4568) adresini tarayıcıda aç.

Ruby 3.4 ve ücretsiz OpenRouter anahtarıyla proje klasöründe çalıştır.

```sh
ruby uygulama.rb
ruby simulate.rb
```

PowerShell’de daha önce Windows kullanıcı ortamına kaydedilmiş anahtarı bu terminale aktarabilirsin.

```powershell
$env:OPENROUTER_API_KEY = [Environment]::GetEnvironmentVariable('OPENROUTER_API_KEY', 'User')
ruby -v
ruby uygulama.rb
```

`ruby -v` farklı bir sürüm gösterirse Ruby 3.4 kurulumundaki `ruby.exe` dosyasını doğrudan çalıştır. Canlı derste `1` ile adaptifi seç. Gösterim için ilk iki göreve yanlış cevap verip modelin üçüncü görev parametrelerini nasıl değiştirdiğini göster. `3`, kayıtlı deney sonuçlarını API çağrısı olmadan açar. `/q` ile operasyondan ayrılabilirsin.

## Yapamadıklarım

Gerçek oyuncularla kullanıcı araştırması yapılmadı. Meydan okuma ve gönüllü ayrılma sentetik göstergelerdir. Beş eşleştirilmiş koşu, istatistiksel anlamlılık veya gerçek oyuncu tutundurma iddiasına temel oluşturmaz. Model etiketleri gözlenen oyun davranışının operasyonel özetleridir. %70 güven eşiği uygulama tercihidir ve etiketler psikolojik olarak kalibre edilmedi. Ağ gecikmesi canlı oyunun akışını etkileyebilir. Terminal ekran temizliği desteklenmediğinde kod geçmişte görülebilir.

## Sunum arayüzü

```sh
gem install webrick --no-document
ruby cyber_web.rb
```

[http://localhost:4568](http://localhost:4568) adresini aç. **Sunum modu** görev metnini ve gösterge değerlerini büyütür. Tarayıcıdaki görevler, terminalle aynı Ruby oyun motorunu kullanır. Canlı model gecikmesi **System 1** panelinde, 13 Aralık tarihli kayıtlı deney ise **Denge deneyi** bölümünde görünür. Karar API anahtarı Ruby sunucusunda kalır.

## Oyun ve uygulanan TRIZ

Üç canla altı görevi tamamlamaya çalış. Tek numaralı görevler sentetik örüntü, çift numaralı görevler kısa süre gösterilen kurgusal erişim kodudur. Doğru ve zamanında yanıt 100 XP getirir. Yanlış ya da geç yanıt bir can götürür. Kod ezberleme süresi cevap süresine katılmaz.

| Seviye | Unvan | Örüntü | Kod | Hedef |
|---|---|---:|---:|---:|
| 1 | Recruit | 3 | 3 | 15 s |
| 2 | Analyst | 4 | 4 | 12 s |
| 3 | Defender | 5 | 5 | 10 s |
| 4 | Specialist | 6 | 6 | 8 s |
| 5 | Elite | 7 | 8 | 6 s |

[Görev üretimi](lib/adaptive/challenges.rb) zorluk matrisini uygular. [Oyun motoru](lib/adaptive/game.rb) son iki görevin doğruluğunu, sürelerini, hedefe göre normalize sürelerini, serileri, kalan canı, görev sayısını ve varsa son değişikliği modele iletir. [Karar denetleyicisi](lib/adaptive/difficulty_controller.rb) geçerli dağılımda `bored` için bir seviye artırır, `overwhelmed` için bir seviye azaltır, `flow` için korur. `other`, düşük güven veya API hatasında mevcut seviye korunur. Kullanılan ücretsiz rota `antdigital/lingdt-decision-fast-1.0:free`, gözlenen model kimliği `antdigital/lingdt-decision-fast-1.0-20261126`. Süre uçtan uca ölçülen API gecikmesidir. [Model ve fiyatlandırma](https://openrouter.ai/antdigital/lingdt-decision-fast-1.0:free)

## Deney ayrıntısı

[Simülatör](lib/adaptive/simulator.rb), her profil ve görev için eşleştirilmiş iki rastgele değer kullanır. Yetenek ve zorluk 1–5 ölçeğindedir. Uygun görev, `zorluk − yetenek` farkı 0 veya 1 olan görevdir. Başarı olasılığı `0,92 − 0,17 × max(fark, 0)` ve sınırları 0,18–0,98. Süreyi profil hızı, aynı seed’li süre girdisi, zorluk farkı ve görev türü belirler. Çok kolay görevlerde sabır yükü 0,86, çok zor görevdeki kayıpta 1,22, diğer kayıplarda 0,75 artar. Başarılı görev 0,45 azaltır. Profil eşiği aşıldığında oyuncu gönüllü ayrılır. Bu davranış kuralları üç koşulda da aynıdır. Model yalnızca gözlenebilir telemetriyi alır.

| Profil · seed | Sabit orta meydan okuma / kayıp | Sabit zor meydan okuma / kayıp | Adaptif meydan okuma / kayıp |
|---|---:|---:|---:|
| Başlangıç A · 211 | %0 / %0 | %0 / %0 | %33,3 / %0 |
| Başlangıç B · 307 | %100 / %0 | %0 / %0 | %100 / %0 |
| Orta · 419 | %100 / %0 | %0 / %0 | %100 / %0 |
| İleri A · 523 | %0 / %0 | %100 / %0 | %0 / %0 |
| İleri B · 631 | %0 / %100 | %100 / %0 | %0 / %100 |
| Koşu oranlarının ortalaması | %40 / %20 | %40 / %0 | %46,7 / %20 |

İlk tablodaki meydan okuma oranları tüm görevleri ortak paydada toplar. Bu tablodaki ortalamada her koşu eşit ağırlıktadır. Başlangıç A’nın adaptif oyununda üçüncü görev 3’ten 2’ye düştü ve uygun banda girdi. Beş adaptif koşunun biri gönüllü ayrılma, biri can tükenmesi, üçü tamamlama ile sonlandı. Deney kaydında bir **Hiçbiri** sonucu ve sıfır API hatası bulunuyor. [Koşular (CSV)](results/runs.csv) · [Kararlar, görevler ve özet (JSON)](results/summary.json)

### Gerçek terminal çıktısı

İki bilinçli yanlış girdinin kullanıldığı 13 Aralık canlı terminal denemesinden.

```text
SYSTEM 1 / DIFFICULTY ANALYSIS
Sıkıldı: 0.05%
Akışta: 0.02%
Bunaldı: 96.62%
Hiçbiri: 3.31%
API karar süresi: 2050.0 ms
Model kararı: Bunaldı
TRIZ #15 Dinamiklik + #23 Geri besleme
Seviye 3 [örüntü 5, kod 5, 10 s] → 2 [örüntü 4, kod 4, 12 s]

THREAT PATTERN 3/6
Zorluk 2/5 · Analyst | Can 1/3 | XP 0
Hedef: 12 s | Çıkmak için /q
Harfler +1, rakamlar +1 ilerler. Z → A ve 9 → 0.
F1  G2  H3  I4  ?
```

### Testler ve TRIZ kaynakları

```sh
ruby -Itest -e "Dir.glob('test/**/*_test.rb').sort.each { |f| require_relative f }"
```

Ruby 3.4.13 doğrulaması 39 test, 587 assertion, 0 failure ve 0 error. Mevcut Production Panic testleri bu çalıştırmaya dahildir.

- Dr. Nurettin Şenyer. YZM379 Ödev Uzatması ve Ruby Cookbook, 7 Aralık 2026. Vaka ve değerlendirme ölçütleri.
- K. Rea. *TRIZ and Software — 40 Principle Analogies*, 2001. [Eylül bölümü](https://metodolog.ru/triz-journal/archives/2001/09/e/index.htm), [Kasım bölümü](https://metodolog.ru/triz-journal/archives/2001/11/e/index.htm)
- D. Mann. *TRIZ For Software?*, 2004. [The TRIZ Journal arşivi](https://www.metodolog.ru/triz-journal/archives/2004/10/04.pdf)

---

# Önceki ödev · Production Panic

**TRIZ-Based Engineering Decision Game**

Halide Ceyda Sarıçelik · Yazılım Mühendisliği, Samsun Üniversitesi

*Every solution creates a new problem.*

Production Panic, bir üretim sistemi olayında aldığın kararları ücretsiz bir System 1 modelinin olasılıklarıyla karşılaştıran Türkçe bir Ruby terminal oyunudur. Beş hazır simülasyondan birini seçebilir, kendi problemini yazabilir ve aynı oturumda birden fazla tur oynayabilirsin.

System 1 modeli, tanımlı adaylar arasında hızlı bir karar verir. TRIZ, bu kararın dayandığı çelişkiyi görünür kılar. Oyun, model çalışırken düşünme süresini sana bırakır ve sonucu ancak turun sonunda gösterir. Uygun seçenek bulunmadığında karar ertelenir.

## Kurulum ve çalıştırma

1. Ruby 3.4 kullan. `ruby -v` ile sürümü kontrol et. Windows için RubyInstaller kullanılabilir. [Ruby kurulum belgeleri](https://www.ruby-lang.org/en/documentation/installation/)
2. Ücretsiz bir OpenRouter hesabında bir API anahtarı oluştur. Proje sabit iki ücretsiz model kimliği kullanır ve ücretli modele geçiş yapmaz. [OpenRouter anahtarları](https://openrouter.ai/keys)
3. Anahtarı terminal oturumunda tanımla. Serbest niyet kullanıyorsan metnin OpenRouter’a gönderileceğini göz önünde bulundur ve örnek verilerle çalış.

**PowerShell**

```powershell
$secret = Read-Host 'OpenRouter API anahtarı' -AsSecureString
$env:OPENROUTER_API_KEY = (New-Object System.Net.NetworkCredential('', $secret)).Password
$secret.Dispose()
Remove-Variable secret
ruby yenilik.rb
# Oturumu temizlemek için
Remove-Item Env:OPENROUTER_API_KEY
```

**Bash**

```bash
read -rs -p 'OpenRouter API anahtarı: ' OPENROUTER_API_KEY
printf '\n'
export OPENROUTER_API_KEY
ruby yenilik.rb
# Oturumu temizlemek için
unset OPENROUTER_API_KEY
```

Anahtarı `.env`, kaynak kod, komut geçmişi veya Git’e yazma. Ruby istemcisi anahtarı `ENV.fetch` ile okur ve API hata gövdelerini terminale basmaz. Her menüde `0` ile çıkabilirsin. Renkleri kapatmak için `NO_COLOR` tanımla.

### VS Code’da örnek tur

Proje klasörünü VS Code’da aç ve **Terminal → New Terminal** komutuyla bir terminal başlat. Ruby 3.4’ü `ruby -v` ile doğruladıktan ve anahtarı tanımladıktan sonra `ruby yenilik.rb` çalıştır. Her seçimden sonra Enter’a bas.

1. `1` — Server on Fire
2. `1` — Performans
3. `1` — Kaynak tüketimi
4. `1` — Sınırlı önbellek
5. Karneyi gördükten sonra `0` — Çıkış. Tekrar oynamak için menüden yeni bir senaryo seçebilirsin.

### Ağsız testler

```sh
ruby -Itest -e "Dir.glob('test/**/*_test.rb').sort.each { |f| require_relative f }"
```

Minitest Ruby 3.4 dağıtımında bulunmuyorsa `gem install minitest` çalıştır. Testler anahtar ve internet erişimi gerektirmez.

## Optional Web Interface

Web Edition, aynı senaryo verilerini, TRIZ matrisini, ücretsiz Decision API istemcisini ve puanlamayı kullanan yerel bir sunum arayüzüdür. Önce yukarıdaki gibi `OPENROUTER_API_KEY` değişkenini tanımla. Ruby 3.4 terminalinde şunları çalıştır.

```sh
gem install webrick --no-document
ruby web.rb
```

Tarayıcıda [http://localhost:4567](http://localhost:4567) adresini aç. Sunucu yalnızca `127.0.0.1` üzerinde dinler. WEBrick, web arayüzünün tek ek bağımlılığıdır. Terminal sürümü için `ruby yenilik.rb` kullan.

Windows’ta PATH farklı bir Ruby’ye işaret ediyorsa komutları Ruby 3.4 çalıştırılabilir dosyasıyla çalıştır. PowerShell’de `$ruby34` değişkenini kurduğun Ruby 3.4’ün `ruby.exe` yoluna ayarladıktan sonra `& $ruby34 -S gem install webrick --no-document` ve `& $ruby34 web.rb` komutlarını kullanabilirsin.

Örnek turda **Server on Fire → Performans → Kaynak tüketimi → Sınırlı önbellek** seç. Model kararları tamamlanan turun karnesinde görünür. Karne üç aşamanın olasılıklarını, gerçek çağrı sürelerini ve tarihli benchmark kaydını gösterir. Sunucuyu durdurmak için terminalde Ctrl+C’ye bas.

## Oyun akışı ve mimari

1. **Problem.** Model ve oyuncu, beş iyileştirme hedefi ile `other` arasından seçim yapar.
2. **Çelişki.** Önceki oyuncu seçimiyle birlikte hangi özelliğin zarar görebileceği değerlendirilir. Aynı özelliği ifade eden adaylar elenir.
3. **TRIZ çözümü.** Matris, hedef ve çelişki çiftine göre mühendislik çözümleri sunar. Örneğin performans ve bellek çelişkisinde kapasite sınırı, TTL ve geçersizleştirme kullanan bir önbellek adaydır.
4. **Karne.** Oyuncunun olasılığı, modelin ilk iki tercihi, ceza, puan, her çağrının süresi, mühendislik unvanı, seçilen TRIZ prensibi ve yeni risk gösterilir.

`yenilik.rb` oyunu başlatır. `lib/game.rb` menüleri ve turları yönetir. `data/scenarios.json` senaryoları, `lib/triz_matrix.rb` adayları ve eşlemeleri, `lib/scorecard.rb` puanı içerir. `lib/decision_client.rb`, `Net::HTTP` ile OpenRouter Decisions API’yi çağırır. `benchmark.rb` ve `lib/latency_benchmark.rb` hız karşılaştırmasını yapar.

Her aşamada işçi thread, terminal seçimiyle eşzamanlı API isteği yapar. Model menüdeki açıklamaların aynısını ve önceki aşamalarda yapılan seçimleri görür. Mevcut seçim istek gövdesine girmez. Hatalı terminal girişi aynı istekle yeniden sorulur. OpenRouter, `choice` yanıtında adaylara göre olasılık döndürür. Oyunda kullanılan LingDT modeli, Jev ile aynı Decisions API biçimini kullanır. [Karar API şeması](https://openrouter.ai/docs/guides/features/decisions-schema), [Ücretsiz LingDT](https://openrouter.ai/antdigital/lingdt-decision-fast-1.0:free)

### TRIZ prensipleri

Oyun, Altshuller’in buluş prensiplerini yazılım kararlarına uyarlayan bir matris kullanır. Örneğin önbellekleme 10 numaralı Preliminary Action, kontrollü paralelleştirme 1 numaralı Segmentation, circuit breaker 11 numaralı Beforehand Cushioning, asenkron kuyruk 24 numaralı Intermediary ile eşleştirilir. Havuz ayrıca 3 numaralı Local Quality, 15 numaralı Dynamics, 23 numaralı Feedback ve 35 numaralı Parameter Changes prensiplerini kullanır. Prensip adları kaynaklar arasında farklı çevrilebilir. [Altshuller Vakfı, 40 buluş prensibi](https://altshuller.ru/world/eng/technique1.asp), [ImperialX, İngilizce prensip adları](https://courses.edx.org/assets/courseware/v1/5e98540040c542d937cfe34071e42ce2/asset-v1%3AImperialX%2BCTT102%2B2T2019%2Btype%40asset%2Bblock/The_40_Principles_of_TRIZ.pdf)

### Modelle Karar Uyum Puanı

Her aşama 10 puandır. Ceza `10 × (p_max − p_user)`, aşama puanı `10 − ceza` olarak hesaplanır. Model en iyi adaya %80, seçtiğin adaya %15 verirse ceza 6,50 ve aşama puanı 3,50 / 10 olur. Eşit olasılıklı tercihler eşit puan alır. Yuvarlama yalnızca ekranda yapılır.

Toplam puan 0–30 arasındadır. Unvan eşikleri 27 Incident Commander, 23 Senior SRE, 18 System Engineer ve 12 Junior Engineer’dır. 12 altı Debugging Intern unvanını alır. Puanın ölçtüğü şey modelle uyumdur. Model yanılabilir ve sağlayıcının verdiği olasılıkların bu senaryolardaki kalibrasyonu deneyle doğrulanmamıştır.

### Fail-closed

Oyuncu `other` seçtiğinde, model `other` seçeneğine en yüksek olasılığı verdiğinde (eşitlik dahil) veya çift matriste desteklenmediğinde tur puansız kapanır. Menüden yeni bir niyet girilebilir. Geçersiz veya eksik dağılım, tanımsız aday, ağ/HTTP hatası ve zaman aşımı da puansız kapanışa yol açar. Uygulama tam aday kümesini ve sonlu, 0–1 aralığında değerleri doğrular. Toplamda yuvarlama için ±0,01 tolerans vardır ve değerler yeniden ölçeklenmez. HTTP isteği en fazla 20 saniye sürer. Otomatik tekrar sınırlaması sıfırdır.

## Canlı gecikme karşılaştırması

```sh
ruby benchmark.rb
ruby benchmark.rb --smoke
```

Benchmark, Server on Fire senaryosunun aynı niyet, bağlam ve adaylarıyla `antdigital/lingdt-decision-fast-1.0:free` ile `baidu/ernie-5.5-flash-preview:free` modellerini sırayla çağırır. Varsayılan komut model başına üç, `--smoke` bir istek gönderir. Decision sonucu bir olasılık dağılımıdır. Generative LLM’den seçenek kimliği ve tek cümle gerekçe istenir. [ERNIE 5.5 Flash Preview model sayfası](https://openrouter.ai/baidu/ernie-5.5-flash-preview:free)

Monotonik saatle ağ, sağlayıcı ve yanıt doğrulaması dahil uçtan uca süre ölçülür. Başarılı karşılaştırma tarih, gerçek model kimlikleri ve tekil süreleri Git dışında tutulan `benchmark_results.json` dosyasına yazar. Karne varsa geçerli yerel kaydı kullanır. Yeni klonda veya yerel kayıt okunamadığında, depodaki [6 Aralık 2026 ölçümünü](data/benchmark_history.json) **Geçmiş ölçüm** etiketiyle ve UTC tarihiyle gösterir. Geçmiş özeti görüntülemek ek API çağrısı yapmaz. Karşılaştırma ağ koşullarına, sağlayıcı yüküne, küçük örnekleme ve farklı çıktı biçimlerine duyarlıdır.

**Canlı Decision doğrulaması.** 6 Aralık 2026’da Ruby 3.4.13 ile yapılan tek problem isteği, `antdigital/lingdt-decision-fast-1.0-20261126` modelinden **2.634,0 ms** içinde geçerli bir dağılım aldı. Model performans adayına %99,70 verdi.

**Canlı benchmark, 6 Aralık 2026 saat 20.35 (TSİ).** Her model için üç HTTP 200 yanıtı alındı.

- **LingDT Decision** (`antdigital/lingdt-decision-fast-1.0-20261126`). 1.066,0 ms, 1.706,8 ms ve 2.800,6 ms. Ortalama **1.857,8 ms**.
- **ERNIE Flash** (`baidu/ernie-5.5-flash-preview:free`). 1.668,6 ms, 1.548,8 ms ve 1.874,1 ms. Ortalama **1.697,2 ms**.

Bu koşuda Decision API ortalaması 160,6 ms daha yüksekti. Sonuç, bu görev ve bağlantı koşullarındaki üçer uçtan uca isteği kapsar.

## Fortune 500 araştırması

### Fortune 500 şirketi: Workday

Workday, ABD’deki şirketleri gelire göre sıralayan 2026 Fortune 500 listesinde **430. sırada** yer alır. [Fortune 500 listesi](https://fortune.com/ranking/fortune500/)

### Çözülen iş problemi

Çalışanlar izin istemek, toplantı planlamak veya bordroyu kontrol etmek için farklı menülere ve ekranlara gider. Workday, 13 Ekim 2026’da Sana’yı yeni Workday Home deneyimi olarak duyurdu. Sana, doğal dille ifade edilen iş için ilgili arayüzü açarak kullanıcıyı doğrudan işleme götürür. [Workday duyurusu](https://en-gb.newsroom.workday.com/2026-10-13-Sana-Is-the-New-Workday-Home-A-Dynamic-Agentic-Experience-Built-to-Finish-the-Work%2C-Not-Just-Answer-Questions)

### Jev entegrasyonu

Workday, dinamik arayüzün TypeSafe Jev tarafından desteklendiğini açıklıyor. İzin isteği bir tarih seçici açabiliyor. Bordro sorusu bir kartla karşılanabiliyor. The New Stack, Workday’in basın gösteriminde Jev’in önceden tasarlanmış bileşenler arasından seçim yaptığını aktarıyor. [Workday duyurusu](https://en-gb.newsroom.workday.com/2026-10-13-Sana-Is-the-New-Workday-Home-A-Dynamic-Agentic-Experience-Built-to-Finish-the-Work%2C-Not-Just-Answer-Questions), [The New Stack teknik haberi](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/?p=22840225)

### Neden System 1?

Ekrandaki bileşeni seçmek, izin verilen adaylardan birini belirleme görevidir. Workday’in yapay zekâ yöneticisi Joel Hellermark, arayüzü baştan üreten yaklaşımın yavaş kaldığını ve ekibin tasarım sistemindeki parçaları Jev’e sunduğunu açıkladı. OpenRouter’ın Jev açıklamasında bu tür seçimler, uygulamanın tanıdığı anahtarlarla ve aday olasılıklarıyla temsil edilir. Yapılandırılmış çıktı, serbest metni ayrıştırma ihtiyacını azaltır. Workday duyurusu bu karar için karşılaştırmalı bir süre ölçümü yayımlamıyor. [The New Stack teknik haberi](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/?p=22840225), [OpenRouter Jev teknik açıklaması](https://openrouter.ai/blog/insights/what-is-jev/)

### Mühendislik trade-off değerlendirmesi

Dinamik arayüz gezinmeyi kısaltabilir. Kullanıcının aynı niyette farklı ekranlarla karşılaşması veya yanlış bileşenin açılması ise öngörülebilirliği azaltabilir. Bu riskler proje kapsamında yapılan mühendislik çıkarımlarıdır. Örneğin izin formu açıldığında tarihi ve işlemi kullanıcıya onaylatmak, yanlış seçimin etkisini sınırlayabilir.

### Kaynakça

- [Fortune, 2026 Fortune 500 sıralaması](https://fortune.com/ranking/fortune500/)
- [Workday, Sana ve Workday Home duyurusu, 13 Ekim 2026](https://en-gb.newsroom.workday.com/2026-10-13-Sana-Is-the-New-Workday-Home-A-Dynamic-Agentic-Experience-Built-to-Finish-the-Work%2C-Not-Just-Answer-Questions)
- [The New Stack, Workday ve TypeSafe Jev uygulaması, 13 Ekim 2026](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/?p=22840225)
- [OpenRouter, TypeSafe Jev karar modeli ve Choice olasılıkları](https://openrouter.ai/blog/insights/what-is-jev/)

## Örnek terminal çıktısı

Uygulamanın Ruby 3.4 ile çalıştırılan başlangıç ve çıkış ekranı.

```text
PRODUCTION PANIC · ENGINEER vs SYSTEM 1
Every solution creates a new problem.
Ücretsiz karar modeli: antdigital/lingdt-decision-fast-1.0:free

Senaryonu seç
[1] Server on Fire
[2] Cloud Bill Nightmare
[3] Security Lockdown
[4] AI Code Avalanche
[5] Midnight Outage
[6] Kendi problemini yaz
[0] Çıkış
Seçim: Oyun kapandı.
```

Server on Fire senaryosunda Ruby 3.4.13 ile oynanan gerçek turun tam karnesi.

```text
INCIDENT REPORT
Model: antdigital/lingdt-decision-fast-1.0-20261126

01 / Problem
Sen: Performans (%99.70)
Model 1: Performans (%99.70)
Model 2: Geliştirme hızı (%0.29)
Ceza 0.00 | Puan 10.00/10 | API 1311.8 ms

02 / Çelişki
Sen: Kaynak tüketimi (%89.14)
Model 1: Kaynak tüketimi (%89.14)
Model 2: Kullanılabilirlik (%7.09)
Ceza 0.00 | Puan 10.00/10 | API 1842.7 ms

03 / TRIZ çözümü
Sen: Sınırlı önbellek (%16.96)
Model 1: Lazy loading (%68.20)
Model 2: Sınırlı önbellek (%16.96)
Ceza 5.12 | Puan 4.88/10 | API 1696.2 ms

Modelle Karar Uyum Puanı
24.88/30 | Toplam ceza 5.12 | Senior SRE
Decision API: toplam 4850.7 ms | ortalama 1616.9 ms
Benchmark 2026-12-06T17:35:21Z | Decision antdigital/lingdt-decision-fast-1.0-20261126: ort. 1857.8 ms (n=3) | Generative LLM baidu/ernie-5.5-flash-preview:free: ort. 1697.2 ms (n=3)
TRIZ: 10 — Preliminary Action
Yeni risk: Eski veri veya yanlış geçersizleştirme.
Bu puan, seçilen modelin kararlarıyla uyumu gösterir. Model yanılabilir.
```

Serbest niyetle yapılan ayrı bir canlı denemede model `other` seçti. Oyun turu puansız kapatıp senaryo menüsüne döndü.
