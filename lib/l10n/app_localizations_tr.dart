// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'OYD Check-in';

  @override
  String get actionContinue => 'Devam';

  @override
  String get actionCancel => 'İptal';

  @override
  String get actionDone => 'Bitir';

  @override
  String get actionRetry => 'Tekrar dene';

  @override
  String get actionClose => 'Kapat';

  @override
  String get actionPrint => 'Bas';

  @override
  String get actionSave => 'Kaydet';

  @override
  String get zebraTitle => 'Zebra tanı';

  @override
  String get zebraPrepare => 'Yazıcıyı hazırla';

  @override
  String get zebraCalibrate => 'Etiketi kalibre et';

  @override
  String get zebraStatus => 'Durum';

  @override
  String get zebraTestPrint => 'Test baskısı';

  @override
  String get zebraShift => 'Yatay kaydırma (nokta, −100…100)';

  @override
  String get zebraReady => 'Yazıcı hazır';

  @override
  String get settingsZebraBuild => 'Zebra derlemesi';

  @override
  String get actionDelete => 'Sil';

  @override
  String get actionRemove => 'Kaldır';

  @override
  String get errorNetwork =>
      'Sunucuya ulaşılamadı. İnternet bağlantısını kontrol edin.';

  @override
  String errorGeneric(String error) {
    return 'Hata: $error';
  }

  @override
  String get setupPretixTitle => 'Pretix cihazını bağla';

  @override
  String get setupPretixHint =>
      'Pretix yönetim panelinde Organizatör → Cihazlar bölümünden yeni bir cihaz oluşturun ve gösterilen kurulum QR kodunu okutun.';

  @override
  String get setupManualEntry => 'Kodu elle gir';

  @override
  String get setupUrlLabel => 'Pretix adresi (https://…)';

  @override
  String get setupTokenLabel => 'Kurulum kodu';

  @override
  String get setupConnect => 'Bağlan';

  @override
  String get setupSkipPretix => 'Pretix olmadan devam et';

  @override
  String get setupNotSetupCode => 'Bu bir Pretix cihaz kurulum kodu değil.';

  @override
  String setupInitRejected(int status) {
    return 'Pretix kurulum kodunu reddetti (HTTP $status). Kodlar tek kullanımlıktır; panelden yeni bir cihaz kodu oluşturun.';
  }

  @override
  String get setupEventTitle => 'Etkinlik ve check-in listesi';

  @override
  String get setupChooseEvent => 'Etkinlik';

  @override
  String get setupChooseLists => 'Check-in listeleri (en az bir)';

  @override
  String get setupNoEvents => 'Bu cihazın erişebildiği etkinlik yok.';

  @override
  String get setupPrinterTitle => 'Yazıcıyı eşleştir';

  @override
  String get setupPrinterHint => 'B1 yazıcıyı açın ve listeden seçin.';

  @override
  String get setupScanAgain => 'Yeniden tara';

  @override
  String get setupConnecting => 'Bağlanıyor…';

  @override
  String get setupPairedTitle => 'Eşleşmiş Bluetooth cihazları';

  @override
  String get setupPairedEmpty =>
      'Zebra yazıcıyı önce Android Bluetooth ayarlarından eşleştirin.';

  @override
  String setupPrinterFailed(String error) {
    return 'Yazıcıya bağlanılamadı: $error';
  }

  @override
  String get setupTestTitle => 'Deneme baskısı';

  @override
  String get setupTestHint =>
      'Her şey hazır. İsterseniz bir deneme etiketi basın.';

  @override
  String get setupTestPrint => 'Deneme etiketi bas';

  @override
  String get setupTestLabel => 'Deneme';

  @override
  String printerConnected(String name) {
    return '$name bağlı';
  }

  @override
  String get printerConnecting => 'Yazıcıya bağlanılıyor…';

  @override
  String get printerDisconnected => 'Yazıcı bağlı değil — yeniden bağlanıyor…';

  @override
  String get printerNone => 'Yazıcı seçilmedi';

  @override
  String get changePrinter => 'Yazıcı değiştir';

  @override
  String get noPretixHint => 'Pretix bağlı değil. Elle baskı kullanılabilir.';

  @override
  String get scannerReadyHint => 'Okuyucu hazır — tetiğe basın';

  @override
  String get actionSearch => 'Ara';

  @override
  String get actionManual => 'Elle';

  @override
  String get actionReprint => 'Tekrar bas';

  @override
  String get actionSettings => 'Ayarlar';

  @override
  String get actionReinstall => 'Yeniden kurulum';

  @override
  String resultPrinted(int seq) {
    return 'Basıldı · #$seq';
  }

  @override
  String resultReprinted(int seq) {
    return 'Tekrar basıldı · #$seq';
  }

  @override
  String get resultAttention => 'Dikkat: özel bilet';

  @override
  String get resultCheckedInNotPrinted => 'Check-in yapıldı, baskı atlandı';

  @override
  String get resultPrintFailed => 'Check-in yapıldı, etiket basılamadı';

  @override
  String get resultPrintFailedManual => 'Etiket basılamadı';

  @override
  String get resultIncomplete =>
      'Bu listede check-in soruları var; uygulama henüz desteklemiyor.';

  @override
  String get resultNetwork => 'Bağlantı yok';

  @override
  String get resultDeviceRevoked =>
      'Cihaz yetkisi kaldırılmış, yeniden kurulum gerekli.';

  @override
  String get resultSetupCode => 'Bu bir cihaz kurulum kodu, bilet değil.';

  @override
  String get resultPrinterNotReady => 'Yazıcı bağlı değil.';

  @override
  String get reasonAlreadyRedeemed => 'Bu bilet zaten kullanılmış.';

  @override
  String get reasonInvalid => 'Geçersiz veya bilinmeyen bilet.';

  @override
  String get reasonCanceled => 'Sipariş iptal edilmiş.';

  @override
  String get reasonUnpaid => 'Sipariş ödenmemiş.';

  @override
  String get reasonRevoked => 'Bilet geri alınmış.';

  @override
  String get reasonBlocked => 'Bilet engellenmiş.';

  @override
  String get reasonAmbiguous =>
      'Birden fazla eşleşen bilet; check-in listelerini daraltın.';

  @override
  String get reasonRules => 'Check-in kuralları bu bileti engelledi.';

  @override
  String get reasonIncomplete => 'Sipariş veya katılımcı bilgisi eksik.';

  @override
  String get reasonProduct => 'Ürün kuralları check-in\'e izin vermiyor.';

  @override
  String get reasonUnapproved => 'Sipariş henüz onaylanmamış.';

  @override
  String get reasonInvalidTime => 'Şu anda check-in yapılamaz.';

  @override
  String reasonUnknown(String reason) {
    return 'Pretix hatası ($reason).';
  }

  @override
  String get verifyTitle => 'Etiketi onayla';

  @override
  String get verifyEdit => 'Düzenle';

  @override
  String get alreadyTitle => 'Zaten giriş yapmış';

  @override
  String alreadyBody(String name, String time) {
    return '$name zaten giriş yapmış ($time). Yine de etiket basılsın mı?';
  }

  @override
  String alreadyBodyNoTime(String name) {
    return '$name zaten giriş yapmış. Yine de etiket basılsın mı?';
  }

  @override
  String get printAnyway => 'Yine de bas';

  @override
  String get searchTitle => 'Katılımcı ara';

  @override
  String get searchHint => 'İsim, sipariş kodu veya e-posta';

  @override
  String get searchMinChars => 'En az 3 karakter yazın.';

  @override
  String get searchNoResults => 'Sonuç yok.';

  @override
  String get searchForbidden =>
      'Bu cihazın arama yetkisi yok (Pretix güvenlik profili).';

  @override
  String get checkedIn => 'Girdi';

  @override
  String get notCheckedIn => 'Girmedi';

  @override
  String get manualTitle => 'Elle baskı';

  @override
  String get manualHint => 'Basılacak metin';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get settingsPretixDevice => 'Pretix cihazı';

  @override
  String get settingsNoPretix => 'Bağlı değil';

  @override
  String get settingsConnectPretix => 'Pretix cihazı bağla';

  @override
  String get settingsEvent => 'Etkinlik';

  @override
  String get settingsChangeEvent => 'Etkinlik/liste değiştir';

  @override
  String get settingsPrinter => 'Yazıcı';

  @override
  String get settingsDiagnostics => 'Yazıcı tanı ekranı';

  @override
  String get settingsScanSource => 'Okuma kaynağı';

  @override
  String get scanSourceCamera => 'Kamera';

  @override
  String get scanSourceHardware => 'Dahili okuyucu';

  @override
  String get settingsBadge => 'Rozet şablonu';

  @override
  String settingsBadgeHelp(String fields) {
    return 'Alanlar: $fields. Satır sonu için \\n yazın.';
  }

  @override
  String get settingsFontSize => 'Yazı boyutu';

  @override
  String get settingsBold => 'Kalın yazı';

  @override
  String get settingsWidth => 'Etiket genişliği (px)';

  @override
  String get settingsHeight => 'Etiket yüksekliği (px)';

  @override
  String get settingsDensity => 'Yoğunluk (1–5)';

  @override
  String get settingsLabelType => 'Etiket tipi (1–3)';

  @override
  String get settingsCopies => 'Kopya sayısı';

  @override
  String get settingsVerify => 'Basmadan önce onayla';

  @override
  String get settingsLogging => 'Baskı logu tut';

  @override
  String get settingsLogShare => 'Logu paylaş';

  @override
  String get settingsLogClear => 'Logu temizle';

  @override
  String get settingsLogClearConfirm => 'Tüm baskı kayıtları silinsin mi?';

  @override
  String get settingsRemoveDevice => 'Cihaz bağlantısını kaldır';

  @override
  String get settingsRemoveDeviceConfirm =>
      'Bu telefonun Pretix bağlantısı kaldırılsın mı? Yeniden kullanmak için yeni bir kurulum kodu gerekir.';
}
