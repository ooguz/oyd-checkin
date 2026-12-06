# OYD Check-in (mobil) — Tasarım

Tarih: 2026-12-06
Durum: Taslak (builder check sonrası güncellendi), onay bekliyor
Çalışma adı: **OYD Check-in** (uygulama/paket adı ileride değişebilir)

## 1. Amaç ve neden

Etkinliklerde check-in masasında **laptop taşımadan**, yalnızca bir telefon ve bir NIIMBOT B1 etiket yazıcısıyla çalışmak.

Bugün bu iş masaüstü uygulaması [ooguz/niimbot-printer](https://github.com/ooguz/niimbot-printer) (Python/wxPython, GPL-3.0) ile yapılıyor: USB barkod okuyucu bilet secret'ını yazar → Pretix `checkinrpc/redeem` → B1'e **USB seri** üzerinden isim etiketi basılır → JSONL log. Mobil uygulama bu akışı telefona taşır; yazıcıya **Bluetooth (BLE)** ile bağlanır, bileti **telefon kamerasıyla** okur.

Uygulamayı **gönüllüler kendi telefonlarına** kuracak (Android ve iOS).

## 2. Hedefler

1. Android ve iOS'ta çalışan tek kod tabanlı uygulama (Flutter).
2. Pretix'e **cihaz kaydı** (device provisioning) ile bağlanma: Pretix panelinde oluşturulan cihazın QR'ı okutulur, uygulama kendine ait token alır.
3. Kamera ile sürekli QR tarama → `redeem` → başarılıysa B1'e BLE ile etiket basma.
4. Sorunlu durumlar:
   - **Zaten check-in yapılmış bilet** (`already_redeemed`): "Zaten giriş yapmış, yine de bas?" onayı; onaylanırsa etiket basılır (yeni check-in yapılmaz).
   - **QR'ı olmayan katılımcı**: isim / sipariş kodu / e-posta ile Pretix'te **arama**, sonuçtan seçip check-in + baskı.
   - **Kayıtsız kişi**: Pretix'e hiç dokunmadan **elle isim yazıp basma** (masaüstündeki "manual" mod).
5. "Tekrar bas": son basılan etiketi yeniden bas (yazıcı sıkıştı, kopya gerekti vb.).
6. Basmadan önce metni gösterip onaylatma (ayarlanabilir; masaüstündeki "verify before print" ile aynı: salt okunur gösterim, "Düzenle" ile değiştirilebilir, "İptal" baskıyı atlar — check-in Pretix'te zaten kayıtlıdır).
7. Etiket görünümü masaüstüyle **aynı**: 384×240 px, 1-bit, Bitter 600, ortalanmış, sığana kadar küçülen font, satır kaydırma, alttan 32 px güvenlik payı.
8. Yerel JSONL baskı logu, paylaş menüsüyle dışa aktarılabilir.
9. Arayüz Türkçe ve İngilizce (cihaz diline göre).
10. **Okuma kaynağı seçeneği:** kamera (varsayılan) veya **dahili/harici okuyucu** (klavye gibi çalışan okuyucular: Zebra gibi el terminallerinin dahili okuyucusu, Bluetooth HID okuyucular). Bkz. §7.11.

## 3. Kapsam dışı (ilk sürüm)

- **Çevrimdışı check-in.** İlk sürüm yalnızca çevrimiçi çalışır; ağ yoksa açık bir hata gösterir. (Bkz. §6.3 — mimari buna hazır olacak.)
- USB-OTG ile yazıcı bağlantısı (Android).
- B1 dışındaki NIIMBOT modelleri (protokol katmanı genişletilebilir yazılır ama yalnızca B1 test edilir).
- Pretix check-in **soruları** (`questions_supported: false`; `incomplete` dönerse açıklayıcı hata).
- Zebra DataWedge Intent API ve okuyucu üreticilerine özel SDK'lar (yalnızca klavye-gibi giriş desteklenir).
- Logo, QR veya çok alanlı serbest tasarımlı rozet düzeni (yalnızca şablonlu metin).
- Masaüstü uygulamasıyla kod paylaşımı.

## 4. Anti-hedefler (teknik olarak çalışsa bile başarısızlık sayılır)

- Organizatör seviyesinde API token'ının gönüllü telefonlarına dağıtılması.
- Kuyruk oluşturacak kadar yavaş akış: okutma → etiket elde, iyi ağda **~3–4 sn** üstüne çıkmamalı.
- Sessiz başarısızlık: check-in yapıldığı halde etiket basılmaması ya da basıldığı halde check-in'in yapılmaması durumunu görevlinin **fark etmemesi**. Her sonuç ekranda net (yeşil/kırmızı + metin + titreşim) görünmeli; check-in başarılı ama baskı başarısızsa bu ayrı ve belirgin bir durumdur, "Tekrar bas" ile çözülür.
- Yazıcı bağlantısı koptuğunda uygulamanın yeniden başlatılmasını gerektirmesi.

## 5. Kısıtlar

- **iOS'ta USB seri yok** → yazıcı bağlantısı BLE olmak zorunda. Android'de de BLE kullanılır (tek yol).
- Bir B1 aynı anda **tek bir** telefona BLE ile bağlanabilir → her masa = bir telefon + bir B1.
- Apple Developer ve Google Play hesapları mevcut. Dağıtım: TestFlight / App Store, Play (dahili test / yayın). Android için ayrıca doğrudan APK.
- Pretix sürümü: `checkinrpc/redeem` ve `checkinrpc/search` uç noktalarını destekleyen güncel bir Pretix (OYD'nin kendi kurulumu, örn. `https://kayit.oyd.org.tr`). Kesin sürüm test etkinliğinde doğrulanır.
- **Sunucu tarafı gereksinim:** Pretix'te oluşturulan cihazın güvenlik profili hem check-in (redeem) hem **arama**ya izin vermeli (sipariş verisini gizleyen / kiosk tipi profiller aramayı engeller). Kurulum talimatında hangi profilin seçileceği yazılır; arama yetkisi yoksa uygulama Ara ekranında bunu açıkça söyler, çökmez.
- Etiket: B1, 203 dpi, 384 px baskı kafası; varsayılan 384×240 px (genişlik 8'in katı, ≤ 400).

## 6. Yaklaşım

### 6.1 Değerlendirilen yaklaşımlar

| # | Yaklaşım | Artı | Eksi | Karar |
|---|----------|------|------|-------|
| 1 | **Flutter + protokolün Dart'a portu** (`flutter_blue_plus`, `mobile_scanner`, Flutter canvas ile render) | Android + iOS tek kod; native BLE | B1 BLE protokolü ve zamanlamaları yeniden test edilmeli | **Seçildi** |
| 2 | PWA + niimbluelib (Web Bluetooth) | En hızlı; hazır, denenmiş kütüphane | iOS'ta Web Bluetooth yok → iOS tamamen dışarıda; Android'de yalnızca Chrome | Reddedildi (iOS hedefi) |
| 3 | Flutter + WebView içinde niimbluelib | Kütüphane yeniden kullanılır | WebView'da Web Bluetooth yok, BLE yine native köprü ister; JS + Dart iki dil | Reddedildi |

React Native / Kotlin Multiplatform, Flutter'a göre bu iş için bir avantaj sağlamadığından elendi.

### 6.2 B1 BLE protokolü — referanslar ve bilinenler

İki çalışan referans var:

- **Masaüstü `printer.py`** (niimctl türevi, USB seri, sahada test edilmiş): komut sırası, NAK yeniden denemeleri, çok kopya zamanlamaları.
- **[MultiMote/niimbluelib](https://github.com/MultiMote/niimbluelib)** (MIT, TypeScript): `B1PrintTask`, BLE istemcisi (`bluetooth_impl.ts`), paket üreticisi.

Bilinenler:

- Çerçeve USB ile aynı: `55 55 | cmd | len | payload | xor(cmd,len,payload) | AA AA`.
- B1 komut sırası (niimbluelib `B1PrintTask` ile `printer.py` uyumlu):
  `0x21 yoğunluk` → `0x23 etiket tipi` → `0x01 PrintStart (7 bayt: u16 toplamSayfa, 00 00 00 00, renk)` → `0x03 PageStart` → `0x13 SetPageSize (6 bayt: u16 rows, u16 cols, u16 kopya)` → satır verisi (`0x84` boş satır aralığı, `0x85` bitmap satırı) → `0xE3 PageEnd` → durum yoklama (`0xA3`) → `0xF3 PrintEnd`.
- BLE taşıma: yazıcı, servisleri içinde **hem write-without-response hem notify** özelliği olan characteristic'i sunar; komutlar bu characteristic'e yazılır, yanıtlar notify ile gelir. niimbluelib, kısa (16-bit) UUID'li servisleri atlayıp uygun characteristic'i arar; servis UUID filtresi ve isim filtresi `BleDefaultConfiguration` içindedir — Dart portunda aynı keşif mantığı kullanılır.
- Paketler arası bekleme (`packetIntervalMs`) ve tek seferde gönderilen veri boyutu (MTU) BLE'de önemlidir; değerler niimbluelib'den alınıp gerçek cihazda ayarlanır.
- niimbluelib bağlanınca bir "negotiate / printer info" adımı ve heartbeat çalıştırır; B1 için gerekli olup olmadığı geliştirme sırasında doğrulanır.
- Çok kopya: masaüstü kopyaları **tek oturumda**, her kopya için 0x21/0x23/0x01'i NAK gelmeyene dek yeniden deneyerek gönderir. niimbluelib ise `SetPageSize`'daki kopya alanını ve `printStart7b`'deki toplam sayfa sayısını kullanır. İlk tercih: niimbluelib yöntemi (tek sayfa, kopya alanı = N); cihazda kopya kaybı olursa masaüstü yöntemine dönülür.

**Bilinen farklılık — `0x85` satır paketi:** `printer.py` satır başına `u16 satır, u16 siyah piksel sayısı, u16 tekrar=1` gönderir; niimbluelib ise siyah piksel sayısını baskı kafası parçalarına bölünmüş 3 bayt olarak kodlar, `u8 tekrar` kullanır ve aynı ardışık satırları birleştirir. B1 her ikisini de USB'de kabul ediyor görünüyor; BLE için **ilk tercih niimbluelib kodlaması** (BLE için yazılmış ve test edilmiş), sorun çıkarsa `printer.py` kodlaması denenir. Hangisi seçilirse koda ve testlere not düşülür. *(benim kararım)*

**Lisans notu:** niimbluelib MIT; port edilen kod için atıf (`THIRD_PARTY_NOTICES`) eklenir.

### 6.3 Mimari

Katmanlar (Dart paketleri/klasörleri olarak):

```
ui/            Ekranlar (kurulum, tarama, arama, elle baskı, ayarlar, log)
app/           Akış mantığı: CheckinController (okut → redeem → baskı → log)
pretix/        PretixGateway arayüzü + OnlinePretixGateway (HTTP)
               device provisioning, events, checkin lists, redeem, search
printer/       NiimbotTransport (BLE impl) + B1Protocol (paket üretimi/ayrıştırma,
               print task) + PrinterConnectionManager (tara, eşleştir, hatırla, yeniden bağlan)
label/         LabelRenderer (metin → 1-bit 384×240 satır baytları), BadgeTemplate
storage/       SecureStore (cihaz token'ı), Settings, PrintLog (JSONL), sıra numarası
```

- **`PretixGateway` bir arayüzdür.** İlk sürümde tek gerçekleme `OnlinePretixGateway`. Çevrimdışı mod sonradan aynı arayüzün arkasına (yerel veritabanı + senkronizasyon kuyruğu ile) eklenecek; `CheckinController` ve UI değişmeyecek şekilde tasarlanır. Bu sebeple gateway'in dönüş tipleri Pretix JSON'u değil, uygulamanın kendi modelleridir (`RedeemOutcome`, `Attendee`, `SearchResult`).
- **`NiimbotTransport` bir arayüzdür** (`write(bytes)`, `Stream<bytes> notifications`). Gerçek BLE gerçeklemesinin yanında testler için sahte (fake) transport yazılır; ileride USB-OTG eklenecekse buraya eklenir.
- Protokol katmanı saf Dart'tır, Flutter'a bağımlı değildir → birim test edilebilir.

## 7. Davranış

### 7.1 Kurulum (ilk açılış)

1. **Pretix cihazı bağla:** Kullanıcı Pretix panelinde (Organizatör → Cihazlar) cihaz oluşturur; panelin gösterdiği kurulum QR'ı uygulamada okutulur. QR içeriği `{"handshake_version": 1, "url": "...", "token": "..."}` biçimindedir. Uygulama `POST {url}/api/v1/device/initialize` çağırır (donanım/yazılım bilgileriyle), dönen `api_token`, `organizer`, `device_id`, `name` güvenli depoya (`flutter_secure_storage`) yazılır. Sonraki istekler `Authorization: Device <api_token>` başlığıyla yapılır.
   - QR okutulamazsa URL + kurulum token'ı elle de girilebilir.
2. **Etkinlik ve check-in listesi seç:** Cihazın erişebildiği etkinlikler listelenir (`GET /api/v1/organizers/{org}/events/`), ardından seçilen etkinliğin check-in listeleri (`.../events/{event}/checkinlists/`). Bir veya birden çok liste seçilebilir.
3. **Yazıcıyı eşleştir:** Yakındaki NIIMBOT cihazları taranır (isim önekiyle filtrelenmiş, örn. `B1-…`), kullanıcı seçer. Uygulama yazıcının kimliğini hatırlar; sonraki açılışlarda otomatik bağlanır.
4. İsteğe bağlı **deneme baskısı**.

Ayarlardan: "Cihaz bağlantısını kaldır" → `POST /api/v1/device/revoke` (başarısız olsa da yerel token silinir), etkinlik/liste değiştir, yazıcı değiştir.

### 7.2 Ana ekran (tarama)

```
┌──────────────────────────┐
│ ● B1-A3F2 bağlı  OYD 2026│  yazıcı durumu + etkinlik adı
│ ┌──────────────────────┐ │
│ │   [ kamera vizörü ]  │ │  sürekli QR tarama
│ └──────────────────────┘ │
│  ✓ Ada Lovelace          │  son sonuç (yeşil / sarı / kırmızı)
│    basıldı · #42         │
│ [Ara] [Elle] [Tekrar bas]│
│                      [⚙] │
└──────────────────────────┘
```

- Kamera sürekli tarar. Okunan değer, masaüstündeki `normalize_secret` mantığıyla secret'a çevrilir (URL ise `secret`/`p`/`code` parametresi ya da yolun son parçası).
- Aynı secret, sonuç ekranda dururken (≈3 sn) tekrar okunursa **yok sayılır** (çift okutmayı önler). Bir istek sürerken yeni okutma alınmaz.
- Yazıcı bağlı değilse durum çubuğu kırmızıdır; okutma yine yapılabilir mi? → **Hayır**: yazıcı bağlı değilse tarama duraklatılır ve "Yazıcı bağlı değil — yeniden bağlan" gösterilir. (Gerekçe: check-in yapılıp etiket basılamaması anti-hedeftir.) Yazıcı yeniden bağlanınca tarama devam eder.

### 7.3 Check-in akışı

1. `POST /api/v1/organizers/{org}/checkinrpc/redeem/` — gövde: `secret`, `source_type: "barcode"`, `lists`, `nonce` (UUID, ağ hatasında **aynı nonce ile** tekrar denenebilsin diye istek başına bir kez üretilir), `questions_supported: false`.
2. Sonuçlar:
   - `ok` + `require_attention: true` → baskı normal yapılır ama sonuç **sarı** ve "Dikkat: özel bilet" uyarısıyla gösterilir, ek titreşim. *(benim kararım)*
   - `ok` → rozet metni şablondan üretilir → (onay açıksa onay ekranı) → baskı → log → yeşil.
   - `error` + `already_redeemed` → sarı: "**Ada Lovelace** zaten giriş yapmış (saat). Yine de etiket basılsın mı?" → Evet ise yalnızca baskı (log'da `reprint: true`).
   - diğer `error` nedenleri (`invalid`, `canceled`, `unpaid`, `revoked`, `blocked`, `ambiguous`, `rules`, `product`, `unapproved`, `invalid_time`, …) → kırmızı + masaüstündeki tabloya karşılık gelen Türkçe açıklama + varsa `reason_explanation`.
   - `incomplete` → kırmızı: "Bu listede check-in soruları var; uygulama henüz desteklemiyor."
   - Ağ hatası / zaman aşımı → kırmızı "Bağlantı yok"; görevli "Tekrar dene" ile aynı nonce'la yeniden gönderebilir.
3. Check-in **başarılı ama baskı başarısız** → turuncu: "Check-in yapıldı, etiket basılamadı" + "Tekrar bas" belirgin.

### 7.4 Arama

- `GET /api/v1/organizers/{org}/checkinrpc/search/?list=…&search=…` (seçili listelerle). En az 3 karakterden sonra, kısa gecikmeyle (debounce) arar.
- Sonuç satırı: ad, ürün, sipariş kodu, check-in durumu.
- Seçilen kayıt, sonucun `secret`'ıyla aynı §7.3 akışından geçer; `source_type` yine `"barcode"` olur (pretixSCAN da böyle yapar). Arama kaynaklı olduğu yalnızca logda `lookup: "search"` alanıyla belirtilir (QR için `lookup: "scan"`). *(benim kararım)*

### 7.5 Elle baskı (Pretix'siz)

- Çok satırlı metin alanı + canlı etiket önizlemesi + "Bas".
- Pretix'e hiçbir istek yapılmaz. Log'da `source: "manual"`.
- Pretix cihazı bağlanmamış olsa bile çalışır (uygulama yalnızca yazıcıyla da kullanılabilir).

### 7.6 Tekrar bas

Son başarılı (veya basılamamış) etiketin metnini tekrar basar. Pretix'e istek yapmaz. Log'da `reprint: true`.

### 7.7 Rozet şablonu

Masaüstüyle aynı alanlar: `{attendee_name}`, `{company}`, `{order}`, `{item}`; `\n` satır sonu. Varsayılan `{attendee_name}`. Bilinmeyen alan/biçim hatasında yalnızca ad basılır. Ad boşsa "Misafir".
(Pretix'in yeni sürümlerinde `company` alanı pozisyonda doğrudan olmayabilir; `attendee_name_parts` ve fatura adresi gibi alternatif kaynaklar geliştirme sırasında kontrol edilir.)

### 7.8 Etiket render

Masaüstü `renderer.py` algoritmasının birebir portu:

- Beyaz zemin, siyah metin; genişlik 8'in katı.
- Kenar boşluğu 8 px, alt güvenlik payı 32 px.
- Kelime bazlı satır kaydırma; satırlar yatayda ortalı, blok dikeyde (güvenli alan içinde) ortalı.
- Başlangıç font boyutu ayardan (varsayılan 36); sığmazsa 2'şer küçült, alt sınır 8.
- Font: **Bitter 600** (OFL, uygulamaya gömülü); "kalın" seçeneği masaüstündeki gibi.
- Çıktı: her satır `width/8` bayt, MSB-first, 1 = siyah.

Render, Flutter `PictureRecorder`/`Canvas` + `TextPainter` ile yapılır, RGBA → eşik (threshold) ile 1-bit'e çevrilir. Türkçe karakterler (ş, ğ, İ, ı) ve alt uzantılar mutlaka testte bulunur.

### 7.9 Ayarlar

Telefonda saklanır (token hariç düz ayar deposunda; token güvenli depoda):

- Etkinlik, check-in listeleri
- Rozet şablonu, font boyutu, kalın
- Etiket genişlik/yükseklik (varsayılan 384×240), yoğunluk (1–5, vars. 3), etiket tipi (1–3, vars. 1), kopya sayısı (1–99, vars. 1)
- Basmadan önce onayla (vars. kapalı)
- Log tut (vars. açık)
- Yazıcı (eşleştirilmiş cihaz)
- Okuma kaynağı: kamera / dahili okuyucu (vars. kamera)

### 7.10 Log

- Uygulama belge dizininde `print.log` (JSONL), masaüstüyle aynı alanlar: `ts`, `name`, `seq`, `source` (`pretix` | `manual`), `pretix_event_slug`, `pretix_order_code`, `pretix_position_id`, `label_copies`; ek olarak `reprint` (bool), `lookup` (`scan` | `search` | yok), `device_name` (Pretix'teki cihaz adı, `initialize` yanıtından), `printer_name` (B1'in BLE adı, örn. `B1-A3F2`). *(benim kararım)*
- Sıra numarası (`seq`) her başarılı baskıda artar, telefonda saklanır.
- Ayarlarda "Logu paylaş" (sistem paylaş menüsü) ve "Logu temizle".
- Log kişisel veri (isim) içerir → yalnızca uygulamanın kendi alanında tutulur, yedeklemeden hariç tutulması tercih edilir.

### 7.11 Dahili okuyucu (klavye-gibi giriş)

- Ayarlarda **Okuma kaynağı: Kamera / Dahili okuyucu**. Varsayılan kamera.
- Dahili okuyucu seçiliyken kamera açılmaz; vizör yerine "Okuyucu hazır — tetiğe basın" paneli gösterilir. Akışın geri kalanı (redeem, baskı, hata durumları, çift okutma koruması) kamerayla aynıdır.
- Okuyucu kodu klavye tuş vuruşları olarak gönderir ve sonuna **Enter** (veya Tab) ekler. Uygulama tuş vuruşlarını ana ekran en üstteyken (açık diyalog yokken) toplar; tuşlar arası 150 ms'den uzun boşluk tamponu sıfırlar (elle yazımla karışmasın); 4 karakterden kısa girişler yok sayılır.
- Yazıcı bağlı değilken okutulan kod Pretix'e gönderilmez, "Yazıcı bağlı değil" sonucu gösterilir.
- Kurulumdaki Pretix cihaz QR'ı da okuyucuyla okutulabilir.
- Zebra'da tek seferlik DataWedge ayarı gerekir (README'de): uygulama için profil, QR açık, Keystroke output açık, "Send ENTER key" açık, Intent output kapalı.
- Aynı mekanizma iPhone/Android'e bağlı Bluetooth HID okuyucularla da çalışır (ek iş yok, test edilmesi zorunlu değil).

## 8. Platform gereksinimleri

- **Android:** minSdk 23+ (geliştirici kararı); Android 12+ için `BLUETOOTH_SCAN` (`neverForLocation`) ve `BLUETOOTH_CONNECT`; eski sürümlerde konum izni; `CAMERA`.
- **iOS:** `NSBluetoothAlwaysUsageDescription`, `NSCameraUsageDescription` (Türkçe/İngilizce açıklamalarla). Arka planda BLE gerekmez (uygulama ön planda kullanılır).
- Ekran: tarama ekranındayken ekran kapanmaz (wakelock).

## 9. Test ve doğrulama

- **Donanım mevcut:** geliştirme süresince gerçek bir B1, Android telefon ve iPhone var. İş, **BLE spike** ile başlar: B1'e BLE üzerinden tek bir test etiketi basmak (bağlanma, characteristic keşfi, paket aralığı, MTU). Bu çalışmadan diğer katmanlar cihaza bağlanmaz.
- **Protokol birim testleri:** paket üretimi/ayrıştırma; çerçeve ve komut paketleri için `printer.py` / niimbluelib'in ürettiği baytlarla **altın (golden) karşılaştırma**, yalnızca **tek kopya** senaryosu (çok kopya cihazda doğrulanır). `0x85` için seçilen kodlamanın referansı kullanılır.
- **Print task testleri:** sahte transport ile komut sırası, NAK yeniden deneme, zaman aşımı.
- **Render testleri:** örnek metinler için 1-bit çıktının altın görüntülerle karşılaştırılması (Türkçe karakter, uzun isim, çok satır).
- **Pretix testleri:** HTTP katmanı sahte istemciyle; `redeem` sonuç türlerinin hepsinin eşlenmesi; `normalize_secret` ve şablon için masaüstü testlerinin karşılıkları.
- **Cihaz testi (zorunlu, elle):** gerçek B1 ile Android ve iPhone'da: tek baskı, 3 kopya, art arda 20 hızlı okutma, yazıcıyı kapatıp açma (otomatik yeniden bağlanma), uygulamayı arka plana alıp dönme.
- **Pretix test etkinliği** (OYD açacak; geliştiricinin test organizatöründe cihaz oluşturabilmesi gerekir) üzerinde uçtan uca: cihaz kaydı, okutma, zaten okutulmuş, iptal edilmiş sipariş, arama, cihaz iptali.

## 10. Dağıtım

- Kaynak: yeni depo (bu klasör, `oyd-checkin`). Lisans: **GPL-3.0-or-later** (masaüstüyle uyumlu); niimbluelib'den alınan kısımlar MIT atfıyla.
- Android: Play (dahili test → yayın) + GitHub Releases'te APK.
- iOS: **TestFlight yeterli**; App Store yayını ilk sürümün hedefi değil (inceleme riski kritik yoldan çıkarıldı).
- CI (GitHub Actions): test + Android APK derlemesi. iOS derlemesi/imzalama geliştiriciye bırakılmıştır.

## 11. Kullanıcının verdiği kararlar

- Platform: Flutter, Android + iOS; yazıcı bağlantısı yalnızca BLE.
- Çevrimiçi başla, mimariyi çevrimdışına hazır kur (yaklaşım C).
- Pretix'e cihaz kaydı (device provisioning) ile bağlan; telefonlar gönüllülerin kendi telefonları.
- Protokolü Dart'a port et (yaklaşım 1).
- Zaten okutulmuş bilet için "yine de bas?" onayı; isim/sipariş ile arama; Pretix'siz elle isim yazıp basma.
- Dahili okuyucu desteği (elde Zebra Android el terminali var): ayarlardan kamera yerine seçilebilir; klavye-gibi (keystroke) giriş yöntemi.
- App Store ve Play hesapları mevcut; iOS dağıtımı için TestFlight yeterli.
- Geliştirme için gerçek B1, Android ve iPhone mevcut.
- Pretix'te test etkinliği açılacak.

## 12. Benim kararlarım (düzeltilebilir)

- Etiket görünümü ve render algoritması masaüstüyle birebir aynı.
- Yazıcı bağlı değilken tarama duraklatılır (check-in yapılıp etiket basılamaması riskini azaltmak için).
- Çift okutma koruması (~3 sn) ve istek sürerken yeni okutma alınmaması.
- Çok kopya için önce niimbluelib yöntemi (SetPageSize kopya alanı), sorun olursa masaüstü yöntemi.
- Log formatı masaüstüyle uyumlu + `reprint`, `device_name` alanları.
- Arayüz dili TR + EN; Türkçe metinler önce.
- Lisans GPL-3.0-or-later.

## 13. Geliştiriciye bırakılanlar

- State management kütüphanesi (Riverpod, Bloc vb.), klasör içi düzen, navigasyon.
- BLE paket aralığı, MTU/parçalama ve zaman aşımı değerlerinin cihazda ayarlanması.
- Android minSdk, iOS minimum sürüm.
- Görsel tasarım ayrıntıları (renkler, tipografi) — OYD renk şemasına uyum tercih edilir.
- Uygulama kimliği (bundle id / applicationId) ve ikon.
