# OYD Check-in

Etkinlik girişinde **laptop olmadan** check-in: telefon bileti okur, [Pretix](https://pretix.eu)'te
check-in yapar ve **NIIMBOT B1** etiket yazıcısına **Bluetooth** ile isim etiketi basar.
Android ve iOS (Flutter). Masaüstü sürüm: [ooguz/niimbot-printer](https://github.com/ooguz/niimbot-printer).

Özellikler:

- Kamera ile sürekli QR okuma (veya Zebra gibi terminallerde dahili okuyucu) → Pretix `checkinrpc/redeem` → etiket
- Zaten girmiş bilet için "yine de bas?", isim/sipariş koduyla **arama**, Pretix'siz **elle baskı**, **tekrar bas**
- Basmadan önce metni onaylama (isteğe bağlı)
- Masaüstüyle aynı etiket görünümü (384×240, Bitter, sığana kadar küçülen yazı)
- Telefonda JSONL baskı logu, paylaş menüsüyle dışa aktarma
- Türkçe / İngilizce arayüz

Tasarım: `docs/superpowers/specs/2026-12-06-oyd-checkin-mobile-design.md`.

## Etkinlik öncesi kurulum (Pretix tarafı)

1. Pretix yönetim panelinde **Organizatör → Cihazlar → Yeni cihaz** oluşturun.
   - Cihazın erişebileceği etkinlikleri seçin.
   - **Güvenlik profili:** check-in ve **arama** yapabilen bir profil seçin
     (ör. "Full device access" / pretixSCAN profili). Kiosk veya sipariş verisini gizleyen
     profiller arama yapamaz; uygulama bu durumda "Bu cihazın arama yetkisi yok" der.
2. Panel bir **kurulum QR kodu** gösterir. Bu kod **tek kullanımlıktır**; her telefon için ayrı cihaz oluşturun.
3. Etkinlik sonrası (veya telefon kaybolursa) cihazı panelden **iptal edin**. Uygulamada
   **Ayarlar → Cihaz bağlantısını kaldır** da cihazı iptal etmeyi dener.

## Telefonda kurulum

1. Uygulamayı açın, Pretix kurulum QR'ını okutun (veya adres + kodu elle girin).
   Pretix kullanmayacaksanız **Pretix olmadan devam et** (yalnızca elle baskı).
2. Etkinliği ve check-in listesini (en az bir) seçin.
3. B1'i açın, listeden seçin. Uygulama yazıcıyı hatırlar ve bağlantı koparsa kendisi yeniden bağlanır.
4. İsterseniz deneme etiketi basın.

Bir B1 aynı anda **tek telefona** bağlanabilir: her masa = bir telefon + bir B1.

## Dahili okuyucu (Zebra vb. el terminalleri)

Kamera yerine terminalin dahili okuyucusu kullanılabilir: **Ayarlar → Okuma kaynağı → Dahili okuyucu**.
Okuyucu kodu klavye gibi gönderir (keystroke), sonuna Enter ekler. Zebra'da bir kez **DataWedge** ayarı gerekir:

1. DataWedge → yeni profil (ör. "OYD Check-in").
2. **Associated apps:** `tr.org.oyd.checkin`, aktivite `*`.
3. **Barcode input:** açık; *Decoders* içinde **QR Code** açık.
4. **Keystroke output:** açık; *Basic data formatting* → **Send ENTER key** açık;
   *Key event options* → **Send characters as events** açık (aksi halde DataWedge metni
   yalnızca odaklı bir metin alanına yazar ve uygulama sadece Enter'ı görür).
5. **Intent output:** kapalı.

Aynı mekanizma telefona bağlı Bluetooth HID (klavye modlu) okuyucularla da çalışır.
Kurulumdaki Pretix cihaz QR'ı da okuyucuyla okutulabilir.

## Zebra QLn320 yazıcı (yalnızca Android, ayrı derleme)

NIIMBOT B1'e ek olarak Zebra QLn320, klasik Bluetooth ve ZPL ile kullanılabilir.
Şimdilik ayrı bir derlemede açıktır; normal derlemede hiçbir Zebra seçeneği görünmez.
CI her `main` derlemesinde `oyd-checkin-zebra-apk` adıyla bu sürümü de üretir.

```bash
flutter build apk --release --dart-define=OYD_ZEBRA=true
```

1. Zebra'yı **Android Ayarlar → Bluetooth**'tan eşleştirin (PIN sorarsa genelde `0000` ya da `1234`).
2. Uygulamada yazıcı adımında **Eşleşmiş Bluetooth cihazları** altından seçin.
   Liste boşsa ya da izin hatası görürseniz izni verip **Tekrar tara**'ya basın.
3. İlk kullanımda **Ayarlar → Yazıcı tanı ekranı → Yazıcıyı hazırla**: yazıcıyı ZPL moduna alır,
   aralıklı etiketi kalıcı kaydeder ve kalibre eder. Yazıcının ayarlarını yalnızca bu düğme değiştirir.
4. Rulo değişince **Etiketi kalibre et**. Etiket yana kayık basılıyorsa **Yatay kaydırma** (nokta;
   8 nokta = 1 mm) ile düzeltip **Test baskısı** ile deneyin.

Baskı ancak Zebra'nın baskı sayacı kopya sayısı kadar artınca "basıldı" sayılır. Kağıt bitti,
kapak açık ya da zaman aşımında yazıcıdaki iş iptal edilir; "Tekrar bas" ile yeniden basılır.

## Baskı logu

Her baskı uygulamanın kendi alanındaki `print.log` dosyasına (JSONL) yazılır;
alanlar masaüstüyle uyumludur, ek olarak `reprint`, `lookup` (`scan`/`search`),
`device_name`, `printer_name`. **Ayarlar → Logu paylaş / Logu temizle**.
Log isim içerir; Android'de yedeklemeye dahil edilmez.

## Geliştirme

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # bağlı telefonda
```

- Arayüz metinleri: `tool/gen_arb.py` (tek tablo) → `python3 tool/gen_arb.py && flutter gen-l10n`
- Protokol referans baytları: `python3 tool/gen_golden_packets.py`
- Yazıcı sorunları için **Ayarlar → Yazıcı tanı ekranı**: tarama, bağlanma, test deseni,
  paket zamanlamaları ve gönderilen/alınan paketlerin hex dökümü (paylaşılabilir).

### Yayın

- Android: `flutter build apk --release` / `flutter build appbundle` (imzalama ayarları
  `android/key.properties` ile, depoya eklenmez). Play dahili test + GitHub Releases'te APK.
- iOS: macOS'ta `flutter build ipa`, TestFlight'a yükleme. Deployment target 15.0.
- CI (`.github/workflows/ci.yml`): analyze, test, imzasız release APK (normal ve Zebra derlemesi).

## Lisans

GPL-3.0-or-later. Üçüncü taraf bileşenler: `THIRD_PARTY_NOTICES.md`.
