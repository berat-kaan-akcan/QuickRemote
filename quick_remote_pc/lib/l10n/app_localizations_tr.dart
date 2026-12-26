// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get settingsHidePublicNetworkWarning => 'Ortak Ağ Uyarılarını Gizle';

  @override
  String get settingsHidePublicNetworkWarningSubtitle =>
      'Ortak ağlara bağlanırken güvenlik uyarısı gösterme.';

  @override
  String get settingsLanguageTitle => 'Dil';

  @override
  String get languageSystem => 'Sistem dili';

  @override
  String get close => 'Kapat';

  @override
  String get homeTagline => 'Sunum Kontrol Merkezi';

  @override
  String get refreshSlideState => 'Slayt Durumunu Yenile';

  @override
  String get portsOpened => 'Güvenlik duvarında portlar açıldı.';

  @override
  String get portsOpenFailed => 'Portlar açılamadı.';

  @override
  String get firewallDialogTitle => 'Portları Açmanız Gerekiyor';

  @override
  String get firewallDialogContent =>
      'Güvenlik duvarı telefonun bu bilgisayara bağlanmasını engelliyor. Uygulamayı kullanmak için 8090-8099 portlarını açmalısınız.\n\nPortlar bu ağ bölgesinde kalıcı olarak açılır. Yönetici parolanız bir kez sorulacak.';

  @override
  String get later => 'Daha Sonra';

  @override
  String get openPortsButton => 'Portları Aç';

  @override
  String get uinputNeeded => 'Klavye/fare simülasyonu için izin gerekli';

  @override
  String get grantPermission => 'İzin ver';

  @override
  String get uinputGranted => 'Giriş izni verildi.';

  @override
  String get uinputFailed => 'İzin verilemedi. Yönetici parolası gerekiyor.';

  @override
  String get mdnsOff =>
      'Otomatik keşif kapalı (avahi-daemon). QR veya IP ile bağlanın.';

  @override
  String get firewallBlocked =>
      'Güvenlik duvarı telefonun bağlanmasını engelliyor. Kullanmak için portları açın.';

  @override
  String get firewallUnknown =>
      'Güvenlik duvarı kuralları okunamadı: 8090-8099 portları açık olmalı';

  @override
  String get openPortsAction => 'Portları aç';

  @override
  String get impressConnected => 'LibreOffice Impress bağlı';

  @override
  String get impressReadyWhenOpened => 'Impress: LibreOffice açılınca bağlanır';

  @override
  String get impressOff => 'Impress bağlantısı kapalı';

  @override
  String get enable => 'Etkinleştir';

  @override
  String get impressEnabled => 'Impress bağlantısı etkinleştirildi.';

  @override
  String get libreOfficeWriteFailed => 'LibreOffice ayarı yazılamadı.';

  @override
  String get impressLegacy =>
      'Impress bağlantısı eski yöntemi kullanıyor: bu bilgisayardaki her kullanıcıya ve uygulamaya açık bir port. Güncelleyin.';

  @override
  String get update => 'Güncelle';

  @override
  String get impressUpdated => 'Impress bağlantısı güvenli yönteme geçirildi.';

  @override
  String get impressLegacyRunning =>
      'Impress bağlantısı eski yöntemi kullanıyor: bu bilgisayardaki her kullanıcıya ve uygulamaya açık bir port. Güncellemek için LibreOffice\'i kapatın.';

  @override
  String get libreOfficeNotListening =>
      'LibreOffice açık ama bağlantı kabul etmiyor';

  @override
  String get connect => 'Bağlan';

  @override
  String get libreOfficeListening => 'LibreOffice bağlantıyı kabul ediyor.';

  @override
  String get libreOfficeUnreachable => 'LibreOffice\'e ulaşılamadı.';

  @override
  String get libreOfficeMissing =>
      'LibreOffice yok: sunum yalnızca klavye ile kontrol edilir';

  @override
  String get unoMissing =>
      'python3 veya LibreOffice Python (UNO) desteği bulunamadı';

  @override
  String get wpsConnected =>
      'WPS bağlı: buradan açılan sunum tam kontrol edilir';

  @override
  String get openPresentation => 'Sunum aç';

  @override
  String get wpsReady =>
      'WPS: slayt numarası, notlar ve kalem rengi için sunumu buradan açın';

  @override
  String get wpsNoRpc =>
      'WPS şu an temel modda: slaytları ileri-geri alabilirsiniz ama telefonda slayt numarası ve notlar görünmez. Tam kontrol için \"Kur\"a basın (bir kez internet gerekir).';

  @override
  String get install => 'Kur';

  @override
  String get wpsInstalled => 'WPS desteği kuruldu.';

  @override
  String get wpsInstallFailed =>
      'WPS desteği kurulamadı (python3-venv ve internet gerekir).';

  @override
  String get presentationsFileType => 'Sunumlar';

  @override
  String get wpsOpened =>
      'Sunum WPS\'te açıldı. Gösteriyi telefondan başlatabilirsiniz.';

  @override
  String get wpsOpenFailed => 'Sunum WPS\'te açılamadı.';

  @override
  String get wpsUserStarted =>
      'WPS\'i siz açtınız: telefon onu yalnızca tuşlarla yönetir, slayt numarası ve notlar görünmez. \"Devral\" WPS\'i kapatıp sunumu QuickRemote\'un WPS\'inde aynı slayttan açar.';

  @override
  String get takeOver => 'Devral';

  @override
  String get wpsTakenOver => 'Sunum QuickRemote\'un WPS\'inde açıldı.';

  @override
  String get wpsTakeOverNoWps => 'Açık bir WPS bulunamadı.';

  @override
  String get wpsTakeOverNoFile => 'Sunum kaydedilmemiş: önce WPS\'te kaydedin.';

  @override
  String get wpsTakeOverNotClosed =>
      'WPS kapanmadı: kaydetme sorusunu yanıtlayıp tekrar deneyin.';

  @override
  String get wpsTakeOverFailed => 'Sunum QuickRemote\'un WPS\'inde açılamadı.';

  @override
  String get networkTrusted => 'Güvenilir Ağ';

  @override
  String get networkUntrusted => 'Güvenilmeyen Ağ';

  @override
  String get networkZoneUnknown => 'Ağ türü bilinmiyor';

  @override
  String get networkPrivate => 'Özel Ağ';

  @override
  String get networkPublic => 'Ortak Ağ';

  @override
  String get networkUnreadable => 'Ağ türü okunamadı';

  @override
  String get publicNetworkTitle => 'Ortak Ağ Uyarısı';

  @override
  String get publicNetworkLinux =>
      'Bu ağ, güvenlik duvarında güvenilmeyen ağ olarak tanımlı. Bu ağdaki diğer kişiler QuickRemote sunucunuzu görebilir.\n\nGüvenilir bir ağda olduğunuzdan emin olun.';

  @override
  String get publicNetworkWindows =>
      'Şu an ortak bir ağdasınız. Bu ağdaki diğer kişiler QuickRemote sunucunuzu görebilir.\n\nGüvenilir bir ağda olduğunuzdan emin olun.';

  @override
  String get openNetworkSettings => 'Ağ Ayarlarını Aç';

  @override
  String get dontShowAgain => 'Bu uyarıyı bir daha gösterme';

  @override
  String get stopServer => 'Sunucuyu Durdur';

  @override
  String get continueAction => 'Devam Et';

  @override
  String get loadingNetwork => 'Ağ bilgileri alınıyor...';

  @override
  String get showCodeToPair => 'Başka bir cihaz eşleştirmek için kodu gösterin';

  @override
  String get scanToConnect => 'Bağlanmak için QR kodu tarayın';

  @override
  String get hideCode => 'Kodu gizle';

  @override
  String securityCode(String code) {
    return 'Güvenlik kodu: $code';
  }

  @override
  String pairingPaused(int minutes) {
    return 'Çok fazla hatalı PIN denemesi. Eşleştirme $minutes dakika duraklatıldı ve PIN yenilendi.';
  }

  @override
  String get showCode => 'Kodu göster';

  @override
  String connectedDevices(int count) {
    return 'Bağlı cihazlar ($count)';
  }

  @override
  String get removeDeviceTooltip =>
      'Bağlantıyı keser ve PIN\'i yeniler. Diğer cihazlar bağlı kalır.';

  @override
  String get removeDevice => 'Çıkar';

  @override
  String clientsConnected(int count) {
    return '$count Bağlı';
  }

  @override
  String get serverOff => 'Kapalı';

  @override
  String get portsInUse =>
      'Sunucu başlatılamadı: Port kullanımda. Lütfen 8090-8099 portlarını kullanan uygulamaları kapatıp tekrar deneyin.';

  @override
  String serverStartFailed(String error) {
    return 'Sunucu başlatılamadı: $error';
  }

  @override
  String portFallback(int port) {
    return 'Port 8090 kullanımda olduğu için sunucu $port portunda başlatıldı.';
  }

  @override
  String get serverStopped => 'Sunucu Kapalı';

  @override
  String get serverStoppedHint =>
      'Telefonunuzdan bağlanmak ve sunumunuzu kontrol etmek için sunucuyu başlatın.';

  @override
  String get opensslMissing =>
      'openssl bulunamadı. TLS sertifikası için openssl paketini kurun.';

  @override
  String tlsKeyReadable(String path) {
    return 'TLS anahtarı başka kullanıcılar tarafından okunabiliyor: $path';
  }

  @override
  String get startServer => 'Sunucuyu Başlat';

  @override
  String get serverRunning => 'Sunucu Açık';

  @override
  String get serverStarting => 'Sunucu açılıyor';

  @override
  String get serverStoppedSubtitle => 'Telefondan bağlanmak için başlatın.';

  @override
  String get waitingForPhone => 'Telefon bekleniyor';

  @override
  String get linuxSetupHeader => 'Kurulum · Linux';

  @override
  String get settingsAppearance => 'Görünüm';

  @override
  String get appearanceSystem => 'Sistem';

  @override
  String get appearanceLight => 'Açık';

  @override
  String get appearanceDark => 'Koyu';

  @override
  String get appearanceNote =>
      'Ekran projeksiyona yansıyorsa aydınlık salonda Açık daha iyi okunur.';

  @override
  String get settingsLaser => 'Lazer';

  @override
  String get laserOverlayAuto => 'Otomatik (önerilen)';

  @override
  String get laserOverlayAlways => 'Her zaman QuickRemote lazeri';

  @override
  String get laserOverlayNever => 'Sunum programının kendi lazeri';

  @override
  String get laserOverlayAutoDetail =>
      'PowerPoint ve WPS kendi lazerini kullanır, diğer her yerde QuickRemote\'un lazeri çizer.';

  @override
  String get laserOverlayAlwaysDetail =>
      'Her pencerenin üstünde çalışır: PDF, tarayıcı, videonun üstü.';

  @override
  String get laserOverlayNeverDetail =>
      'Yalnızca slayt gösterisi açıkken çalışır.';

  @override
  String get laserTableWhere => 'Nerede';

  @override
  String get laserTableAuto => 'Otomatik';

  @override
  String get laserTableAlways => 'QuickRemote';

  @override
  String get laserTableNever => 'Program';

  @override
  String get laserTableProgram => 'Program';

  @override
  String get laserTablePdf => 'PDF, tarayıcı';

  @override
  String get laserTableOutsideShow => 'Gösteri dışında';

  @override
  String get laserOverlayNote =>
      'Gösteri dışındaki lazer, telefon yeniden bağlanınca açılır.';

  @override
  String phonesConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count telefon bağlı',
      one: '1 telefon bağlı',
    );
    return '$_temp0';
  }

  @override
  String get noPhonesYet => 'Henüz bağlanan telefon yok.';

  @override
  String get settingsStartup => 'Başlangıç ve tepsi';

  @override
  String get settingsCloseToTray => 'Kapatınca tepsiye küçült';

  @override
  String get settingsCloseToTraySubtitle =>
      'Pencere kapanınca QuickRemote tepside çalışmayı sürdürür; bağlı telefonlar kopmaz.';

  @override
  String get settingsNoTray =>
      'Bu masaüstünde sistem tepsisi yok; pencere kapanınca uygulama kapanır. GNOME\'da AppIndicator eklentisiyle tepsi gelir.';

  @override
  String get settingsLaunchAtLogin => 'Oturum açılınca başlat';

  @override
  String get settingsLaunchAtLoginSubtitle =>
      'Pencere açılmadan, tepside başlar.';

  @override
  String get settingsStartServerOnLaunch => 'Açılınca sunucuyu başlat';

  @override
  String get settingsStartServerOnLaunchSubtitle =>
      'Ortak (public) bir ağda sunucu kendiliğinden başlamaz.';

  @override
  String get settingsCheckUpdates => 'Güncellemeleri denetle';

  @override
  String get settingsCheckUpdatesSubtitle =>
      'Açılışta ve günde bir kez GitHub\'a yeni sürüm olup olmadığını sorar; hiçbir şey indirmez. GitHub bu sırada IP adresini görür.';

  @override
  String get autostartFailed =>
      'Oturum açılınca başlatma ayarı değiştirilemedi.';

  @override
  String updateAvailable(String version) {
    return 'Yeni sürüm: $version';
  }

  @override
  String get updateDownload => 'İndir';

  @override
  String get serverHeldBack =>
      'Ortak bir ağda olduğun için sunucu kendiliğinden başlamadı. Bu ağa güveniyorsan başlat.';

  @override
  String get trayShow => 'Göster';

  @override
  String get trayStartServer => 'Sunucuyu başlat';

  @override
  String get trayStopServer => 'Sunucuyu durdur';

  @override
  String trayPhones(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bağlı telefon: $count',
      zero: 'Bağlı telefon yok',
    );
    return '$_temp0';
  }

  @override
  String get trayQuit => 'Çıkış';

  @override
  String get trayTooltipOff => 'QuickRemote PC · Sunucu kapalı';

  @override
  String get trayTooltipOn => 'QuickRemote PC · Sunucu açık';

  @override
  String get trayTooltipHeldBack =>
      'QuickRemote PC · Ortak ağ: sunucu başlamadı';

  @override
  String get trayNoticeTitle => 'QuickRemote arka planda çalışıyor';

  @override
  String get trayNoticeBody =>
      'Pencere kapandı, ama sunucu ve bağlı telefonlar çalışmayı sürdürüyor. Pencereyi tepsideki simgeden açabilir, uygulamadan oradaki Çıkış ile çıkabilirsin. Ayarlar\'da \"Kapatınca tepsiye küçült\" kapatılırsa pencereyi kapatmak uygulamayı kapatır.';

  @override
  String get trayNoticeOk => 'Anladım';

  @override
  String get settingsTroubleshooting => 'Sorun giderme';

  @override
  String get settingsExportLog => 'Günlüğü dışa aktar';

  @override
  String get settingsReportProblem => 'Sorun bildir';

  @override
  String get settingsLogPrivacy =>
      'Günlük yalnızca bu bilgisayarda tutulur ve hiçbir yere kendiliğinden gönderilmez. PIN, eşleştirme kodu, güvenlik kodu, notlar ve dosya yolları yazılmaz; IP adresleri ve cihaz adları yazılır. \"Sorun bildir\" GitHub\'da yeni bir sorun sayfası açar; günlüğü oraya sen eklersin.';

  @override
  String get logExported => 'Günlük kaydedildi.';

  @override
  String get logExportFailed => 'Günlük kaydedilemedi.';

  @override
  String issueBody(String version, String platform, String presenters) {
    return '**Ne oldu?**\n\n\n**Nasıl tekrarlanır?**\n\n\n---\nQuickRemote PC $version\nPlatform: $platform\nProgramlar: $presenters\n\nGünlüğü (Ayarlar → Günlüğü dışa aktar) bu sayfaya sürükleyip bırakabilirsin.';
  }

  @override
  String get btRepairTitle => 'Bluetooth kumanda';

  @override
  String get btRepairBody =>
      'Telefon bu bilgisayara Bluetooth klavye olarak bağlanmıyorsa (bilgisayar onu daha önce başka bir iş için, ör. ses için, eşleştirdiyse) Windows onu yeniden eşleştirmeli. Telefonu buradan kaldır, sonra açılan Bluetooth ayarlarında \"Cihaz ekle\" ile yeniden ekle; o sırada telefonda QuickRemote\'un Bluetooth ekranı açık olsun.';

  @override
  String get btRepairAction => 'Telefonu yeniden eşleştir';

  @override
  String get btRepairPickTitle => 'Hangi telefon?';

  @override
  String get btRepairPickBody =>
      'Seçtiğin cihaz Windows\'tan kaldırılır (sesi de kesilir, yeniden eklenince geri gelir), ardından Bluetooth ayarları açılır.';

  @override
  String get btRepairNone =>
      'Bu bilgisayarla eşleştirilmiş bir Bluetooth cihazı yok. Telefonu Windows\'un Bluetooth ayarlarından ekle.';

  @override
  String btRepairRemoved(String name) {
    return '$name kaldırıldı. Açılan Bluetooth ayarlarında \"Cihaz ekle\" ile telefonu yeniden ekle; telefonda QuickRemote\'un Bluetooth ekranı açık kalsın.';
  }

  @override
  String btRepairRemovedNoSettings(String name) {
    return '$name kaldırıldı. Windows\'un Bluetooth ayarlarını aç ve \"Cihaz ekle\" ile telefonu yeniden ekle; telefonda QuickRemote\'un Bluetooth ekranı açık kalsın.';
  }

  @override
  String btRepairRemoveFailed(String name) {
    return '$name kaldırılamadı. Windows\'un Bluetooth ayarlarından kaldırıp yeniden ekle.';
  }
}
