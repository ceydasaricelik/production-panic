# Production Panic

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
