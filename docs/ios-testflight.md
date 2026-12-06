# iOS derlemesi ve TestFlight

Bu belge Mac (Apple Silicon) üzerinde ilk iOS derlemesini alıp TestFlight'a
yüklemek içindir. Adımlar Mac'teki bir Claude Code oturumunun da izleyebileceği
şekilde yazıldı: komutlar sırayla çalıştırılır, her adımın "Beklenen" satırı
çıktıyla karşılaştırılır.

> İlk Mac derlemesi 2026-12-07'de alındı (macOS 15.7, Xcode 26.3, CocoaPods
> 1.17.0, Flutter 3.47.6). Karşılaşılan sorunlar ilgili adımlara ve sondaki
> "İlk derleme notları" bölümüne işlendi.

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
   sudo xcodebuild -license accept
   sudo xcodebuild -runFirstLaunch
   ```
   Kontrol: `xcode-select -p` → `/Applications/Xcode.app/Contents/Developer`
   (Command Line Tools'u gösteriyorsa `xcodebuild` "requires Xcode" hatası
   verir), `xcodebuild -version` → Xcode sürümü.
   Xcode → Settings → Components'tan iOS platformu indirilmemişse indirin.
2. Homebrew yoksa kurun (https://brew.sh), sonra:
   ```bash
   brew install cocoapods
   ```
   CocoaPods UTF-8 olmayan bir terminalde uyarı verir/bozulabilir. `pod`
   çalıştırılan kabukta `export LANG=en_US.UTF-8` olsun.
3. Flutter SDK:
   ```bash
   git clone https://github.com/flutter/flutter.git -b stable ~/develop/flutter
   cd ~/develop/flutter && git checkout 3.47.6
   echo 'export PATH="$HOME/develop/flutter/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc
   flutter doctor
   ```
   Beklenen: `Xcode` satırı ✓ (bu Flutter sürümü CocoaPods'u ayrı satırda
   göstermiyor; `pod --version` ile kontrol edin). Android ve Chrome ✗
   olabilir, önemli değil. Etikete göre checkout yapıldığı için Flutter
   satırında `Channel [user-branch]` / "unknown channel" uyarısı çıkar;
   zararsızdır, `flutter --version` 3.47.6 göstermeli.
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
Beklenen: tüm testler geçer (Linux'ta 157; macOS'ta 156 geçer + 1 atlanır:
`golden: Ada Lovelace` yalnızca Linux'ta karşılaştırılır, çünkü macOS font
kenarlarını farklı rasterize ediyor, ~%0,5 piksel farkı).

```bash
flutter precache --ios
cd ios && pod install && cd ..
```
`pod install` elle çalıştırılacaksa önce `flutter precache --ios` gerekir
(yoksa "Flutter.xcframework must exist" hatası). Beklenen: `Pod installation
complete!`. İlk `pod install` `project.pbxproj`, `Runner.xcworkspace` ve
`Podfile.lock`'u değiştirir; bunlar repoda commit'li (Pods/ klasörü değil).
"base configuration" uyarısı çıkarsa `ios/Flutter/Debug.xcconfig` /
`Release.xcconfig` / `Profile.xcconfig` dosyalarının ilk satırındaki
`#include? "Pods/..."` satırlarını ve Runner hedefinin her yapılandırmasının
bu dosyalardan birine bağlı olduğunu kontrol edin.

İmzasız bir derlemeyle derleme hatası olmadığını doğrulayın:

```bash
flutter build ios --release --no-codesign
```
Beklenen: `✓ Built build/ios/iphoneos/Runner.app` (~20 MB, M-serisi Mac'te
ilk derleme ~2 dk). "flutter_blue_plus does not support Swift Package
Manager" uyarısı beklenen bir durum (eklenti CocoaPods'tan geliyor).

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
Beklenen: `✓ Built IPA to build/ios/ipa` (~23 MB, arşiv+IPA ~2 dk). Her yeni yüklemede `--build-number`
artmalı (2, 3, …); kullanıcıya görünen sürüm `pubspec.yaml`'daki `1.0.0`.

Yükleme (biri yeterli):
- Komut satırından, Xcode'da oturum açmış Apple hesabıyla (ilk yükleme
  böyle yapıldı):
  ```bash
  xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive \
    -exportOptionsPlist ios/ExportOptions.upload.plist \
    -exportPath build/ios/upload -allowProvisioningUpdates
  ```
  Beklenen: `Upload succeeded.` ve `** EXPORT SUCCEEDED **`. Yükleme
  `--build-number` ile verilen numarayı kullanır
  (`manageAppVersionAndBuildNumber = false`).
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

## İlk derleme notları (2026-12-07)

İlk Mac derlemesinde (Mac mini, Apple Silicon, macOS 15.7.5, Xcode 26.3,
CocoaPods 1.17.0, Flutter 3.47.6) karşılaşılanlar ve yapılan düzeltmeler:

- **xcode-select Command Line Tools'u gösteriyordu.** Xcode kurulu olsa da
  `xcodebuild` çalışmıyordu; §1'deki `xcode-select -s` adımı zorunlu.
- **Golden testi macOS'ta %0,47 farkla düşüyordu.** Golden Linux'ta (CI)
  üretiliyor; test artık yalnızca Linux'ta karşılaştırma yapıyor
  (`test/label/label_renderer_test.dart`, `skip: !Platform.isLinux`).
  Golden'ı güncellemek gerekirse Linux'ta `flutter test --update-goldens`.
- **`pod install` "Flutter.xcframework must exist" hatası.** Elle
  `pod install` öncesi `flutter precache --ios` gerekiyor
  (`flutter build`/`flutter run` bunu kendisi yapar).
- **Profile yapılandırması için "base configuration" uyarısı.** Runner'ın
  Profile yapılandırması `Release.xcconfig`'e bağlıydı. `ios/Flutter/Profile.xcconfig`
  eklendi (`Pods-Runner.profile.xcconfig` + `Generated.xcconfig`) ve Profile
  yapılandırması ona bağlandı. Uyarı kalktı.
- **Pods entegrasyonu commit'lendi:** `project.pbxproj`, `Runner.xcworkspace`,
  `Podfile.lock`.
- `flutter build ios --release --no-codesign` hatasız tamamlandı.
- **Team seçimi:** Xcode `DEVELOPMENT_TEAM = 37JDFKG2P3`'ü Runner'ın üç
  yapılandırmasına yazdı ve proje dosyasını kendi biçimine çevirdi
  (`objectVersion = 60`). Bu değişiklik commit'lendi.
- **`flutter build ipa --release --build-number=1` başarılı:** arşiv
  182 MB, `.ipa` 23,2 MB. Otomatik imzalama ek bir adım gerektirmedi.
  Tek uyarı: "Launch image is set to the default placeholder". Yüklemeye
  engel değil ama mağaza öncesi `ios/Runner/Assets.xcassets/LaunchImage.imageset`
  değiştirilmeli.
- **İlk TestFlight yüklemesi (1.0.0 build 1) başarılı:** yukarıdaki
  `xcodebuild -exportArchive` komutuyla. App Store Connect uyarısı: derleme
  iOS 26.2 SDK ile yapıldı; **Nisan 2027'den itibaren yüklemeler iOS 27 SDK
  (Xcode 27) gerektirecek.** O tarihten sonraki ilk derlemeden önce Xcode'u
  güncelleyin.
- **`project.pbxproj` yorum farkları:** Xcode ve CocoaPods dosyayı biraz
  farklı yazıyor (Swift paketi yorumundaki yol, boş `inputPaths`/`outputPaths`).
  Yalnızca biçim farkı. Her derlemede `pod install` çalıştığı için repoda
  CocoaPods'un yazdığı hâli tutuluyor. Xcode açıldıktan sonra bu satırlarda
  `git diff` görürseniz `git checkout ios/Runner.xcodeproj/project.pbxproj`
  ile geri alabilirsiniz (gerçek bir ayar değiştirmediyseniz).
