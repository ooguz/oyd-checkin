# OYD Check-in (mobil) Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gönüllülerin kendi telefonlarında çalışan, Pretix'te check-in yapıp NIIMBOT B1'e BLE ile isim etiketi basan Flutter uygulaması (Android + iOS).

**Architecture:** Saf Dart protokol katmanı (`lib/printer/`) B1 paketlerini üretir ve bir `NiimbotTransport` arayüzü üzerinden gönderir; BLE gerçeklemesi `flutter_blue_plus` ile. Pretix erişimi `PretixGateway` arayüzünün arkasında (ilk sürümde yalnızca `OnlinePretixGateway`). Akış mantığı UI'dan bağımsız `CheckinController` (ChangeNotifier) içinde; ekranlar onu dinler. Harici state-management kütüphanesi yok.

**Tech Stack:** Flutter 3.47 / Dart 3.13, `flutter_blue_plus`, `mobile_scanner`, `http`, `uuid`, `shared_preferences`, `flutter_secure_storage`, `path_provider`, `share_plus`, `wakelock_plus`, `device_info_plus`, `package_info_plus`, `flutter_localizations` + `intl` (gen-l10n), dev: `flutter_lints`.

**Spec:** `docs/superpowers/specs/2026-12-06-oyd-checkin-mobile-design.md`

**Referans kodlar** (salt okunur, uygulayıcı okuyabilir):
- Masaüstü: `https://github.com/ooguz/niimbot-printer` → `src/niimbot_printer/{printer,renderer}.py`, `pretix/{client,badge_text,parse_secret}.py`, `gui.py:36-64` (hata metinleri)
- niimbluelib (MIT): `https://github.com/MultiMote/niimbluelib` → `src/packets/{packet,packet_generator,protocol,commands}.ts`, `src/print_tasks/B1PrintTask.ts`, `src/client/bluetooth_impl.ts`, `src/utils/utils.ts` (`countPixelsForBitmapPacket`)

## Global Constraints

- Platformlar: Android (minSdk 23) ve iOS (deployment target 15.0). Uygulama kimliği `tr.org.oyd.checkin`, Dart paket adı `oyd_checkin`, görünen ad "OYD Check-in".
- Yazıcıya yalnızca BLE ile bağlanılır; USB-OTG yok.
- Etiket varsayılanı 384×240 px, genişlik 8'in katı ve ≤ 400; 1-bit, satır başına `width/8` bayt, MSB-first, 1 = siyah.
- Render: kenar boşluğu 8 px, alt güvenlik payı 32 px, başlangıç font 36, sığmazsa 2'şer küçült, alt sınır 8; font Bitter (normal: 600, kalın: 800), uygulamaya gömülü.
- Ayar sınırları: yoğunluk 1–5 (vars. 3), etiket tipi 1–3 (vars. 1), kopya 1–99 (vars. 1).
- Pretix: cihaz token'ı `Authorization: Device <api_token>`; redeem gövdesi `questions_supported: false`, `source_type: "barcode"`, `type: "entry"`; HTTP zaman aşımı 10 sn.
- Cihaz token'ı yalnızca `flutter_secure_storage`'da; hiçbir log'a/hata metnine yazılmaz.
- Çift okutma koruması 3 sn; istek sürerken yeni okutma alınmaz; yazıcı bağlı değilken tarama duraklatılır.
- Okuma kaynağı: kamera (vars.) veya dahili okuyucu (klavye-gibi giriş: tuşlar arası ≤ 150 ms, Enter/Tab sonlandırır, < 4 karakter yok sayılır).
- Arayüz metinleri ARB dosyalarında (TR ve EN); kodda sabit kullanıcı metni yok.
- Log: JSONL, alan adları snake_case, masaüstüyle uyumlu + `reprint`, `lookup`, `device_name`, `printer_name`.
- Lisans GPL-3.0-or-later; niimbluelib'den port edilen dosyaların başında MIT atfı.

## Review Focus

1. **Ana ekranda bilet olmayan QR** (Wi-Fi QR'ı, web sitesi URL'si, hatta Pretix kurulum QR'ı) okutulursa uygulama çökmemeli; kurulum QR'ı için "Bu bir cihaz kurulum kodu" denmeli, diğerleri normal "geçersiz bilet" kırmızısına düşmeli. → Test: Task 10 `scanning setup QR on main screen shows setupCode result`.
2. **Baskı ortasında yazıcı kapanır / menzil dışına çıkar** (check-in zaten yapılmış): uygulama asılı kalmamalı, zaman aşımıyla turuncu "check-in yapıldı, etiket basılamadı" göstermeli. → Test: Task 3 `print throws PrinterTimeout when printer stops answering`, Task 10 `print failure after ok redeem yields printFailed with checkedIn`.
3. **Boş, çok uzun veya Latin dışı isimler**: boş ad "Misafir" olmalı, çok uzun ad küçülerek sığmalı, alt güvenlik payına taşmamalı. → Test: Task 5 `long name shrinks and keeps bottom safe band blank`, Task 6 `empty attendee name falls back to Misafir`.
4. **Etkinlik sırasında cihaz Pretix'ten iptal edilir** (401/403): genel hata değil, "Cihaz yetkisi kaldırılmış, yeniden kurulum gerekli" gösterilmeli. → Test: Task 7 `401 maps to PretixAuthException`, Task 10 `auth error yields deviceRevoked result`.
5. **Yavaş ağda "Tekrar dene"**: aynı nonce ile yeniden gönderilmeli (Pretix çift check-in saymasın), tekrar dene sürerken ikinci dokunuş yok sayılmalı. → Test: Task 10 `retry reuses nonce and ignores taps while busy`.

---

## Dosya Yapısı

```
lib/
  main.dart                         app başlatma, bağımlılık kurulumu
  app/checkin_state.dart            CheckinResult (sealed) + CheckinViewState
  app/checkin_controller.dart       akış mantığı
  printer/packet.dart               NiimbotPacket, PacketReader
  printer/b1_commands.dart          B1 paket üreticileri
  printer/raster.dart               LabelBitmap + satır paketlerine kodlama
  printer/transport.dart            NiimbotTransport arayüzü
  printer/b1_printer.dart           B1Printer: negotiate, print, heartbeat
  printer/ble_transport.dart        BleNiimbotTransport + BleScanner
  printer/printer_connection.dart   PrinterConnectionManager (LabelPrinter)
  label/label_renderer.dart         metin → LabelBitmap
  label/badge_template.dart         şablon doldurma
  pretix/models.dart                DeviceCredentials, SetupHandshake, PretixEvent, CheckinList, Attendee, RedeemOutcome, hatalar
  pretix/secret.dart                normalizeSecret, parseSetupHandshake
  pretix/gateway.dart               PretixGateway arayüzü
  pretix/online_gateway.dart        OnlinePretixGateway + PretixDeviceSetup
  storage/settings.dart             AppSettings + SettingsStore
  storage/secure_store.dart         CredentialStore
  storage/print_log.dart            PrintLog (JSONL) + seq
  ui/setup/…                        kurulum akışı ekranları
  ui/scan_screen.dart               ana ekran
  ui/result_banner.dart
  ui/dialogs.dart                   onay / zaten girmiş diyalogları
  ui/search_screen.dart
  ui/manual_print_screen.dart
  ui/settings_screen.dart
  ui/debug_printer_screen.dart      BLE spike / tanı ekranı (ayarlardan erişilir)
  scan/wedge_assembler.dart         klavye-gibi okuyucu tuşlarından kod birleştirme
  scan/wedge_listener.dart          HardwareKeyboard dinleyicisi (widget)
  l10n/app_tr.arb, l10n/app_en.arb
assets/fonts/Bitter-SemiBold.ttf, Bitter-ExtraBold.ttf, OFL.txt
tool/gen_golden_packets.py          masaüstü printer.py ile referans çerçeve baytları
test/…                              lib/ yapısını izler
test/fixtures/golden_packets.json
```

---

### Task 1: Proje iskeleti + paket çerçeveleme

**Files:**
- Create: Flutter projesi (repo kökü), `lib/printer/packet.dart`, `tool/gen_golden_packets.py`, `test/fixtures/golden_packets.json`, `test/printer/packet_test.dart`, `.gitignore`, `LICENSE` (GPL-3.0 metni)

**Interfaces:**
- Produces:
  - `class NiimbotPacket { NiimbotPacket(int command, List<int> data); final int command; final Uint8List data; Uint8List toBytes(); }` — `toBytes` = `55 55 cmd len data xor(cmd,len,data…) AA AA`; `data.length > 255` → `ArgumentError`.
  - `class PacketReader { void add(List<int> chunk); Stream<NiimbotPacket> get packets; }` — parçalı/çoklu gelen baytlardan çerçeve ayıklar; bozuk checksum veya kuyruğu olan çerçeveyi atar ve sonraki `55 55`'e senkronlanır.

- [ ] **Step 1: Repo ve proje oluştur**

```bash
cd /home/m3rcury/Belgeler/oyd/oyd-checkin
git init
flutter create --org tr.org.oyd --project-name oyd_checkin --platforms android,ios .
flutter pub add flutter_blue_plus mobile_scanner http uuid shared_preferences flutter_secure_storage path_provider share_plus wakelock_plus device_info_plus package_info_plus intl
flutter pub add flutter_localizations --sdk=flutter
```
`pubspec.yaml`: `flutter: generate: true`. Varsayılan sayaç uygulamasını ve testini sil.

- [ ] **Step 2: Referans baytları üret**

`tool/gen_golden_packets.py`: masaüstü `printer.py`'deki `send_packet`'i (kopyala, pyserial'siz) `io.BytesIO`'ya yazan sahte port ile çağırır ve şu çerçeveleri hex olarak `test/fixtures/golden_packets.json`'a yazar: `{"density3": send(0x21,[3]), "labelType1": send(0x23,[1]), "printStart1": send(0x01, pack(">HIB",1,0,0)), "pageSize240x384x1": send(0x13, pack(">HHH",240,384,1)), "emptyRows10x5": send(0x84, pack(">HB",10,5))}`. Çalıştır: `python3 tool/gen_golden_packets.py`.
Beklenen JSON değerlerinden ikisi (elle doğrulandı): `density3 = "555521010323aaaa"`, `pageSize240x384x1 = "5555130600f00180000165aaaa"`.

- [ ] **Step 3: Failing testleri yaz** (`test/printer/packet_test.dart`)

```dart
test('toBytes matches desktop golden frames', () {
  final g = loadGolden(); // fixtures JSON → Map<String,String>
  expect(hex(NiimbotPacket(0x21, [3]).toBytes()), g['density3']);
  expect(hex(NiimbotPacket(0x13, [0x00,0xF0,0x01,0x80,0x00,0x01]).toBytes()), g['pageSize240x384x1']);
  expect(hex(NiimbotPacket(0x84, [0x00,0x0A,0x05]).toBytes()), g['emptyRows10x5']);
});
test('reader reassembles packet split across chunks', ...);        // bytes ikiye bölünüp add edilir → 1 paket
test('reader emits two packets from one chunk', ...);
test('reader drops bad checksum and resyncs on next frame', ...);  // bozuk + sağlam → yalnızca sağlam
test('data over 255 bytes throws', ...);
```

- [ ] **Step 4: Testlerin başarısız olduğunu gör** — `flutter test test/printer/packet_test.dart` → derleme hatası / FAIL.
- [ ] **Step 5: `packet.dart`'ı yaz** — `PacketReader` masaüstü `recv_packet` durum makinesinin akış (stream) versiyonu.
- [ ] **Step 6: Testler geçer** — `flutter test test/printer/packet_test.dart` → PASS; `flutter analyze` → No issues.
- [ ] **Step 7: Commit** — `git add -A && git commit -m "feat: flutter scaffold and niimbot packet framing"`

---

### Task 2: B1 komutları + raster kodlama

**Files:**
- Create: `lib/printer/b1_commands.dart`, `lib/printer/raster.dart`, `test/printer/b1_commands_test.dart`, `test/printer/raster_test.dart`

**Interfaces:**
- Consumes: `NiimbotPacket` (Task 1)
- Produces:
  - `abstract final class B1Commands` statik üreticiler: `connect()` → `0xC1 [1]`; `heartbeat()` → `0xDC [1]`; `setDensity(int)` → `0x21 [v]`; `setLabelType(int)` → `0x23 [v]`; `printStart(int totalPages)` → `0x01 [u16 total, 0,0,0,0, 0]`; `pageStart()` → `0x03 [1]`; `setPageSize(int rows, int cols, int copies)` → `0x13 [u16,u16,u16]`; `emptyRows(int pos, int count)` → `0x84 [u16 pos, u8 count]`; `bitmapRow(int pos, int repeat, Uint8List data)` → `0x85 [u16 pos, c0, c1, c2, u8 repeat, …data]`; `pageEnd()` → `0xE3 [1]`; `printStatus()` → `0xA3 [1]`; `printEnd()` → `0xF3 [1]`.
  - Yanıt kimlikleri: `const responseFor = {0xC1:0xC2, 0x21:0x31, 0x23:0x33, 0x01:0x02, 0x03:0x04, 0x13:0x14, 0xE3:0xE4, 0xA3:0xB3, 0xF3:0xF4, 0xDC: null /*herhangi*/}`; `0x84`/`0x85` yanıt beklemez.
  - `class LabelBitmap { LabelBitmap(this.width, this.height, this.rows); final int width, height; final List<Uint8List> rows; List<NiimbotPacket> toRowPackets(); }`
- Kararlar: `0x85` sayaçları niimbluelib "split" modu — baskı kafası 384 px → parça boyu 16 bayt; `c[i]` = `i`. 16 baytlık bölümdeki siyah bit sayısı. `0x83` (indeksli satır) **kullanılmaz** (masaüstü de kullanmıyor). `toRowPackets`: ardışık boş satırlar tek `0x84` (count ≤ 255, fazlası bölünür); ardışık **aynı** dolu satırlar tek `0x85` + repeat (≤ 255).

- [ ] **Step 1: Failing testleri yaz**

```dart
test('printStart(1) is 7-byte payload', () =>
  expect(hex(B1Commands.printStart(1).toBytes()), '5555010700010000000000 07aaaa'.replaceAll(' ', '')));
test('bitmapRow split counts, single byte in chunk 0', () {
  final d = Uint8List(48)..[0] = 0xFF;
  final b = B1Commands.bitmapRow(5, 1, d).toBytes();
  expect(b.sublist(2, 10), [0x85, 0x36, 0x00, 0x05, 0x08, 0x00, 0x00, 0x01]);
  expect(b[b.length - 3], 0x40); // checksum
});
test('bitmapRow counts spread across chunks', () {
  final d = Uint8List(48)..[16] = 0x0F..[47] = 0x01;
  expect(B1Commands.bitmapRow(256, 3, d).data.sublist(0, 6), [0x01, 0x00, 0, 4, 1, 3]);
});
test('toRowPackets merges blank and identical rows', () {
  // 240 satır: 0-9 boş, 10-14 aynı dolu, 15 farklı dolu, 16-239 boş
  // beklenen: [0x84(0,10), 0x85(10,rep 5), 0x85(15,rep 1), 0x84(16,224)]
});
test('toRowPackets splits blank runs over 255', ...); // 300 boş satır → 0x84(0,255), 0x84(255,45)
test('LabelBitmap rejects width not multiple of 8 or > 400', ...);
```

- [ ] **Step 2: FAIL'i gör** — `flutter test test/printer/` 
- [ ] **Step 3: `b1_commands.dart` ve `raster.dart`'ı yaz** (dosya başında niimbluelib MIT atfı).
- [ ] **Step 4: PASS** — `flutter test test/printer/`
- [ ] **Step 5: Commit** — `feat: B1 command packets and raster row encoding`

---

### Task 3: B1Printer — baskı işi (sahte transport ile)

**Files:**
- Create: `lib/printer/transport.dart`, `lib/printer/b1_printer.dart`, `test/printer/fake_transport.dart`, `test/printer/b1_printer_test.dart`

**Interfaces:**
- Consumes: Task 1, Task 2
- Produces:
  - `abstract interface class NiimbotTransport { Future<void> write(Uint8List bytes); Stream<Uint8List> get incoming; Stream<bool> get connected; Future<void> close(); }`
  - `class PrinterTimings { packetInterval = 10ms; responseTimeout = 1s; nakRetryDelay = 120ms; nakMaxAttempts = 80; statusPollInterval = 300ms; statusTimeout = 5s; pageTimeout = 10s; }` (const ctor, hepsi override edilebilir — Task 4'te cihazda ayarlanır)
  - `class B1Printer { B1Printer(NiimbotTransport t, {PrinterTimings timings}); Future<int> negotiate(); Future<void> print(LabelBitmap bmp, {int copies = 1, int density = 3, int labelType = 1}); Future<bool> heartbeat(); }`
  - Hatalar: `class PrinterException implements Exception { final String message; }`, `class PrinterTimeout extends PrinterException`, `class PrinterBusy extends PrinterException`, `class PrinterDisconnected extends PrinterException`.
- Sıra (`print`): `0x21` → `0x23` → `0x01(copies)` (bu üçü NAK — yanıt verisi `[0x00]` — gelirse `nakRetryDelay` ile `nakMaxAttempts`'e kadar tekrar; aşılırsa `PrinterBusy`) → `0x03` → `0x13(h, w, copies)` → satır paketleri (yanıt beklemeden, aralarında `packetInterval`) → `0xE3` (yanıt `pageTimeout` içinde) → `0xA3` yoklaması `statusPollInterval` ile, yanıtın ilk u16'sı (`page`) `== copies` olunca dur (toplam `statusTimeout` × copies aşılırsa `PrinterTimeout`) → `0xF3`.
- Yazıcıdan beklenmeyen paketler (heartbeat vb.) sessizce atlanır; beklenen yanıt kimliği gelene kadar dinlenir. `connected` false olursa bekleyen her işlem `PrinterDisconnected` ile biter. Aynı anda tek işlem: `print`/`heartbeat` bir mutex arkasında.

- [ ] **Step 1: `FakeB1` yaz** — `NiimbotTransport` gerçekleyen, gelen çerçeveyi çözüp `responseFor`'a göre yanıt üreten sahte yazıcı; ayarlanabilir: ilk N `0x21` için NAK, `0xA3`'te sayfa sayacı (her yoklamada bir artar), "sus" modu, bağlantı kopması. Gönderilen paketleri kaydeder.
- [ ] **Step 2: Failing testler**

```dart
test('print sends B1 sequence in order', ...);           // komut sırası: 21,23,01,03,13,(84/85…),E3,A3…,F3
test('printStart and setPageSize carry copies', ...);    // copies:3 → 0x01 data[0..1]=00 03, 0x13 data[4..5]=00 03
test('NAK on density is retried until ack', ...);        // 3 NAK sonra ack → başarılı, 0x21 4 kez gönderilmiş
test('NAK beyond max attempts throws PrinterBusy', ...);
test('status poll waits until page == copies', ...);
test('print throws PrinterTimeout when printer stops answering', ...); // E3 sonrası sus → timings kısaltılmış, PrinterTimeout
test('disconnect during print throws PrinterDisconnected', ...);
test('negotiate returns connect result byte', ...);      // C2 [1] → 1
```
Testlerde `PrinterTimings` milisaniyelere indirilir; `fakeAsync` kullanılmaz, gerçek kısa süreler yeterli.

- [ ] **Step 3: FAIL'i gör** — `flutter test test/printer/b1_printer_test.dart`
- [ ] **Step 4: `transport.dart`, `b1_printer.dart`'ı yaz**
- [ ] **Step 5: PASS**
- [ ] **Step 6: Commit** — `feat: B1 print job over abstract transport`

---

### Task 4: BLE transport + spike ekranı (DONANIM KAPISI)

Bu görev cihazda başarılı olmadan Task 9 ve sonrası başlamaz. Task 5–8 paralel ilerleyebilir.

**Files:**
- Create: `lib/printer/ble_transport.dart`, `lib/ui/debug_printer_screen.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `android/app/build.gradle(.kts)` (minSdk 23), `ios/Podfile` (platform :ios, '15.0'), `lib/main.dart` (geçici olarak debug ekranını açar)

**Interfaces:**
- Consumes: `NiimbotTransport`, `B1Printer`, `B1Commands`, `LabelBitmap`
- Produces:
  - `class BleScanner { Stream<List<DiscoveredPrinter>> scan({Duration timeout = const Duration(seconds: 8)}); }`, `class DiscoveredPrinter { final String id; final String name; final int rssi; }` — tarama filtresi: servis `e7810a71-73ae-499d-8c15-faa9aef0c3f2` **veya** ad öneki `B1`.
  - `class BleNiimbotTransport implements NiimbotTransport { static Future<BleNiimbotTransport> connect(String deviceId, {Duration timeout = const Duration(seconds: 10)}); String get deviceName; }` — bağlanınca Android'de `requestMtu(247)`; servisleri keşfeder, kısa (16-bit) UUID'li servisleri atlar, `notify` **ve** `writeWithoutResponse` özellikli ilk characteristic'i seçer, notify'ı açar. `write`, `mtu - 3`'ten uzun paketi bu boyda parçalara böler.
- Spike ekranı: tara → listeden seç → bağlan → `negotiate()` sonucu → "Test etiketi bas" (Task 5 hazır değilse `LabelBitmap` ile 384×240 çerçeve + çapraz çizgi deseni) → gönderilen/alınan her paketi hex olarak ekranda ve paylaşılabilir metinde gösterir. `PrinterTimings` alanları ekrandan değiştirilebilir.

- [ ] **Step 1: İzinler** — Android: `BLUETOOTH_SCAN` (`android:usesPermissionFlags="neverForLocation"`), `BLUETOOTH_CONNECT`, `BLUETOOTH` ve `BLUETOOTH_ADMIN` (`maxSdkVersion="30"`), `ACCESS_FINE_LOCATION` (`maxSdkVersion="30"`), `CAMERA`; `android:allowBackup="false"`. iOS: `NSBluetoothAlwaysUsageDescription`, `NSCameraUsageDescription`.
- [ ] **Step 2: `ble_transport.dart` + debug ekranını yaz**; `flutter analyze` temiz.
- [ ] **Step 3: Cihazda doğrula — Android** (`flutter run` gerçek telefon + B1):
  - Beklenen: B1 listede görünür; bağlanır; log'da seçilen characteristic UUID'si; `negotiate` bir sonuç döner (veya zaman aşımı — not al); test etiketi **tam ve kaymasız** basılır; `copies: 3` → 3 etiket.
- [ ] **Step 4: Cihazda doğrula — iPhone** (aynı kontrol listesi).
- [ ] **Step 5: Bulguları kaydet** — işe yarayan `PrinterTimings` değerleri `PrinterTimings` varsayılanlarına işlenir; `negotiate` gereksizse/ zararlıysa `B1Printer` dokümantasyonuna not; çok kopya yöntemi çalışmadıysa: masaüstü yöntemine (her kopya için `0x21…0xF3` tek oturumda, aralarda 550 ms) geç ve Task 3 testlerini buna göre güncelle; split sayaçlı `0x85` sorun çıkarırsa masaüstü kodlaması (`u16 pos, u16 toplam, u16 repeat=1`) denenir ve Task 2 testi güncellenir. Kararlar `docs/superpowers/specs/…-design.md` §6.2'ye "Doğrulandı" notuyla eklenir.
- [ ] **Step 6: Commit** — `feat: BLE transport and printer debug screen (verified on Android+iOS)`

---

### Task 5: Etiket render

**Files:**
- Create: `lib/label/label_renderer.dart`, `assets/fonts/Bitter-SemiBold.ttf`, `assets/fonts/Bitter-ExtraBold.ttf`, `assets/fonts/OFL.txt`, `test/label/label_renderer_test.dart`, `test/label/goldens/*.png`
- Modify: `pubspec.yaml` (font ailesi `Bitter`: 600 ve 800 ağırlıkları)

**Interfaces:**
- Consumes: `LabelBitmap` (Task 2)
- Produces:
  - `class LabelSpec { const LabelSpec({this.width = 384, this.height = 240, this.fontSize = 36, this.bold = false, this.margin = 8}); }`
  - `class RenderedLabel { final LabelBitmap bitmap; final double fontSize; }`
  - `Future<RenderedLabel> renderLabel(String text, LabelSpec spec)` — masaüstü `render_name_label` algoritması (spec §7.8); `TextPainter` + `PictureRecorder`, `toByteData(rawRgba)` → luminance < 128 siyah. Bitter'da olmayan glifler için `fontFamilyFallback` sistem fontuna düşer.
  - `Future<ui.Image> labelPreviewImage(LabelBitmap bmp)` — UI önizlemesi için.

- [ ] **Step 1: Fontları ekle** — Bitter statik TTF'leri Google Fonts deposundan (OFL) indir, `OFL.txt` ile birlikte.
- [ ] **Step 2: Failing testler** (testte `FontLoader('Bitter')` ile asset yüklenir)

```dart
test('bitmap has spec size and 48-byte rows', ...);
test('short name renders at requested size and is centered', ...); // fontSize == 36; sol/sağ boş sütun farkı ≤ 2
test('long name shrinks and keeps bottom safe band blank', ...);
// 'Ünal Çağlar Şişmanoğlu-Yılmazgüllerbaşoğlu Kemalpaşazade' → fontSize < 36, son 32 satır tamamen 0
test('multi-line text keeps both lines', ...);              // 'Ada\nLovelace' → iki ayrı mürekkep bandı
test('turkish glyphs produce ink', ...);                     // 'ŞĞİı' → boş değil
testWidgets('golden: Ada Lovelace', ...);                    // matchesGoldenFile('goldens/ada.png')
```

- [ ] **Step 3: FAIL** — `flutter test test/label/label_renderer_test.dart`
- [ ] **Step 4: `label_renderer.dart`'ı yaz**
- [ ] **Step 5: Golden üret ve gözle kontrol et** — `flutter test --update-goldens test/label/`; `goldens/ada.png` masaüstü çıktısına benzemeli (ortalı, Bitter).
- [ ] **Step 6: PASS** — `flutter test test/label/`
- [ ] **Step 7: Commit** — `feat: label renderer ported from desktop`

---

### Task 6: Rozet şablonu, secret ayrıştırma, kurulum QR'ı

**Files:**
- Create: `lib/label/badge_template.dart`, `lib/pretix/secret.dart`, `lib/pretix/models.dart` (yalnızca `Attendee`, `SetupHandshake`), `test/label/badge_template_test.dart`, `test/pretix/secret_test.dart`

**Interfaces:**
- Produces:
  - `class Attendee { final int positionId; final String? orderCode; final String name; final String company; final String item; final String secret; final DateTime? lastCheckin; }`
  - `String buildBadgeText(Attendee a, String template)` — alanlar `{attendee_name}`, `{company}`, `{order}`, `{item}`; literal `\n` → satır sonu; bilinmeyen alan → yalnızca ad; sonuç boşsa ad; ad boşsa `"Misafir"`.
  - `String normalizeSecret(String raw)` — masaüstü `parse_secret.normalize_secret` portu.
  - `class SetupHandshake { final String url; final String token; }`; `SetupHandshake? parseSetupHandshake(String raw)` — JSON, `handshake_version == 1`, `url` `https://` ile başlamalı, `token` boş değil; aksi halde `null`.

- [ ] **Step 1: Failing testler** — masaüstü `tests/test_pretix_helpers.py` vakalarının karşılıkları +:

```dart
test('template fills all fields', ...);           // '{attendee_name}\n{company}' → 'Ada Lovelace\nOYD'
test('unknown placeholder falls back to name', ...);  // '{foo}' → 'Ada Lovelace'
test('empty attendee name falls back to Misafir', ...);
test('secret from URL query p', ...);              // 'https://x/y?p=abc123' → 'abc123'
test('secret from URL last path segment', ...);
test('plain secret unchanged, trimmed', ...);
test('setup handshake parsed', ...);
test('setup handshake rejects http url and wrong version', ...);
```

- [ ] **Step 2: FAIL** → **Step 3: yaz** → **Step 4: PASS** (`flutter test test/label/badge_template_test.dart test/pretix/secret_test.dart`)
- [ ] **Step 5: Commit** — `feat: badge template and secret parsing`

---

### Task 7: Pretix gateway

**Files:**
- Create: `lib/pretix/gateway.dart`, `lib/pretix/online_gateway.dart`; Modify: `lib/pretix/models.dart`; Test: `test/pretix/online_gateway_test.dart`, `test/pretix/fixtures/*.json`

**Interfaces:**
- Consumes: `Attendee`, `SetupHandshake` (Task 6)
- Produces:
  - Modeller: `DeviceCredentials { baseUrl, organizer, apiToken, deviceId, deviceName; toJson/fromJson }`, `PretixEvent { slug, name }`, `CheckinList { id, name }`.
  - `sealed class RedeemOutcome`: `RedeemOk(Attendee a, {bool requireAttention})`, `RedeemAlreadyRedeemed(Attendee? a)`, `RedeemRejected(String reason, String? explanation)`, `RedeemIncomplete()`.
  - Hatalar: `PretixAuthException` (401/403, gövdede `status` yok), `PretixNetworkException` (socket/timeout), `PretixHttpException(int status, String bodySnippet)`, `PretixSearchForbidden`.
  - `abstract interface class PretixGateway { Future<List<PretixEvent>> events(); Future<List<CheckinList>> checkinLists(String eventSlug); Future<RedeemOutcome> redeem({required String secret, required List<int> lists, required String nonce}); Future<List<Attendee>> search({required String query, required List<int> lists}); }`
  - `class OnlinePretixGateway implements PretixGateway { OnlinePretixGateway({required http.Client client, required DeviceCredentials creds, required String eventSlug, required String locale}); }`
  - `class PretixDeviceSetup { PretixDeviceSetup(http.Client c); Future<DeviceCredentials> initialize(SetupHandshake h, DeviceIdentity id); Future<void> revoke(DeviceCredentials c); }`, `DeviceIdentity { hardwareBrand, hardwareModel, osName, osVersion, softwareVersion }` (`software_brand` sabit `"OYD Check-in"`).
- Uç noktalar (hepsi `{baseUrl}/api/v1/…`):
  - `POST device/initialize` gövde `{token, hardware_brand, hardware_model, os_name, os_version, software_brand, software_version, info: {}}` → `api_token, organizer, device_id, name` (`baseUrl` = handshake `url`, sondaki `/` kırpılır).
  - `POST device/revoke`.
  - `GET organizers/{org}/events/` (sayfalı, `next` izlenir; `name` i18n sözlük → `locale`, yoksa `en`, yoksa ilk değer).
  - `GET organizers/{org}/events/{ev}/checkinlists/`.
  - `GET organizers/{org}/events/{ev}/items/` — ilk ihtiyaçta bir kez çekilir, `id → ad` önbelleği; `Attendee.item` buradan doldurulur.
  - `POST organizers/{org}/checkinrpc/redeem/` gövde `{secret, source_type: "barcode", type: "entry", lists, nonce, questions_supported: false}`. Yanıt gövdesinde `status` varsa HTTP koduna bakılmadan eşlenir (`ok` → `RedeemOk`, `require_attention` bayrağıyla; `error`+`already_redeemed` → `RedeemAlreadyRedeemed(position varsa Attendee)`; diğer `error` → `RedeemRejected`; `incomplete` → `RedeemIncomplete`).
  - `GET organizers/{org}/checkinrpc/search/?search=q&list=1&list=2` → ilk sayfa `results`; 403 → `PretixSearchForbidden`.
  - `position` → `Attendee`: `id`, `order` (masaüstü `_order_code` mantığı), `attendee_name`, `company`, `item` (int ise önbellekten ad), `secret`, `checkins` son elemanın `datetime`'ı.

- [ ] **Step 1: Fixture JSON'ları yaz** — redeem ok / ok+require_attention / already_redeemed (position'lı) / invalid (404 gövdeli) / incomplete; events (2 sayfa); search; initialize.
- [ ] **Step 2: Failing testler** (`package:http/testing.dart` `MockClient`)

```dart
test('initialize posts token and returns credentials', ...);
test('requests carry Device auth header', ...);            // 'Device tok123'
test('redeem ok maps attendee with item name', ...);
test('redeem ok with require_attention', ...);
test('already_redeemed keeps attendee and last checkin', ...);
test('404 with status body maps to RedeemRejected(invalid)', ...);
test('incomplete maps to RedeemIncomplete', ...);
test('401 maps to PretixAuthException', ...);
test('timeout maps to PretixNetworkException', ...);        // MockClient Future.delayed > 10s yerine timeout ctor parametresi kısaltılır
test('events follows pagination and picks locale name', ...);
test('search 403 maps to PretixSearchForbidden', ...);
test('token never appears in exception messages', ...);
```

- [ ] **Step 3: FAIL** → **Step 4: yaz** → **Step 5: PASS** (`flutter test test/pretix/`)
- [ ] **Step 6: Commit** — `feat: pretix device setup and online gateway`

---

### Task 8: Depolama — ayarlar, kimlik bilgisi, baskı logu

**Files:**
- Create: `lib/storage/settings.dart`, `lib/storage/secure_store.dart`, `lib/storage/print_log.dart`, `test/storage/*_test.dart`

**Interfaces:**
- Consumes: `DeviceCredentials` (Task 7)
- Produces:
  - `class AppSettings` (immutable, `copyWith`): `eventSlug?`, `eventName?`, `listIds` (`List<int>`), `badgeTemplate = '{attendee_name}'`, `fontSize = 36`, `bold = false`, `labelWidth = 384`, `labelHeight = 240`, `density = 3`, `labelType = 1`, `copies = 1`, `verifyBeforePrint = false`, `loggingEnabled = true`, `printerId?`, `printerName?`. `LabelSpec get labelSpec`.
  - `class SettingsStore { static Future<SettingsStore> open(); AppSettings get value; Future<void> save(AppSettings s); }` — `shared_preferences`, tek JSON anahtarı `settings_v1`; okurken sınırlar uygulanır (Global Constraints).
  - `class CredentialStore { Future<DeviceCredentials?> read(); Future<void> write(DeviceCredentials c); Future<void> clear(); }` — anahtar `pretix_device`.
  - `class PrintLogEntry { name, seq, source ('pretix'|'manual'), eventSlug?, orderCode?, positionId?, copies, reprint, lookup? ('scan'|'search'), deviceName?, printerName?; Map<String,dynamic> toJson(DateTime ts) }` (anahtarlar: `ts, name, seq, source, pretix_event_slug, pretix_order_code, pretix_position_id, label_copies, reprint, lookup, device_name, printer_name`; `ts` UTC `yyyy-MM-ddTHH:mm:ssZ`).
  - `class PrintLog { PrintLog(Directory dir); Future<int> nextSeq(); Future<void> append(PrintLogEntry e, {required bool enabled}); File get file; Future<void> clear(); }` — `seq` her `append` çağrısında artar (log kapalıyken bile; masaüstüyle aynı), `seq.json`'da tutulur. Dizin: `getApplicationSupportDirectory()`.

- [ ] **Step 1: Failing testler** — `settings round-trip`, `out-of-range values are clamped on load` (density 9 → 5, width 390 → 384, copies 0 → 1), `log line matches desktop schema` (anahtar kümesi ve `ts` biçimi), `seq increments and persists across instances`, `logging disabled writes nothing but still increments seq`. (`SharedPreferences.setMockInitialValues`, geçici dizin.)
- [ ] **Step 2: FAIL** → **Step 3: yaz** → **Step 4: PASS** (`flutter test test/storage/`)
- [ ] **Step 5: Commit** — `feat: settings, credential store and JSONL print log`

---

### Task 9: PrinterConnectionManager

**Files:**
- Create: `lib/printer/printer_connection.dart`, `test/printer/printer_connection_test.dart`

**Interfaces:**
- Consumes: `NiimbotTransport`, `B1Printer`, `BleNiimbotTransport.connect`, `renderLabel`, `LabelSpec`, `AppSettings`
- Produces:
  - `enum PrinterState { none, connecting, connected, disconnected }`
  - `abstract interface class LabelPrinter { ValueListenable<PrinterState> get state; String? get printerName; Future<void> printText(String text, AppSettings s); }`
  - `class PrinterConnectionManager implements LabelPrinter { PrinterConnectionManager({required Future<NiimbotTransport> Function(String id) connector, Duration heartbeatInterval = const Duration(seconds: 5), Duration reconnectDelay = const Duration(seconds: 2)}); Future<void> use(String deviceId, String name); Future<void> forget(); }`
- Davranış: `use` bağlanır, `negotiate()` (Task 4 bulgusuna göre), durumu `connected` yapar. Bağlantı düşerse `disconnected` → `reconnectDelay` aralıklarla sınırsız yeniden dener (`connecting`). Boşta iken `heartbeatInterval` ile `heartbeat()`; 3 ardışık başarısızlık → bağlantıyı kapatıp yeniden bağlanma. `printText`: render (`renderLabel(text, s.labelSpec)`) + `B1Printer.print(copies, density, labelType)`; bağlı değilse anında `PrinterDisconnected`.

- [ ] **Step 1: Failing testler** (Task 3'teki `FakeB1` ile, `connector` sahte)
  - `connects and reports connected`, `reconnects after transport drops`, `printText while disconnected throws PrinterDisconnected`, `three failed heartbeats trigger reconnect`, `forget stops reconnecting`.
- [ ] **Step 2: FAIL** → **Step 3: yaz** → **Step 4: PASS** (`flutter test test/printer/printer_connection_test.dart`)
- [ ] **Step 5: Commit** — `feat: printer connection manager with auto-reconnect`

---

### Task 10: CheckinController

**Files:**
- Create: `lib/app/checkin_state.dart`, `lib/app/checkin_controller.dart`, `test/app/checkin_controller_test.dart`

**Interfaces:**
- Consumes: `PretixGateway`, `RedeemOutcome`, hatalar (Task 7); `LabelPrinter`, `PrinterException`'lar (Task 3/9); `PrintLog`, `AppSettings` (Task 8); `buildBadgeText`, `normalizeSecret`, `parseSetupHandshake` (Task 6)
- Produces:
  - `sealed class CheckinResult` — `Printed(String label, Attendee? a, {bool requireAttention, bool reprint, int seq})`, `NeedsVerification(String label, Attendee a)`, `AlreadyRedeemed(Attendee a)`, `CheckedInNotPrinted(Attendee a)` (onayda iptal), `PrintFailed(String label, String error, {required bool checkedIn})`, `Rejected(String reason, String? explanation)`, `Incomplete()`, `NetworkError()`, `DeviceRevoked()`, `SetupCodeScanned()`, `PrinterNotReady()`.
  - `class CheckinViewState { final bool busy; final CheckinResult? result; final String? lastLabel; }`
  - `class CheckinController extends ChangeNotifier { CheckinController({PretixGateway? gateway, required LabelPrinter printer, required PrintLog log, required AppSettings Function() settings, String? deviceName, DateTime Function() now = DateTime.now, String Function() newNonce}); CheckinViewState get state; Future<void> onScan(String raw); Future<void> redeemFromSearch(Attendee a); Future<void> confirmVerified(String text); void cancelVerification(); Future<void> confirmPrintAlreadyRedeemed(); Future<void> retry(); Future<void> reprintLast(); Future<void> printManual(String text); Future<List<Attendee>> search(String q); }`
- Kurallar:
  - `busy` iken her giriş yok sayılır. `onScan`: aynı normalize secret son sonuçtan itibaren 3 sn içindeyse yok sayılır. Yazıcı `connected` değilse → `PrinterNotReady`, Pretix'e istek yok. `parseSetupHandshake(raw) != null` → `SetupCodeScanned`, istek yok.
  - Redeem başına bir nonce; `NetworkError` sonrası `retry()` **aynı** secret + nonce ile.
  - `RedeemOk` → şablon → `verifyBeforePrint` ise `NeedsVerification`, değilse bas. Baskı hatası → `PrintFailed(checkedIn: true)`.
  - `AlreadyRedeemed` → `confirmPrintAlreadyRedeemed()` basar, log `reprint: true`. `Attendee` yoksa `Rejected('already_redeemed', …)`.
  - `PretixAuthException` → `DeviceRevoked`; `PretixNetworkException` → `NetworkError`; `PretixHttpException` → `Rejected('http_<kod>', null)`.
  - `reprintLast()` → `lastLabel` basılır, Pretix yok, log `reprint: true`, aynı `source`. `printManual` → log `source: 'manual'`, `lookup` yok.
  - Log: QR → `lookup: 'scan'`, arama → `lookup: 'search'`; `eventSlug` ayarlardan; `printer_name` `LabelPrinter.printerName`'den.

- [ ] **Step 1: Sahteler** — `FakeGateway` (sıralı programlanmış yanıtlar, alınan nonce'ları kaydeder, `Completer` ile bekletilebilir), `FakeLabelPrinter` (durum + basılan metinler + hata enjeksiyonu).
- [ ] **Step 2: Failing testler**

```dart
test('ok redeem prints badge and logs scan', ...);
test('require_attention ok prints and flags result', ...);
test('verifyBeforePrint shows NeedsVerification then prints edited text', ...);
test('cancel verification yields CheckedInNotPrinted, nothing printed', ...);
test('already redeemed asks, confirm prints with reprint flag', ...);
test('duplicate scan within 3s ignored, after 3s accepted', ...);   // now() enjekte
test('scan while busy ignored', ...);
test('printer not connected yields PrinterNotReady without network call', ...);
test('scanning setup QR on main screen shows setupCode result', ...);
test('print failure after ok redeem yields printFailed with checkedIn', ...);
test('auth error yields deviceRevoked result', ...);
test('retry reuses nonce and ignores taps while busy', ...);
test('search redeem logs lookup search', ...);
test('manual print logs source manual and needs no gateway', ...);  // gateway: null
test('reprintLast prints last label with reprint flag', ...);
```

- [ ] **Step 3: FAIL** → **Step 4: yaz** → **Step 5: PASS** (`flutter test test/app/`)
- [ ] **Step 6: Commit** — `feat: checkin controller flow`

---

### Task 11: Yerelleştirme, uygulama kabuğu, kurulum akışı

**Files:**
- Create: `l10n.yaml`, `lib/l10n/app_tr.arb`, `lib/l10n/app_en.arb`, `lib/ui/setup/setup_flow.dart`, `lib/ui/setup/pretix_device_step.dart`, `lib/ui/setup/event_list_step.dart`, `lib/ui/setup/printer_step.dart`, `test/ui/setup_flow_test.dart`
- Modify: `lib/main.dart`

**Interfaces:**
- Consumes: Task 6–9 sınıfları
- Produces: `class AppServices` (`main.dart` içinde kurulur: `SettingsStore`, `CredentialStore`, `PrintLog`, `PrinterConnectionManager`, `PretixGateway?`, `CheckinController`; `Future<void> reloadGateway()`); `SetupFlow` widget'ı (`onDone` callback).
- Açılış: kayıtlı yazıcı yoksa → `SetupFlow`; varsa → `ScanScreen` (Task 12) ve yazıcıya otomatik bağlanma.
- Adımlar (spec §7.1): (1) Pretix cihazı — kamera ile handshake QR veya elle URL + token; **"Pretix olmadan devam et"** seçeneği; hata metinleri (geçersiz QR, ağ, Pretix reddi). (2) Pretix bağlıysa etkinlik + çoklu liste seçimi. (3) Yazıcı tarama/seçme (zorunlu). (4) İsteğe bağlı deneme baskısı ("Deneme" metni).
- ARB: tüm ekran metinleri + redeem hata nedenleri (TR metinler masaüstü `gui.py:36-64` tablosunun çevirisi; EN metinler oradaki İngilizce): `already_redeemed, invalid, canceled, unpaid, revoked, blocked, ambiguous, rules, incomplete, product, unapproved, invalid_time`, bilinmeyen neden için `"Pretix hatası ({reason})"`.

- [ ] **Step 1: Failing widget testleri** — `skip pretix leads to printer step`, `invalid handshake QR shows error and stays`, `event step lists events from gateway and requires at least one list` (sahte servislerle; kamera widget'ı test için enjekte edilebilir bir `onCode` kaynağının arkasında).
- [ ] **Step 2: FAIL** → **Step 3: yaz** (`flutter gen-l10n` dahil) → **Step 4: PASS** (`flutter test test/ui/setup_flow_test.dart`)
- [ ] **Step 5: Commit** — `feat: l10n, app shell and setup flow`

---

### Task 12: Ana tarama ekranı

**Files:**
- Create: `lib/ui/scan_screen.dart`, `lib/ui/result_banner.dart`, `lib/ui/dialogs.dart`, `test/ui/scan_screen_test.dart`

**Interfaces:**
- Consumes: `CheckinController`, `CheckinResult`, `LabelPrinter.state`, `labelPreviewImage`
- Produces: `ScanScreen`, `ResultBanner(CheckinResult)`, `showVerifyDialog`, `showAlreadyRedeemedDialog`
- Düzen (spec §7.2): üstte yazıcı durumu + etkinlik adı; `MobileScanner` vizörü; sonuç bandı; alt çubuk `[Ara] [Elle] [Tekrar bas] [⚙]`.
- Pretix yoksa vizör ve "Ara" gizli; "Elle" ana eylem.
- Yazıcı `connected` değilken scanner durdurulur (`MobileScannerController.stop()`), vizör yerine "Yazıcı bağlı değil — yeniden bağlanıyor…" + "Yazıcı değiştir".
- Renkler: `Printed` yeşil (requireAttention → sarı + "Dikkat: özel bilet"), `AlreadyRedeemed` sarı diyalog, `PrintFailed(checkedIn)`/`CheckedInNotPrinted` turuncu + belirgin "Tekrar bas", diğer hatalar kırmızı, `NetworkError` → "Tekrar dene" butonu, `DeviceRevoked` → "Yeniden kurulum" butonu.
- Haptik: başarı `HapticFeedback.mediumImpact`, hata/dikkat `heavyImpact` iki kez. Ekran açıkken `WakelockPlus.enable()`.
- Onay diyaloğu (masaüstü gibi): salt okunur metin + önizleme, "Düzenle" alanı açar, "Bas" / "İptal".

- [ ] **Step 1: Failing widget testleri** — `banner colors per result type`, `scanner hidden when printer disconnected`, `verify dialog edit then print passes edited text`, `no pretix hides search and viewfinder`.
- [ ] **Step 2: FAIL** → **Step 3: yaz** → **Step 4: PASS** (`flutter test test/ui/scan_screen_test.dart`)
- [ ] **Step 5: Commit** — `feat: scan screen, result banner and dialogs`

---

### Task 13: Arama, elle baskı, ayarlar, log ekranları

**Files:**
- Create: `lib/ui/search_screen.dart`, `lib/ui/manual_print_screen.dart`, `lib/ui/settings_screen.dart`, `test/ui/search_screen_test.dart`, `test/ui/manual_print_screen_test.dart`, `test/ui/settings_screen_test.dart`

**Interfaces:**
- Consumes: `CheckinController.search/redeemFromSearch/printManual`, `SettingsStore`, `PrintLog`, `PretixDeviceSetup.revoke`, `CredentialStore`, `AppServices.reloadGateway`
- Arama: ≥ 3 karakter, 400 ms debounce; satır: ad, ürün, sipariş kodu, "girdi/girmedi"; dokununca `redeemFromSearch` ve ana ekrana dönüş; `PretixSearchForbidden` → "Bu cihazın arama yetkisi yok (Pretix güvenlik profili)".
- Elle baskı: çok satırlı alan + canlı önizleme (`renderLabel` 300 ms debounce) + "Bas"; boş metinle buton pasif.
- Ayarlar: §7.9 alanlarının hepsi; "Etkinlik/liste değiştir", "Yazıcı değiştir", "Yazıcı tanı ekranı" (Task 4 debug ekranı), "Logu paylaş" (`share_plus`, dosya yoksa pasif), "Logu temizle" (onaylı), "Cihaz bağlantısını kaldır" (onaylı; `revoke` dener, hata olsa da yerel kimliği siler, gateway'i kapatır).

- [ ] **Step 1: Failing widget testleri** — `search under 3 chars does not query`, `search result tap redeems and pops`, `search forbidden shows profile hint`, `manual print disabled when empty and prints text`, `settings clamps copies and persists`, `remove device clears credentials even if revoke fails`.
- [ ] **Step 2: FAIL** → **Step 3: yaz** → **Step 4: PASS** (`flutter test test/ui/`)
- [ ] **Step 5: Commit** — `feat: search, manual print and settings screens`

---

### Task 14: Yayın hazırlığı

**Files:**
- Create: `THIRD_PARTY_NOTICES.md` (niimbluelib MIT, Bitter OFL, masaüstü projeye atıf), `README.md`, `.github/workflows/ci.yml`, uygulama ikonu (masaüstü `icon.png` uyarlanabilir, `flutter_launcher_icons` dev bağımlılığı ile)
- Modify: `android/app/build.gradle(.kts)` (`applicationId "tr.org.oyd.checkin"`), iOS bundle id `tr.org.oyd.checkin`, görünen ad "OYD Check-in"

- README içeriği: kurulum için Pretix'te cihaz oluşturma adımları; **güvenlik profili** olarak aramaya izin veren profili seçme (kiosk / sipariş verisini gizleyen profiller arama yapamaz); cihaz iptali; yazıcı eşleştirme; log'un yeri ve paylaşımı.
- CI: `flutter analyze`, `flutter test`, `flutter build apk --release` (imzasız/hata ayıklama imzalı; imzalama ve iOS TestFlight yükleme elle).

- [ ] **Step 1: Dosyaları yaz, kimlikleri güncelle**
- [ ] **Step 2: Doğrula** — `flutter analyze` → No issues; `flutter test` → All tests passed; `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk` oluşur; `flutter build ios --no-codesign` (macOS'ta) başarılı.
- [ ] **Step 3: Commit** — `chore: release prep, CI and docs`

---

### Task 15: Uçtan uca saha doğrulaması (elle)

**Files:**
- Create: `docs/verification/2026-xx-xx-e2e.md` (sonuç tablosu: senaryo × Android/iPhone × geçti/kaldı/not)

Pretix test etkinliğinde (2 ürün, en az 5 sipariş: biri iptal, biri ödenmemiş, biri `require_attention` işaretli, biri şirket alanlı) ve gerçek B1 ile, **Android ve iPhone'da ayrı ayrı**:

- [ ] Cihaz kurulumu QR ile; etkinlik + liste seçimi; yazıcı eşleştirme; deneme baskısı.
- [ ] Geçerli bilet → yeşil + etiket, okutmadan etikete süre ölçülür (hedef ≤ 3–4 sn, iyi ağda).
- [ ] Aynı bilet tekrar (3 sn sonra) → "zaten girmiş" → yine de bas.
- [ ] İptal / ödenmemiş → kırmızı, doğru Türkçe metin. `require_attention` → sarı uyarı.
- [ ] Arama ile check-in; elle baskı (Pretix'siz); "Tekrar bas".
- [ ] Basmadan önce onay açıkken: düzenle + bas, iptal.
- [ ] 20 bileti art arda hızlı okutma: kaçan/çift basılan yok.
- [ ] 3 kopya ayarı → 3 etiket.
- [ ] Yazıcıyı kapat → tarama durur; aç → kendiliğinden bağlanır, tarama sürer.
- [ ] Baskı sırasında yazıcıyı kapat → turuncu "check-in yapıldı, etiket basılamadı".
- [ ] Uçak modu → "Bağlantı yok" + "Tekrar dene" → ağ gelince başarılı, Pretix'te tek check-in.
- [ ] Pretix'te cihazı iptal et → "Cihaz yetkisi kaldırılmış".
- [ ] Uygulamayı arka plana al / geri dön → yazıcı bağlantısı ve kamera toparlanır.
- [ ] Log paylaş → JSONL satırları masaüstü şemasıyla uyumlu.
- [ ] Sonuçları dosyaya yaz, bulunan hataları ayrı görev olarak aç. Commit — `docs: e2e verification results`

---

### Task 16: Dahili okuyucu (klavye-gibi giriş) seçeneği

Spec §7.11. Task 15'ten sonra yapılır; kendi saha doğrulaması Zebra terminalde.

**Files:**
- Create: `lib/scan/wedge_assembler.dart`, `lib/scan/wedge_listener.dart`, `test/scan/wedge_assembler_test.dart`, `test/ui/scan_screen_wedge_test.dart`
- Modify: `lib/storage/settings.dart` (`scanSource` alanı), `lib/ui/scan_screen.dart`, `lib/ui/settings_screen.dart`, `lib/ui/setup/pretix_device_step.dart`, `lib/l10n/app_*.arb`, `README.md`, `docs/verification/…-e2e.md`

**Interfaces:**
- Consumes: `CheckinController.onScan` (Task 10), `AppSettings`/`SettingsStore` (Task 8)
- Produces:
  - `enum ScanSource { camera, hardware }`; `AppSettings.scanSource = ScanSource.camera` (JSON: `"camera"` / `"hardware"`, bilinmeyen değer → camera).
  - `class WedgeAssembler { WedgeAssembler({Duration interKeyTimeout = const Duration(milliseconds: 150), int minLength = 4}); String? onCharacter(String ch, DateTime t); String? onTerminator(DateTime t); }` — saf Dart. `onCharacter` önceki karakterden `interKeyTimeout`'tan uzun süre sonra gelirse tamponu sıfırlayıp yeni karakterle başlar; `onTerminator` tampon ≥ `minLength` ise kodu döndürür ve tamponu temizler, değilse `null`.
  - `class WedgeListener extends StatefulWidget { const WedgeListener({required bool active, required ValueChanged<String> onCode, required Widget child}); }` — `HardwareKeyboard.instance.addHandler`; yalnızca `active` iken `KeyDownEvent`'leri tüketir (`true` döner): `event.character` dolu ise `onCharacter`, `LogicalKeyboardKey.enter`/`numpadEnter`/`tab` ise `onTerminator`.
- Ana ekranda `active` = `scanSource == hardware && ModalRoute.of(context)!.isCurrent` (açık diyalog/başka ekran varken pasif). Kurulumun Pretix cihazı adımında da `WedgeListener` (kaynak ayarından bağımsız, her zaman aktif) handshake QR'ını kabul eder.
- `hardware` modunda `MobileScanner` hiç oluşturulmaz (kamera izni istenmez); vizör yerine ARB `scannerReadyHint` = TR "Okuyucu hazır — tetiğe basın" / EN "Scanner ready — press the trigger". Yazıcı bağlı değilken okunan kod controller'a gider, controller zaten `PrinterNotReady` döner (Task 10 kuralı).

- [ ] **Step 1: Failing testler**

```dart
test('assembles code on Enter', ...);                  // 'abc123' 10 ms aralıkla + terminator → 'abc123'
test('gap over 150ms restarts buffer', ...);           // 'xy' + 300 ms bekle + 'abcd' + Enter → 'abcd'
test('shorter than 4 chars ignored', ...);             // 'ab' + Enter → null
test('terminator clears buffer', ...);                 // ikinci Enter → null
testWidgets('hardware mode forwards wedge code to controller', ...);  // tester.sendKeyEvent ile 'abcd'+Enter → FakeController.onScan('abcd')
testWidgets('wedge inactive while dialog open', ...);
testWidgets('hardware mode does not build camera', ...);   // find.byType(MobileScanner) → findsNothing
test('settings scanSource round-trip and unknown falls back to camera', ...);
```

- [ ] **Step 2: FAIL** — `flutter test test/scan/ test/ui/scan_screen_wedge_test.dart test/storage/`
- [ ] **Step 3: Yaz** — `wedge_assembler.dart`, `wedge_listener.dart`, ayar alanı, ekran ve ayarlar değişiklikleri, ARB metinleri.
- [ ] **Step 4: PASS** — `flutter test` (tümü)
- [ ] **Step 5: README'ye Zebra DataWedge ayarı** — profil oluştur → Associated apps: `tr.org.oyd.checkin` / `*`; Barcode input: açık, Decoders'da QR Code açık; Keystroke output: açık, Basic data formatting → "Send ENTER key" açık; Intent output: kapalı. Uygulamada Ayarlar → Okuma kaynağı → Dahili okuyucu.
- [ ] **Step 6: Zebra terminalde doğrula** — DataWedge ayarından sonra: kurulum QR'ı okuyucuyla okunur; geçerli bilet → yeşil + etiket; aynı bilet 3 sn içinde tekrar → yok sayılır; "zaten girmiş" diyaloğu açıkken tetik → diyalog etkilenmez; 20 hızlı okutma → kaçan/çift yok; yazıcı kapalıyken tetik → "Yazıcı bağlı değil". Sonuçlar e2e doğrulama dosyasına eklenir.
- [ ] **Step 7: Commit** — `feat: hardware (keyboard wedge) scanner source`

