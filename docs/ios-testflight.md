# iOS derlemesi ve TestFlight

Bu belge Mac (Apple Silicon) üzerinde ilk iOS derlemesini alıp TestFlight'a
yüklemek içindir. Adımlar Mac'teki bir Claude Code oturumunun da izleyebileceği
şekilde yazıldı: komutlar sırayla çalıştırılır, her adımın "Beklenen" satırı
çıktıyla karşılaştırılır.

> iOS derlemesi bu belge yazılırken hiç denenmemişti (proje Linux'ta
> geliştirildi). İlk derlemede çıkan hatalar düzeltilip bu belgeye işlenmeli.

Sabit değerler:

| | |
|---|---|
| Bundle ID | `tr.org.oyd.checkin` |
| Görünen ad | OYD Check-in |
| Minimum iOS | 15.0 |
| Flutter | 3.47.6 (stable) — Linux'taki geliştirme sürümüyle aynı tutun |
| Sürüm | `pubspec.yaml` → `version: 1.0.0+1` (`+` sonrası derleme numarası) |

## 1. Mac hazırlığı (bir kez)

1. App Store'dan **Xcode**'un güncel sürümünü kurun, bir kez açıp lisansı kabul edin.
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ```
   Xcode → Settings → Components'tan iOS platformu indirilmemişse indirin.
2. Homebrew yoksa kurun (https://brew.sh), sonra:
   ```bash
   brew install cocoapods
   ```
3. Flutter SDK:
   ```bash
   git clone https://github.com/flutter/flutter.git -b stable ~/develop/flutter
   cd ~/develop/flutter && git checkout 3.47.6
   echo 'export PATH="$HOME/develop/flutter/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc
   flutter doctor
   ```
   Beklenen: `Xcode` ve `CocoaPods` satırları ✓. Android satırı ✗ olabilir, önemli değil.
4. Xcode → Settings → Accounts → **+** → Apple ID: Apple Developer Program'a
   üye olan hesapla giriş yapın; ekip (Team) listede görünmeli.

## 2. Apple tarafı (bir kez)

1. https://developer.apple.com/account → Certificates, IDs & Profiles →
   Identifiers → **+** → App IDs → App → Bundle ID (Explicit):
   `tr.org.oyd.checkin`. Ek capability gerekmez.
2. https://appstoreconnect.apple.com → Apps → **+** → New App:
   iOS, ad "OYD Check-in", ana dil Türkçe, Bundle ID yukarıdaki, SKU `oyd-checkin`.

## 3. Projeyi derleme

```bash
cd <repo>
flutter pub get
flutter test
```
Beklenen: tüm testler geçer (Linux'ta 157).

```bash
cd ios && pod install && cd ..
```
Beklenen: `Pod installation complete!`. "base configuration" uyarısı
çıkarsa `ios/Flutter/Debug.xcconfig` / `Release.xcconfig` dosyalarının ilk
satırındaki `#include? "Pods/..."` satırlarını kontrol edin.

İmzalama ekibini bir kez Xcode'da seçin:

```bash
open ios/Runner.xcworkspace
```
Runner hedefi → Signing & Capabilities → **Team** seçin, "Automatically
manage signing" açık kalsın. (Bu, `project.pbxproj`'a `DEVELOPMENT_TEAM`
yazar; değişikliği commit'leyin.)

Önce gerçek bir iPhone'da deneyin (USB ile bağlı, Geliştirici Modu açık):

```bash
flutter run --release
```
Kamera ve Bluetooth izin pencerelerinin Türkçe metinle geldiğini, B1'in
bulunduğunu kontrol edin (`docs/verification/e2e-checklist.md` A bölümü).

## 4. TestFlight'a yükleme

```bash
flutter build ipa --release --build-number=1
```
Beklenen: `build/ios/ipa/*.ipa`. Her yeni yüklemede `--build-number`
artmalı (2, 3, …); kullanıcıya görünen sürüm `pubspec.yaml`'daki `1.0.0`.

Yükleme (biri yeterli):
- Mac App Store'dan **Transporter** → `.ipa` dosyasını sürükleyin → Deliver.
- veya `open build/ios/archive/Runner.xcarchive` → Organizer → Distribute
  App → App Store Connect → Upload.

Derleme App Store Connect → TestFlight sekmesinde 5–30 dk içinde "Ready
to Submit / Testing" olur. Şifreleme sorusu sorulmaz: `Info.plist`'te
`ITSAppUsesNonExemptEncryption = false` var (yalnızca HTTPS kullanılıyor).

## 5. Test edenler

- **Dahili test:** App Store Connect → Users and Access'e eklenen kişiler
  (en fazla 100). İnceleme yok, derleme hemen dağıtılır. İlk deneme için
  bunu kullanın.
- **Harici test (gönüllüler için):** TestFlight → External Testing → yeni
  grup → derlemeyi ekleyin → **Public Link** açın. İlk derleme Beta App
  Review'dan geçer (genelde ~1 gün).

**Beta App Review ve yazıcı:** Uygulama tasarım gereği yazıcı olmadan
çalışmaz. İlk kurulum yazıcı eşleştirmeden bitmez, yazıcı bağlı değilken de
tarama duraklar (tasarım belgesi §7.2). İnceleyicinin elinde B1 olmadığı
için uygulamayı kendisi deneyemez. Donanıma bağlı uygulamalarda Apple'ın
kabul ettiği yol, uygulamanın gerçek cihazla çalıştığını gösteren bir
**video** bağlantısıdır. "Test Information" → Review Notes alanına örneğin:

> Bu uygulama Öz Yazılım Derneği etkinliklerinde gönüllülerin katılımcı
> girişi (check-in) yapması ve NIIMBOT B1 Bluetooth etiket yazıcısından yaka
> kartı basması içindir. Pretix (pretix.eu) bilet sistemine "cihaz" olarak
> bağlanır ve bir NIIMBOT B1 yazıcı olmadan kullanılamaz. Kurulum, QR
> okutma ve baskıyı gösteren video: <bağlantı>

Pretix'e inceleme için ayrı bir cihaz açıp kurulum QR'ını da ekleyebilirsiniz.
İnceleme bitince o cihazı Pretix'ten iptal edin.

Gönüllü sayısı azsa ve hepsini App Store Connect'e kullanıcı olarak
ekleyebiliyorsanız, **dahili test** incelemeye hiç girmeden aynı işi görür.

TestFlight derlemeleri **90 gün** sonra sona erer; etkinlikten önce taze
derleme yükleyin.
