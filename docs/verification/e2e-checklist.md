# Saha doğrulaması (elle)

Kod tarafı bitti, ama aşağıdakiler gerçek donanım ve Pretix ile **henüz denenmedi**.
Her satırı Android ve iPhone'da ayrı ayrı deneyip sonucu yazın (✓ / ✗ / not).
Bulunan hataları ayrı iş olarak açın.

Hazırlık: Pretix'te test etkinliği (2 ürün, en az 5 sipariş: biri iptal, biri ödenmemiş,
biri "dikkat gerektiren" (`require_attention`) olarak işaretli, biri şirket alanlı),
her telefon için ayrı cihaz kurulum kodu, bir B1 ve etiket rulosu.

## A. Bluetooth / yazıcı (plan Task 4 — önce bunlar)

**Ayarlar → Yazıcı tanı ekranı** üzerinden. "Paylaş" düğmesiyle paket dökümünü saklayın.

| # | Senaryo | Beklenen | Android | iPhone |
|---|---------|----------|---------|--------|
| A1 | Scan | B1 listede görünür | | |
| A2 | Bağlan | Log'da characteristic UUID ve MTU görünür | | |
| A3 | Negotiate | Bir sonuç döner (ya da zaman aşımı — not alın) | | |
| A4 | Print test, kopya 1 | Çerçeve + çapraz desen tam, kaymasız, kesik yok | | |
| A5 | Print test, kopya 3 | 3 etiket | | |
| A6 | Interval 10 → 20 → 5 ms | Hangi değerde sorunsuz? (not alın) | | |

A4/A5 başarısızsa: dökümü paylaşın. Denenecek alternatifler (plan Task 4 Step 5):
çok kopya için masaüstü yöntemi, `0x85` için masaüstü sayaç kodlaması.
Kalıcı değerler `lib/printer/b1_printer.dart` → `PrinterTimings` varsayılanlarına işlenir.

## B. Uçtan uca (plan Task 15)

| # | Senaryo | Beklenen | Android | iPhone |
|---|---------|----------|---------|--------|
| B1 | Cihaz kurulumu QR ile, etkinlik + liste seçimi, yazıcı eşleştirme, deneme baskısı | Her adım geçer | | |
| B2 | Geçerli bilet | Yeşil + etiket; okutmadan etikete süre (hedef ≤ 3–4 sn) | | |
| B3 | Aynı bilet 3 sn sonra | "Zaten giriş yapmış" → Yine de bas → etiket | | |
| B4 | Aynı bilet hemen tekrar (< 3 sn) | Yok sayılır | | |
| B5 | İptal edilmiş / ödenmemiş sipariş | Kırmızı, doğru Türkçe metin | | |
| B6 | `require_attention` bilet | Etiket basılır, sarı "Dikkat: özel bilet" | | |
| B7 | Ara (≥ 3 harf) → seç | Check-in + etiket; log'da `lookup: search` | | |
| B8 | Elle baskı (Pretix'siz) | Etiket; log'da `source: manual` | | |
| B9 | Tekrar bas | Son etiket tekrar, log'da `reprint: true` | | |
| B10 | "Basmadan önce onayla" açık: Düzenle + Bas / İptal | Düzenlenen metin basılır / "baskı atlandı" | | |
| B11 | 20 bileti art arda hızlı okutma | Kaçan ya da çift basılan yok | | |
| B12 | Ayarlar → Kopya 3 | 3 etiket | | |
| B13 | Yazıcıyı kapat | Tarama durur, "Yazıcı bağlı değil"; açınca kendiliğinden bağlanır | | |
| B14 | Baskı sırasında yazıcıyı kapat | Turuncu "Check-in yapıldı, etiket basılamadı" + Tekrar bas | | |
| B15 | Uçak modunda okut | "Bağlantı yok" + Tekrar dene; ağ gelince başarılı, Pretix'te **tek** check-in | | |
| B16 | Pretix'te cihazı iptal et, okut | "Cihaz yetkisi kaldırılmış" + Yeniden kurulum | | |
| B17 | Uygulamayı arka plana al / geri dön | Kamera ve yazıcı toparlanır | | |
| B18 | Logu paylaş | JSONL satırları masaüstü şemasıyla uyumlu | | |
| B19 | Ana ekranda cihaz kurulum QR'ı okut | "Bu bir cihaz kurulum kodu, bilet değil." | | |
| B20 | Aynı adı masaüstü ve mobil uygulamada bas, yan yana koy | Yazı kalınlığı ve boyutu aynı (Bitter 600; kalın: 800) | | |
| B21 | Okutup "zaten girmiş" diyaloğu açıkken bileti kamerada tut | İkinci diyalog açılmaz | | |

## C. Zebra dahili okuyucu (plan Task 16)

README'deki DataWedge ayarı yapıldıktan sonra (özellikle **Send characters as events**),
Ayarlar → Okuma kaynağı → Dahili okuyucu. C2 yalnızca Enter'ı görüyorsa ilk bakılacak ayar budur.

| # | Senaryo | Beklenen | Sonuç |
|---|---------|----------|-------|
| C1 | Kurulum QR'ı okuyucuyla | Cihaz bağlanır | |
| C2 | Geçerli bilet | Yeşil + etiket | |
| C3 | Aynı bilet < 3 sn | Yok sayılır | |
| C4 | "Zaten girmiş" diyaloğu açıkken tetik | Diyalog etkilenmez | |
| C5 | 20 hızlı okutma | Kaçan / çift yok | |
| C6 | Yazıcı kapalıyken tetik | "Yazıcı bağlı değil." | |

## D. Zebra QLn320 (Zebra derlemesi, `--dart-define=OYD_ZEBRA=true`)

Önce README'deki "Zebra QLn320" adımları. Sorun olursa tanı ekranının logunu paylaşın.

| # | Senaryo | Beklenen | Sonuç |
|---|---------|----------|-------|
| D1 | Android'de eşleştirme, sonra yazıcı adımı | "Eşleşmiş Bluetooth cihazları" altında Zebra görünür | |
| D2 | Zebra'yı seç | Bağlanır, test baskısı adımı açılır | |
| D3 | Tanı → Yazıcıyı hazırla | "Yazıcı hazır"; yazıcı kalibrasyon için birkaç etiket ilerletebilir | |
| D4 | Test baskısı | Kart B1'dekiyle aynı görünür | |
| D5 | Ortalama | Yazı etikette ortada; değilse kaydırma ile düzelir (değeri not edin) | |
| D6 | 3 kopya | 3 etiket, tek check-in, log'da `copies: 3` | |
| D7 | Kağıt bitmişken okutma | Turuncu "baskı alınamadı — Zebra: kağıt bitti"; kağıt takınca eski iş **kendiliğinden basılmaz**; "Tekrar bas" basar | |
| D8 | Kapak açıkken okutma | "Zebra: kapak/kafa açık" | |
| D9 | Yazıcıyı kapat/aç | Durum kırmızı → otomatik yeniden bağlanır | |
| D10 | 5+ dk boşta bekle, sonra okut | Uyku modundan sonra da basar (bağlantı düşerse yeniden bağlanır) | |
| D11 | 20 hızlı okutma | Kaçan / çift kart yok | |
| D12 | Zebra el terminalinin dahili okuyucusuyla (C bölümü) | Aynı sonuçlar | |
| D13 | Normal derlemeyi Zebra derlemesinin üstüne kur | Yazıcı adımı açılır, çökme yok | |
| D14 | Yazıcı ZPL modunda değilken bağlan | "Zebra ZPL modunda değil — … Yazıcıyı hazırla" | |
