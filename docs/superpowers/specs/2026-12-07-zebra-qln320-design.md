# Zebra QLn320 yazıcı desteği — tasarım

Tarih: 2026-12-07 · Durum: onaylandı (2026-12-07), plan bekliyor
İlgili: `docs/superpowers/specs/2026-12-06-oyd-checkin-mobile-design.md` (ana tasarım)

## 1. Amaç

OYD'nin elinde NIIMBOT B1'e ek olarak bir **Zebra QLn320** mobil etiket
yazıcısı var. İçine B1 ile aynı **50×30 mm** etiket rulosu takıldı. Bu
yazıcının da check-in uygulamasında etiket yazıcısı olarak seçilebilmesi
isteniyor (ikinci masa / yedek yazıcı).

Kullanıcının kararları:
- **Yalnızca Android.** iOS'ta Zebra'ya klasik Bluetooth ile bağlanmak
  Apple MFi + Zebra uygulama onayı gerektiriyor. Bu kapsam dışı.
- **Bağlantı: klasik Bluetooth (SPP/RFCOMM)**, uygulamanın içinde yazılan
  küçük bir Kotlin köprüsüyle (yaklaşım 1, aşağıda).
- §3'teki kullanıcı davranışı sohbette onaylandı.

## 2. Hedefler / hedef olmayanlar / anti-hedefler

Hedefler:
- Kurulumdaki ve "Yazıcıyı değiştir" ekranındaki yazıcı listesinde,
  Android'de eşleşmiş klasik Bluetooth cihazları da görünür ve seçilebilir.
- Seçilen Zebra'ya check-in, tekrar bas, elle baskı ve test baskısı B1'deki
  gibi çalışır. Kopya sayısı ve koyuluk ayarları uygulanır.
- B1 için var olan bütün kurallar Zebra için de geçerlidir. Yazıcı bağlı
  değilken tarama duraklar. Bağlantı koparsa otomatik yeniden bağlanılır.
  Baskı başarısızsa "baskı alınamadı" sonucu gösterilir ve "Tekrar bas"
  çalışır.
- Kağıt bitti, kapak açık ve duraklatıldı durumları algılanır ve Türkçe
  gösterilir.

Hedef olmayanlar:
- iOS'ta Zebra (MFi). Wi-Fi/TCP ile baskı (ileride kolayca eklenebilir,
  şimdi değil). Uygulama içinden klasik Bluetooth **keşfi/eşleştirmesi**
  (eşleştirme Android ayarlarından yapılır).
- Zebra'nın Link-OS SDK'sı: kapalı lisans, GPL-3.0 ile bağdaşmıyor.
- Aynı telefonda aynı anda iki yazıcı. Telefon başına tek yazıcı kalır.
- Zebra dışındaki klasik Bluetooth yazıcılar. Listede görünebilirler ama
  ZPL konuşmayan bir cihaz seçilirse baskı başarısız olur. Bu kabul edilir.

Anti-hedefler:
- B1 yolunda davranış değişikliği ya da gerileme. B1'in mevcut testlerinin
  **doğrulamaları** değişmez. §5.1'deki imza değişiklikleri yüzünden
  (`connector`, `use`, `usePrinter`) test dosyalarındaki kurulum satırları ve
  sahte sınıflar güncellenebilir (tasarımcının kararı).
- Check-in yapılıp etiketin "basıldı" sayılması ama aslında basılmaması.
  Zebra'da "basıldı" ancak yazıcı işi bitirdiğini bildirince denir (§5.4).

## 3. Kullanıcının gördüğü

1. Zebra bir kez **Android Ayarlar → Bluetooth**'tan eşleştirilir. Zebra
   cihaz adı genelde seri numarasıdır, örneğin `XXQLN21-12345`.
2. Kurulumun "Yazıcı" adımında (ve Ayarlar → Yazıcıyı değiştir'de) B1
   taraması aynen sürer. Altında **"Eşleşmiş Bluetooth cihazları"** başlıklı
   bir bölüm, Android'in eşleşmiş klasik cihaz listesini gösterir. iOS'ta
   bu bölüm yoktur.
   ```
   Yazıcı seç
    B1-A3F2              (Bluetooth LE)
    ── Eşleşmiş Bluetooth cihazları ──
    XXQLN21-12345        (Zebra)
    [Tekrar tara]
   ```
   Eşleşmiş listede yalnızca klasik ya da çift modlu cihazlar gösterilir.
   Kulaklık gibi cihazlar Android sınıf bilgisine göre elenebilir; bu
   builder'ın kararı (§8). Liste boşsa bir ipucu gösterilir: "Zebra
   yazıcıyı önce Android Bluetooth ayarlarından eşleştirin."
3. Seçimden sonra akış aynıdır: bağlan → test baskısı → bitti.
4. **Yazıcı tanı ekranında**, seçili yazıcı Zebra ise:
   - **"Etiketi kalibre et"** düğmesi `~JC` gönderir. İlk kullanımda ve
     rulo değişince bir kez basılır.
   - **"Yatay kaydırma"** ayarı (nokta, −100…+100, varsayılan 0) ve bunu
     denemek için test baskısı. Gerekçe için bkz. §5.2.
   - Son `~HS` yanıtının okunur hâli gösterilir.
5. Yazıcı arızaları, baskı denenirken yazıcı durum sorgusuyla (`~HS`)
   algılanır: kağıt yok, kafa/kapak açık, duraklatılmış, arabellek dolu.
   Bu durumda baskı gönderilmez ve sonuç "baskı alınamadı" olur. Hata
   metni Türkçedir, örneğin "Zebra: kağıt bitti". Check-in Pretix'te
   yapılmışsa yapılmış kalır; "Tekrar bas" ile tekrar denenir. Bu, B1'deki
   PrintFailed davranışıyla aynıdır.

## 4. Yaklaşımlar

1. **Uygulama içinde kendi Kotlin köprümüz (seçildi).** MethodChannel ve
   EventChannel üzerinden Android `BluetoothAdapter.bondedDevices`,
   `BluetoothDevice.createRfcommSocketToServiceRecord(SPP)` ve
   okuma/yazma. Yaklaşık 150 satır. Dış bağımlılık ve lisans riski yok,
   tam kontrol bizde. Bedeli: Kotlin tarafı otomatik testlenmiyor, sahada
   doğrulanıyor.
2. **Hazır Flutter klasik Bluetooth paketi** (`flutter_classic_bluetooth`,
   `bluetooth_serial_next` vb.). Daha az kod. Ama bu paketler çoğunlukla
   tek kişilik ya da doğrulanmamış yayıncıların projeleri; eskisi
   (`flutter_bluetooth_serial`) 2021'den beri ölü. B1'de de
   `flutter_blue_plus` 2.x lisans riskinden kaçınılmıştı. Seçilmedi.
3. **Zebra Link-OS SDK.** Kapalı lisans, GPL-3.0 ile uyumsuz, ihtiyacın
   çok ötesinde. Elendi.

## 5. Teknik tasarım

### 5.1 Katmanlar

Bugün `PrinterConnectionManager` (lib/printer/printer_connection.dart)
B1'e sabit: `connector` bir `NiimbotTransport` döndürür, yönetici
`B1Printer` kurar, `negotiate`/`heartbeat`/`print` çağırır. Değişiklik:

- **`PrinterDriver` arayüzü** (yeni, lib/printer/): `Future<void> open()`
  (B1: negotiate; Zebra: ilk `~HS`), `Future<bool> heartbeat()`,
  `Future<void> print(LabelBitmap bmp, {copies, density, labelType})`,
  `Stream<bool> get connected`, `Future<void> close()`.
  `B1Printer` ve transport'u bir `B1Driver` sarmalayıcısıyla bu arayüze
  uyar. B1'in protokol kodu değişmez.
- `PrinterConnectionManager.connector` artık
  `Future<PrinterDriver> Function(PrinterRef ref)` olur. Yeniden bağlanma,
  heartbeat (5 sn, 3 kaçırma → kopma), nesil sayacı ve `printing`
  bayrağı aynen kalır ve iki sürücü için ortak çalışır.
- **`PrinterRef`** = `{kind: b1 | zebra, id, name}`. Android'de BLE
  remoteId ve klasik adres ikisi de MAC adresi olduğu için tür ayrı
  tutulmalı.
- **`ZebraDriver`** (yeni, saf Dart): bir `ByteTransport` üzerinden ZPL
  gönderir, `~HS` ile durum okur. Testleri sahte transport ile yazılır.
  `open()`: `~HS` gönderir. 3 sn'de yanıt yoksa SGD
  `! U1 getvar "device.languages"` ile dil modu sorulur (SGD her modda
  yanıt verir). Yanıt ZPL içermiyorsa (örn. `line_print`, `cpcl`)
  `PrinterFault("Zebra ZPL modunda değil")` fırlatılır ve bağlantı
  "bağlanamadı" olarak gösterilir. Ne yapılacağı için bkz. §5.8.
- **`ClassicBtTransport`** (yeni, Dart + Kotlin): §5.5.
- `NiimbotTransport` arayüzü (write / incoming / connected / close) zaten
  genel bir bayt borusu. Builder isterse adını `ByteTransport` yapar ya da
  Zebra aynısını kullanır.

### 5.2 Etiket ve ZPL

- Görsel: B1 ile **aynı** `renderLabel(text, settings.labelSpec)` çıktısı
  (varsayılan 384×240, 1 bit, MSB önce, 1 = siyah). İki yazıcının kartı
  birebir aynı görünür.
- QLn320: 203 dpi (8 nokta/mm), kafa 72 mm = 576 nokta. 50×30 etiket =
  400×240 nokta.
- İş şablonu (tek iş, tüm kopyalar):
  ```
  ^XA
  ^MNY                    aralıklı (gap) etiket
  ^PW400 ^LL240           etiket genişliği/uzunluğu (nokta)
  ^LS{kaydirma}           yatay kaydırma ayarı (varsayılan 0)
  ^MD{koyuluk}            ayarlardaki koyuluk 1..5 → -10,-5,0,+5,+10
  ^PQ{kopya}
  ^FO{x},0^GFA,{toplam},{toplam},{satirBayt},{HEX}^FS
  ^XZ
  ```
  - `x = (400 − bmp.width) / 2` (384 için 8): görsel etikette ortalanır.
  - `^GFA` verisi ASCII hex olarak gönderilir (384×240 → 11.520 bayt →
    23.040 karakter). Sıkıştırma (Z64) gerekmez.
  - ZPL'de 1 = siyah; `LabelBitmap` ile aynı, ters çevirme yok.
  - Etiket ölçüsü: `^PW`/`^LL`, ayarlardaki `labelWidth`/`labelHeight`
    yerine **sabit 400×240** kullanılır, çünkü o ayarlar B1'in 384 noktalık
    kafasına göre. Builder'ın kararı (§8).
- **Ortalama riski:** QLn'in dar etiketi kafanın neresinde tuttuğu
  (ortada mı, solda mı) ve `^PW`'nin bunu nasıl ele aldığı sahada
  belirlenecek. "Yatay kaydırma" ayarı (`^LS`) bunun için var. Saha testi
  sonucu varsayılan değer güncellenebilir.
- `labelType` Zebra'da kullanılmaz (`^MNY` sabit).

### 5.3 Durum (`~HS`)

- `~HS` yanıtı üç satırdır, her biri STX (0x02) … ETX (0x03) arasında,
  virgülle ayrılmış alanlar. Kullanılan alanlar:
  - Satır 1: `kağıt bitti` (2. alan), `duraklatıldı` (3. alan),
    `arabellekteki format sayısı` (5. alan), `arabellek dolu` (6. alan).
  - Satır 2: `kafa açık` (3. alan), `partideki kalan etiket` (9. alan).
  - Alan sırası Zebra ZPL Programlama Kılavuzu'ndaki `~HS` tanımından
    doğrulanmalı. Ayrıştırıcı birim testleri bu kılavuzdaki örnek yanıtla
    yazılır.
- Heartbeat = `~HS` gönder, 3 sn içinde üç satırın da gelmesini bekle.
  Gelirse `true` döner. Kağıt bitti gibi durumlar heartbeat'i
  düşürmez; bağlantı canlı sayılır. Bunlar baskıda yakalanır.
- Gelen baytlar parça parça gelir; STX…ETX çerçeveleyici bir durum
  makinesiyle birleştirilir (B1'deki `PacketReader` gibi).

### 5.4 Baskı akışı (ZebraDriver.print)

1. `~HS`: kağıt yok / kafa açık / duraklatılmış / arabellek dolu ise
   `PrinterFault(Türkçe mesaj)` fırlatılır (`PrinterException` alt sınıfı).
   Bu yüzden `CheckinController._print` bugünkü haliyle PrintFailed üretir;
   controller değişmez.
2. Baskı sayacı okunur: SGD `! U1 getvar "odometer.total_label_count"`
   (Link-OS; yanıt tırnak içinde bir sayı). Buna `başlangıç` denir.
3. ZPL işi gönderilir. Transport, işi MTU/soket sınırına göre parçalar.
4. Tamamlanma (tasarımcının kararı): 300 ms arayla sayaç ve `~HS`
   yoklanır. **Sayaç `başlangıç + kopya`'ya ulaşınca** baskı tamamdır.
   "Arabellek 0/0" tek başına tamamlanma sayılmaz, çünkü `~HS` işin
   kendisinden önce yanıtlanabilir ve yanlış "basıldı"ya yol açar.
   - Soyma (peel) modunda `~HS` 2. satır "etiket alınmayı bekliyor"
     bayrağı ilerleme sayılır, zaman aşımını sıfırlar.
   - Yoklama sırasında kağıt bitti ya da kafa açık görülürse
     `PrinterFault`.
   - Zaman aşımı: son ilerlemeden (sayaç artışı ya da bekleyen etiket)
     itibaren 10 sn. Aşılırsa `PrinterTimeout`.
   - Sayaç okunamazsa (SGD yanıt vermiyorsa) baskı **başarısız** sayılır
     (`PrinterFault("Zebra baskıyı doğrulayamadı")`): anti-hedef
     gereği emin olunmayan baskı "basıldı" denmez.
5. Arıza ya da zaman aşımında yazıcıdaki iş **`~JA` ile iptal edilir**
   (tasarımcının kararı). Gerekçe: arıza giderilince eski iş kendiliğinden
   basılırsa, görevli de "Tekrar bas"a basmışsa iki kart çıkar. İptalden
   sonra "Tekrar bas" tüm kopyaları yeniden basar.
6. Bütün çağrılar B1'deki gibi tek bir kilit (mutex) altında: heartbeat
   ile baskı yanıtları karışmaz. SGD yanıtı (`"..."`) ve `~HS` çerçeveleri
   (STX…ETX) aynı okuyucuda ayrıştırılır.

### 5.5 Klasik Bluetooth köprüsü (Android, Kotlin)

- Konum: `android/app/src/main/kotlin/.../ClassicBtPlugin.kt`,
  `MainActivity`'de kaydedilir.
- `MethodChannel('oyd/bt_classic')`:
  - `bondedDevices` → `[{address, name, type, majorClass}]`.
  - `connect(address)`: SPP UUID `00001101-0000-1000-8000-00805F9B34FB`
    ile `createRfcommSocketToServiceRecord`. Başarısızsa bir kez
    `createInsecureRfcommSocketToServiceRecord` denenir. Bağlanmadan önce
    keşif (`cancelDiscovery`) durdurulur. Bağlantı bir arka plan
    iş parçacığında kurulur, zaman aşımı 10 sn.
  - `write(address, bytes)`.
  - `close(address)`.
- `EventChannel('oyd/bt_classic/events')`: `{address, data}` ve
  `{address, connected: false}` olayları. Okuma ayrı bir iş parçacığında
  `InputStream.read` döngüsüyle yapılır, `-1` veya istisna kopma sayılır.
- İzinler: manifest'te `BLUETOOTH_CONNECT` (31+) ve eski `BLUETOOTH`
  (≤30) zaten var. Android 12+ çalışma zamanı izni `BLUETOOTH_CONNECT`
  istenmemişse istenir. Bugün B1 taraması sırasında `flutter_blue_plus`
  bunu istiyor; Zebra listesi taramadan bağımsız olduğu için izin kontrolü
  köprüde ya da `permission` hatası Dart'a dönüp orada yapılır. Builder'ın
  kararı.
- Dart tarafında `ClassicBtTransport` bu kanalları `ByteTransport`
  arayüzüne sarar. `Platform.isAndroid` değilse hiç oluşturulmaz.

### 5.6 Ayarlar ve geçiş

- `AppSettings`'e `printerKind` (`b1` | `zebra`, varsayılan `b1`) ve
  `zebraShiftDots` (−100…+100, varsayılan 0) eklenir. Eski `settings_v1`
  kayıtlarında alan yoksa `b1` sayılır. Mevcut kurulumlar etkilenmez.
- `AppServices.usePrinter` bir `PrinterRef` alır ve `printerKind`'ı da
  kaydeder. Açılışta otomatik bağlanma türe göre doğru connector'ı seçer.
- `PrintLogEntry.printer_name` zaten var. Değişiklik yok.

### 5.7 Arayüz değişiklikleri

- `printer_step.dart`: B1 sonuçlarının altına eşleşmiş cihazlar bölümü
  (yalnızca Android). Seçince `usePrinter(PrinterRef(kind: zebra, …))`.
- `debug_printer_screen.dart`: tür Zebra ise kalibrasyon düğmesi, kaydırma
  ayarı ve `~HS` dökümü. B1'e özgü bölümler (paket dökümü vb.) Zebra'da
  gizlenir ya da Zebra karşılığını gösterir.
- Yeni Türkçe/İngilizce metinler ARB'ye `tool/gen_arb.py` ile eklenir.

### 5.8 Yazıcının kalıcı ayarları

Kullanıcının kararı: OYD'nin QLn320'si yalnızca bu iş için kullanılıyor;
uygulama yazıcının kalıcı ayarlarını **yalnızca açık bir düğmeyle**
değiştirebilir, kendiliğinden asla.

- Yazıcı tanı ekranında (tür Zebra iken) **"Yazıcıyı hazırla"** düğmesi.
  Basınca sırayla:
  1. `! U1 setvar "device.languages" "zpl"` → ZPL moduna al.
  2. `^XA^MNY^JUS^XZ` → aralıklı etiket türünü kalıcı kaydet.
  3. `~JC` → etiket kalibrasyonu.
  4. `~HS` ile doğrula. Başarılıysa "Yazıcı hazır", değilse hata metni.
  SGD komut adları ve dil değeri (`zpl` / `hybrid_xml_zpl`) QLn320 SGD
  kılavuzundan doğrulanmalı.
- `open()` ZPL modunda olmayan bir yazıcı bulursa (§5.1) hata metni
  "Zebra ZPL modunda değil — Ayarlar → Yazıcı tanı → Yazıcıyı hazırla"
  olur. Bu durumda yeniden bağlanma döngüsü tanı ekranına girişi
  engellememeli: tanı ekranı bağlantıyı kendisi kurar ve `open()`'daki
  dil denetimini atlar (B1 tanı ekranının bağlantıyı devralmasıyla aynı
  desen).
- "Etiketi kalibre et" düğmesi (§3) ayrıca kalır: rulo değişince yalnızca
  kalibrasyon yeterli.

### 5.9 Derleme bayrağı (kullanıcının isteği)

Zebra desteği şimdilik **ayrı bir derlemede** açılır:
`--dart-define=OYD_ZEBRA=true`. Dart'ta
`const zebraEnabled = bool.fromEnvironment('OYD_ZEBRA')`.

- Bayrak kapalıyken (varsayılan derleme, TestFlight ve Play): eşleşmiş
  cihazlar bölümü, Zebra tanı öğeleri ve Zebra connector'ı hiç görünmez /
  kullanılmaz. Davranış bugünküyle aynıdır. Kayıtlı ayarlarda
  `printerKind: zebra` varsa (Zebra derlemesinden normal derlemeye
  geçilmişse), yazıcı seçilmemiş sayılır ve kurulumun yazıcı adımı açılır.
- Kotlin köprüsü iki derlemede de derlenir ama yalnızca bayrak açıkken
  Dart'tan çağrılır. (Tasarımcının kararı: ayrı Android flavor'ı yerine
  tek bayrak. Uygulama kimliği aynı kalır; aynı telefona ikisi birlikte
  kurulamaz, biri diğerini günceller.)
- Ayarlar ekranındaki sürüm satırında Zebra derlemesi "(Zebra)" ekiyle
  gösterilir.
- CI: `android` işi iki APK üretir: `oyd-checkin-apk` (bugünkü) ve
  `oyd-checkin-zebra-apk` (`--dart-define=OYD_ZEBRA=true`).
- Testler: Zebra'ya özgü birim testleri bayraktan bağımsız çalışır
  (sürücü, ZPL, ayrıştırıcı). Arayüzdeki görünürlük, bayrağı bir parametre
  olarak alan widget'larla iki durumda da test edilir. `flutter test`
  varsayılan bayrakla çalışır.

## 6. Test

- Birim (Dart, CI'da): ZPL üretimi (bilinen küçük bir bitmap için beklenen
  metin; ortalama, kopya, koyuluk eşlemesi, kaydırma), `~HS` ayrıştırıcı
  (parçalı gelen bayt, normal/kağıt yok/kafa açık/duraklatılmış örnekleri),
  ZebraDriver akışı (sahte transport ile: arıza → PrinterFault, tamamlanma
  yoklaması, zaman aşımı, heartbeat), ayar geçişi (`printerKind` yokken
  `b1`), `PrinterConnectionManager`'ın iki sürücü türüyle yeniden bağlanma
  davranışı, yazıcı adımında eşleşmiş cihaz bölümü (widget testi; sahte
  servis).
- B1'in bütün mevcut testleri değişmeden geçer.
- Kotlin köprüsü: otomatik test yok. `docs/verification/e2e-checklist.md`'e
  **D. Zebra QLn320** bölümü eklenir: eşleştirme, listede görünme, test
  baskısı, kalibrasyon, ortalama/kaydırma, 3 kopya, kağıt bitti / kapak açık
  uyarıları, yazıcıyı kapatıp açınca yeniden bağlanma, uyku modundan sonra
  baskı, art arda 20 hızlı okutma, Zebra el terminali (dahili okuyucu)
  ile birlikte kullanım.

## 7. Riskler

- **Etiketin ortalanması** (§5.2): kaydırma ayarıyla sahada çözülür.
- **QLn uyku modu:** boşta Bluetooth'u kapatıyor olabilir. 5 sn'lik
  heartbeat bunu muhtemelen engeller. Engellemezse yeniden bağlanma devreye
  girer. Sahada bakılacak.
- **NIIMBOT etiket rulosu:** aralık algılama ilk kalibrasyondan sonra
  çalışmalı. Çalışmazsa `^MNY` yerine siyah işaret ya da sürekli mod
  değerlendirilir.
- **Eşleştirme PIN'i:** bazı QLn'ler eşleştirmede PIN ister (genelde
  `0000`/`1234`). Kılavuza ve README'ye not düşülür.

## 8. Builder'a bırakılanlar

- Eşleşmiş listenin filtrelenmesi (cihaz sınıfına göre eleme mi, hepsi mi).
- `NiimbotTransport` adının genelleştirilip genelleştirilmeyeceği.
- İzin kontrolünün köprüde mi Dart'ta mı yapılacağı.
- `^PW`/`^LL` için sabit 400×240 yerine ayarlardan türetme (B1 ayarlarını
  bozmadan yapılabiliyorsa).
- Kotlin kodu yerleşimi ve iş parçacığı modeli (§5.5'teki davranış
  korunarak).
