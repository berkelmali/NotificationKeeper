// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Notification Keeper';

  @override
  String get biometricAuthReason =>
      'Notification Keeper\'ı açmak için kimliğinizi doğrulayın';

  @override
  String get biometricAuthCancelled =>
      'Kimlik doğrulama iptal edildi veya başarısız oldu.';

  @override
  String get biometricNotEnrolled =>
      'Kayıtlı parmak izi, yüz tanıma veya cihaz PIN\'i yok.\nEklemek için Ayarlar → Güvenlik\'e gidin.';

  @override
  String get biometricLockedOut =>
      'Çok fazla başarısız deneme.\nBiraz bekleyip tekrar deneyin.';

  @override
  String get biometricNotAvailable =>
      'Bu cihazda biyometrik donanım bulunmuyor.';

  @override
  String get lockedTitle => 'KİLİTLİ';

  @override
  String get awaitingVerification => 'DOĞRULAMA BEKLENİYOR...';

  @override
  String get archiveProtectedMessage =>
      'Bildirim arşiviniz korunuyor.\nKilidi açmak için dokunun.';

  @override
  String get retryButton => 'TEKRAR DENE';

  @override
  String get tapToUnlock => 'AÇMAK İÇİN DOKUNUN';

  @override
  String get recentCodesTitle => 'Son kodlar';

  @override
  String get tapToCopy => 'Kopyalamak için dokunun';

  @override
  String get codeCopied => 'Kod kopyalandı';

  @override
  String get dashboardTitle => 'Panel';

  @override
  String get dashboardSubtitle => 'Bildirim özetiniz';

  @override
  String get quietHoursActiveBadge => 'Aktif';

  @override
  String get quietHoursBadge => 'Sessiz';

  @override
  String get statTotal => 'Toplam';

  @override
  String get statToday => 'Bugün';

  @override
  String get statThisWeek => 'Bu hafta';

  @override
  String get statUnread => 'Okunmamış';

  @override
  String get statCodesToday => 'Bugünkü kodlar';

  @override
  String get weeklyTrend => 'Haftalık eğilim';

  @override
  String get activityHeatmap => 'Saatlere göre etkinlik';

  @override
  String get topApps => 'En çok bildirim gönderenler';

  @override
  String get recentSectionTitle => 'Son Bildirimler';

  @override
  String get emptyStateTitle => 'Henüz bildirim yok';

  @override
  String get emptyStateSubtitle => 'Yakalanan bildirimler burada görünecek';

  @override
  String get archiveTitle => 'Arşiv';

  @override
  String get searchHint => 'Bildirimlerde ara...';

  @override
  String get recentSearches => 'Son aramalar';

  @override
  String get clearAction => 'Temizle';

  @override
  String get dateGroupToday => 'Bugün';

  @override
  String get dateGroupYesterday => 'Dün';

  @override
  String get dateGroupThisWeek => 'Bu hafta';

  @override
  String get dateGroupLast30Days => 'Son 30 gün';

  @override
  String get dateGroupOlder => 'Daha Eski';

  @override
  String get noNotificationsFound => 'Bildirim bulunamadı';

  @override
  String get tryDifferentSearchTerm => 'Farklı bir arama terimi deneyin';

  @override
  String get capturedNotificationsAppearHere =>
      'Yakalanan bildirimler burada görünecek';

  @override
  String get notificationDeleted => 'Bildirim silindi';

  @override
  String get undoAction => 'GERİ AL';

  @override
  String get copiedToClipboard => 'Panoya kopyalandı';

  @override
  String get filterByDateRange => 'Tarih aralığına göre filtrele';

  @override
  String get snoozeTooltip => 'Saklamayı duraklat';

  @override
  String get snooze1Hour => '1 saat duraklat';

  @override
  String get snooze8Hours => '8 saat duraklat';

  @override
  String get snooze24Hours => '24 saat duraklat';

  @override
  String get cancelSnooze => 'Saklamaya devam et';

  @override
  String get statStarred => 'Yıldızlı';

  @override
  String get noNotifications => 'Bildirim yok';

  @override
  String appUnsnoozed(String appName) {
    return '$appName yeniden saklanıyor';
  }

  @override
  String appSnoozed(String appName) {
    return '$appName duraklatıldı. Bu sürede gelenler saklanmayacak.';
  }

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get sectionAppearance => 'Görünüm';

  @override
  String get themeDark => 'Koyu';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get sectionSecurity => 'Güvenlik';

  @override
  String get biometricLockTitle => 'Biyometrik Kilit';

  @override
  String get biometricLockSubtitleOn =>
      'Uygulamayı açmak için parmak izi, yüz veya cihaz PIN\'i gerekir';

  @override
  String get biometricLockSubtitleOff =>
      'Arşivi görüntülemeden önce kimlik doğrulama iste';

  @override
  String get enableQuietHours => 'Sessiz saatler';

  @override
  String get quietHoursSubtitle =>
      'Belirlenen saatlerde her şey saklanır, yalnızca uyarılar bekletilir';

  @override
  String get startTime => 'Başlangıç saati';

  @override
  String get endTime => 'Bitiş saati';

  @override
  String get quietHoursActiveNote =>
      'Sessiz saatler şu anda açık — bildirimler saklanıyor, uyarılar bekliyor';

  @override
  String get captureActiveNote => 'Bildirim yakalama aktif';

  @override
  String get sectionKeywordRadar => 'Anahtar kelime radarı';

  @override
  String get instantAlertsTitle => 'Anlık uyarılar';

  @override
  String get instantAlertsSubtitle =>
      'Bir kod veya öncelikli kelime yakalandığında beni hemen bilgilendir';

  @override
  String get clearOldNotificationsTitle => 'Eski bildirimleri temizle';

  @override
  String get clearOldNotificationsSubtitle =>
      'Belirli bir süreden eski bildirimleri şimdi kaldır. Yıldızlılar kalır.';

  @override
  String get automaticCleanupTitle => 'Otomatik temizlik';

  @override
  String get automaticCleanupOff => 'Kapalı — bildirimler süresiz saklanır';

  @override
  String automaticCleanupOn(int days) {
    return '$days günden eski bildirimleri her gün kontrol edip otomatik siler';
  }

  @override
  String get exportNotificationsTitle => 'Bildirimleri dışa aktar';

  @override
  String get exportNotificationsSubtitle =>
      'Tüm bildirimleri JSON veya CSV olarak dışa aktar';

  @override
  String get clearSearchHistoryTitle => 'Arama geçmişini temizle';

  @override
  String get clearSearchHistorySubtitle =>
      'Kaydedilen tüm arama sorgularını kaldır';

  @override
  String get searchHistoryCleared => 'Arama geçmişi temizlendi';

  @override
  String get deleteAllNotificationsTitle => 'Tüm bildirimleri sil';

  @override
  String get deleteAllNotificationsSubtitle =>
      'Saklanan tüm bildirimleri kalıcı olarak kaldır';

  @override
  String get backupNowTitle => 'Şimdi yedekle';

  @override
  String get backupNowSubtitle =>
      'Her şeyi saklayabileceğiniz veya paylaşabileceğiniz bir dosyaya kaydedin';

  @override
  String get restoreFromBackupTitle => 'Yedekten geri yükle';

  @override
  String get restoreFromBackupSubtitle =>
      'Bir yedek dosyasından bildirim ve ayarları ekleyin';

  @override
  String get sectionService => 'Servis';

  @override
  String get notificationAccessTitle => 'Bildirim erişimi';

  @override
  String get notificationAccessSubtitle => 'Bildirim dinleyici iznini yönetin';

  @override
  String get sectionAbout => 'Hakkında';

  @override
  String versionLabel(String version) {
    return 'Sürüm $version';
  }

  @override
  String get featureHeatmap => 'Isı Haritası';

  @override
  String get featureTags => 'Etiketler';

  @override
  String get featureCopy => 'Kopyala';

  @override
  String get featureAutoCleanup => 'Otomatik Temizlik';

  @override
  String get sectionLanguage => 'Dil';

  @override
  String get chooseCleanupPeriod =>
      'Bildirimlerin ne kadar geriye kadar saklanacağını seçin.';

  @override
  String get keep7Days => '7 gün sakla';

  @override
  String get keep30Days => '30 gün sakla';

  @override
  String get keep90Days => '90 gün sakla';

  @override
  String get cancelAction => 'İptal';

  @override
  String notificationsDeletedCount(int days) {
    return '$days günden eski bildirimler silindi';
  }

  @override
  String get failedToDeleteNotifications => 'Bildirimler silinemedi';

  @override
  String get deleteAllQuestion => 'Tümü silinsin mi?';

  @override
  String get deleteAllConfirmBody =>
      'Bu işlem saklanan tüm bildirimleri kalıcı olarak kaldırır; sohbetlere verdiğin adlar, birleştirme, sabitleme ve gizleme de silinir. Geri alınamaz.';

  @override
  String get allNotificationsDeleted => 'Tüm bildirimler silindi';

  @override
  String get failedToDelete => 'Silme başarısız oldu';

  @override
  String get deleteAllAction => 'Tümünü sil';

  @override
  String get backupPassphraseHint =>
      'İsterseniz yedeği bir parola ile koruyun. Şifrelenmemiş dosya için boş bırakın.';

  @override
  String get passphraseOptionalLabel => 'Parola (opsiyonel)';

  @override
  String get createBackupAction => 'Yedek oluştur';

  @override
  String backupFailed(String error) {
    return 'Yedekleme başarısız oldu: $error';
  }

  @override
  String get selectBackupFileTitle =>
      'Bir Notification Keeper yedek dosyası seçin';

  @override
  String get restoreExplanation =>
      'Bu, yedekteki bildirimleri mevcut arşivinize ekler (önce hiçbir şey silinmez); zaten olanlar atlanır. Bu yedek şifrelenmemişse parolayı boş bırakın.';

  @override
  String get passphraseIfEncryptedLabel => 'Parola (şifreliyse)';

  @override
  String restoredCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bildirim geri yüklendi',
    );
    return '$_temp0';
  }

  @override
  String get restoreFailedGeneric => 'Geri yükleme başarısız oldu';

  @override
  String get restoreAction => 'Geri Yükle';

  @override
  String get chooseExportFormat =>
      'Dışa aktarma ve paylaşma için bir format seçin.';

  @override
  String get exportFormatJson => 'JSON';

  @override
  String get exportFormatCsv => 'CSV';

  @override
  String get failedToExportNotifications => 'Bildirimler dışa aktarılamadı';

  @override
  String get automaticCleanupOffToast => 'Otomatik temizlik kapatıldı';

  @override
  String automaticCleanupOnToast(int days) {
    return '$days günden eski bildirimler her gün otomatik silinecek';
  }

  @override
  String get automaticCleanupExplanation =>
      'Arka planda çalışan bir görev her gün kontrol eder ve bundan daha eski bildirimleri kalıcı olarak siler. Yıldızlı bildirimler her zaman kalır.';

  @override
  String get cleanupOff => 'Kapalı';

  @override
  String get keywordRadarExplanation =>
      'Bu kelimeleri içeren bildirimler öncelikli olarak işaretlenir, böylece bir bakışta fark edebilirsiniz.';

  @override
  String get keywordHint => 'örn. acil, fatura';

  @override
  String get addAction => 'Ekle';

  @override
  String get days3Short => '3 gün';

  @override
  String get days7Short => '7 gün';

  @override
  String get days30Short => '30 gün';

  @override
  String get days90Short => '90 gün';

  @override
  String get navAppsLabel => 'Uygulamalar';

  @override
  String get appsSearchHint => 'Uygulamalarda ara...';

  @override
  String get filterAll => 'Tümü';

  @override
  String get filterMonitored => 'İzlenen';

  @override
  String get filterOff => 'Kapalı';

  @override
  String get selectAllAction => 'Tümünü seç';

  @override
  String get deselectAllAction => 'Seçimi kaldır';

  @override
  String get noAppsFound => 'Uygulama bulunamadı';

  @override
  String get onboardTitle1 => 'Hiçbir bildirimi kaçırmayın';

  @override
  String get onboardDesc1 =>
      'Notification Keeper, aldığınız her bildirimi yakalayıp arşivler; böylece istediğiniz zaman gözden geçirebilirsiniz.';

  @override
  String get onboardTitle2 => 'Eksiksiz geçmiş';

  @override
  String get onboardDesc2 =>
      'Bildirim geçmişinizde arama yapın, filtreleyin ve düzenleyin. Yanlışlıkla kapattığınız önemli mesajı bulun.';

  @override
  String get onboardTitle3 => 'Tek bir izin gerekiyor';

  @override
  String get onboardDesc3 =>
      'Bildirimleri yakalayabilmemiz için \"Bildirim Erişimi\" iznine ihtiyacımız var. Verileriniz cihazınızda kalır ve asla paylaşılmaz.';

  @override
  String get openSettingsAction => 'Ayarları aç';

  @override
  String get iHaveEnabledIt => 'Etkinleştirdim';

  @override
  String get nextAction => 'İleri';

  @override
  String get skipAction => 'Atla';

  @override
  String get permissionStillNotEnabled =>
      'Bildirim erişimi henüz etkin görünmüyor. Listede Notification Keeper için izni açtığınızdan emin olun, sonra geri dönün.';

  @override
  String get checkingPermission => 'Kontrol ediliyor...';

  @override
  String get iosNotSupportedTitle => 'iOS desteklenmiyor';

  @override
  String get iosNotSupportedBody =>
      'iOS, sistem düzeyindeki kısıtlamalar nedeniyle diğer uygulamaların bildirimlerinin okunmasına izin vermiyor. Bu özellik yalnızca Android\'de kullanılabilir.';

  @override
  String get justNow => 'Az önce';

  @override
  String minutesAgo(int minutes) {
    return '$minutes dk önce';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours sa önce';
  }

  @override
  String daysAgo(int days) {
    return '$days gün önce';
  }

  @override
  String get noTitle => 'Başlık yok';

  @override
  String get noContent => 'İçerik yok';

  @override
  String get copiedLabel => 'Kopyalandı';

  @override
  String categoryLabel(String category) {
    return 'Kategori: $category';
  }

  @override
  String get tagsLabel => 'Etiketler';

  @override
  String get starAction => 'Yıldızla';

  @override
  String get unstarAction => 'Yıldızı Kaldır';

  @override
  String get copyAction => 'Kopyala';

  @override
  String get deleteAction => 'Sil';

  @override
  String get tagImportant => 'Önemli';

  @override
  String get tagWork => 'İş';

  @override
  String get tagPersonal => 'Kişisel';

  @override
  String get tagShopping => 'Alışveriş';

  @override
  String get tagSocial => 'Sosyal';

  @override
  String get tagNews => 'Haberler';

  @override
  String get tagFinance => 'Finans';

  @override
  String get tagTravel => 'Seyahat';

  @override
  String get addTagTitle => 'Etiket ekle';

  @override
  String get enterTagNameHint => 'Etiket adı girin...';

  @override
  String get suggestionsLabel => 'Öneriler';

  @override
  String get heatmapLess => 'Az';

  @override
  String get heatmapMore => 'Çok';

  @override
  String heatmapPeak(String time) {
    return 'Zirve: $time';
  }

  @override
  String heatmapTooltip(String time, int count) {
    return '$time: $count bildirim';
  }

  @override
  String get filterTagged => 'Etiketli';

  @override
  String appsMonitoredCount(int monitored, int total) {
    return '$monitored / $total izleniyor';
  }

  @override
  String quietHoursActiveRange(String start, String end) {
    return 'Etkin: $start - $end';
  }

  @override
  String quietHoursCapturedToday(int count) {
    return 'Bugün sessiz saatlerde $count bildirim sessizce kaydedildi';
  }

  @override
  String get filterRecalled => 'Gönderen sildi';

  @override
  String get statRecalled => 'Gönderen sildi';

  @override
  String get recalledBadge => 'Gönderen sildi';

  @override
  String get recalledExplanation =>
      'Bu mesaj geldikten sonra uygulamanın bildiriminden kayboldu; büyük ihtimalle göndereni sildi. Sizdeki kopya burada duruyor.';

  @override
  String recalledAtLabel(String time) {
    return 'Silinme: $time';
  }

  @override
  String get recalledEmptyState => 'Henüz gönderenin sildiği bir mesaj yok';

  @override
  String get codeShredTitle => 'Kodları otomatik imha et';

  @override
  String get codeShredSubtitle =>
      'Yakalanan doğrulama kodlarını süresi dolunca yok et';

  @override
  String get codeShredExplainer =>
      'Tek kullanımlık bir kod geldikten bir dakika sonra işe yaramaz hâle gelir ama tehlikeli olmayı sürdürür. Süre dolduğunda rakamlar arşivden, dışa aktarımlardan ve sonraki yedeklerden silinir; bildirimin kendisi kalır. Yalnızca kargonun teslimat kodu üç gün kalır: kurye onu kapıda soruyor.';

  @override
  String get codeShredOff => 'Kodları sakla';

  @override
  String codeShredMinutes(int minutes) {
    return '$minutes dakika sonra';
  }

  @override
  String get codeShredHour => '1 saat sonra';

  @override
  String get codeShredDay => '1 gün sonra';

  @override
  String codeShredDone(int count) {
    return '$count kod imha edildi';
  }

  @override
  String get codeShreddedLabel => 'Kod imha edildi';

  @override
  String get filterPhotos => 'Fotoğraflar';

  @override
  String get sectionPhotos => 'Fotoğraflar ve dosyalar';

  @override
  String get capturePhotosTitle => 'Mesajlardaki fotoğrafları sakla';

  @override
  String get capturePhotosSubtitle =>
      'Gönderen mesajı silse bile özel bir kopya burada kalır';

  @override
  String photoStorageUsage(int count, String size) {
    return '$count fotoğraf ve dosya · $size';
  }

  @override
  String get photoPrivacyNote =>
      'Kopyalar bu telefonda gizli olarak saklanır. Fotoğraflar küçültülür, konum gibi gizli bilgileri temizlenir.';

  @override
  String get deleteAllPhotosTitle => 'Tüm fotoğraf ve dosyaları sil';

  @override
  String get deleteAllPhotosBody =>
      'Saklanan tüm fotoğraf, video, sesli mesaj ve belgeler silinecek. Bildirimlerin kendisi arşivde kalır.';

  @override
  String get photosDeleted => 'Fotoğraf ve dosyalar silindi';

  @override
  String get photoKeptAfterRecall =>
      'Gönderen bu mesajı sildi. Fotoğraf hâlâ burada.';

  @override
  String get sharePhoto => 'Fotoğrafı paylaş';

  @override
  String get closeAction => 'Kapat';

  @override
  String get showSystemApps => 'Sistem uygulamalarını göster';

  @override
  String get vaultLockedTitle => 'Kasa kilitli';

  @override
  String get vaultEnterPin => 'Kasa PIN\'ini gir';

  @override
  String get vaultUnlock => 'Aç';

  @override
  String vaultWrongPin(int count) {
    return 'Yanlış PIN. $count deneme kaldı';
  }

  @override
  String vaultLockedOut(String time) {
    return 'Çok fazla deneme. $time sonra tekrar dene';
  }

  @override
  String get vaultForgotPin => 'PIN\'imi unuttum';

  @override
  String get vaultForgotPinReason =>
      'Yeni kasa PIN\'i belirlemek için kimliğini doğrula';

  @override
  String get vaultBiometricChanged =>
      'Parmak iziyle açmayı açtığından beri bu telefondaki parmak izleri değişti. Yeniden kullanmak için PIN\'ini gir.';

  @override
  String get vaultUseFingerprint => 'Parmak izi kullan';

  @override
  String get vaultBiometricReason => 'Notification Keeper\'ı aç';

  @override
  String get deleteDigit => 'Sil';

  @override
  String get vaultSetupTitle => 'Kasa PIN\'ini oluştur';

  @override
  String get vaultSetupSubtitle =>
      '4-8 rakam. Arşivi açmak için kullanacaksın.';

  @override
  String get vaultConfirmTitle => 'Tekrar gir';

  @override
  String get vaultPinMismatch => 'PIN\'ler eşleşmedi. Tekrar dene.';

  @override
  String get vaultContinue => 'Devam';

  @override
  String get vaultBiometricOfferTitle => 'Parmak iziyle açılsın mı?';

  @override
  String get vaultBiometricOfferBody =>
      'Bu telefona kayıtlı her parmak izi kasayı açar. Biri yeni bir parmak izi eklerse kasa bunu fark eder ve önce PIN\'ini ister.';

  @override
  String get vaultBiometricYes => 'Parmak izini kullan';

  @override
  String get vaultBiometricNo => 'Sadece PIN';

  @override
  String get vaultNoBiometricEnrolled =>
      'Bu telefonda henüz kayıtlı parmak izi yok. Android ayarlarından ekleyip geri dön.';

  @override
  String get vaultAddFingerprint => 'Parmak izi ekle';

  @override
  String get vaultSetupDone => 'Kasa etkin';

  @override
  String get vaultLockTitle => 'Kasa kilidi';

  @override
  String get vaultLockOnSubtitle => 'Arşivi açmak için PIN gerekir';

  @override
  String get vaultLockOffSubtitle =>
      'Kilidi açık telefonunu eline alan herkes arşivi açabilir';

  @override
  String get vaultChangePin => 'PIN\'i değiştir';

  @override
  String get vaultFingerprintUnlock => 'Parmak iziyle aç';

  @override
  String get vaultManageFingerprints => 'Parmak izi ekle veya yönet';

  @override
  String get vaultManageFingerprintsSubtitle =>
      'Android\'in parmak izi ayarlarını açar. Orada kayıtlı her parmak kasayı açar.';

  @override
  String get vaultExplainer =>
      'Parmak izleri Android\'in güvenli donanımından hiç çıkmaz: bu uygulama onları göremez ve saklayamaz. Unutulan PIN telefonun kendi PIN\'i, deseni ya da parolasıyla sıfırlanabilir, parmak iziyle ya da yüzle sıfırlanamaz; yani kasa en fazla o ekran kilidi kadar güçlüdür. Arşiv uygulamanın özel deposunda tutulur ve ayrıca şifrelenmez.';

  @override
  String get vaultConfirmPinTitle => 'Mevcut PIN\'ini gir';

  @override
  String get vaultPinChanged => 'PIN değiştirildi';

  @override
  String get vaultTurnedOff => 'Kasa kapatıldı';

  @override
  String get vaultUpgradeTitle => 'Kasa PIN\'i ekle';

  @override
  String get vaultUpgradeBody =>
      'Kilidin şu an telefonun ekran kilidine dayanıyor. Kasaya özel bir PIN daha güçlü.';

  @override
  String get laterAction => 'Sonra';

  @override
  String get vaultNewPinTitle => 'Yeni PIN\'ini belirle';

  @override
  String get vaultUsePin => 'PIN kullan';

  @override
  String get vaultFingerprintLockedOut =>
      'Çok fazla parmak izi denemesi. PIN\'ini kullan.';

  @override
  String get vaultForgotBiometricsOnPhone =>
      'Bu Android sürümünde parmak izi ya da yüz de yeterli olurdu, kasa ise burada onları kabul etmiyor. Telefonun ayarlarından kaldırıp yeniden dene.';

  @override
  String get vaultForgotNeedsScreenLock =>
      'PIN\'i sıfırlamak için telefonun ekran kilidi gerekir ve bu telefonda yok. Önce Android ayarlarından bir ekran kilidi belirle.';

  @override
  String get appPickerTitle => 'Saklanacak uygulamaları seç';

  @override
  String get appPickerSubtitle =>
      'Sohbet uygulamaların ve SMS uygulaman zaten işaretli; mesajlar ve kodlar en baştan saklanır. Bunu istediğin zaman Uygulamalar sekmesinden değiştirebilirsin.';

  @override
  String get appPickerSuggested => 'Önerilen';

  @override
  String get appPickerOthers => 'Diğer uygulamalar';

  @override
  String get appPickerSmsHint =>
      'SMS uygulaman - doğrulama kodları buraya gelir';

  @override
  String appPickerKeep(int count) {
    return '$count uygulamayı sakla';
  }

  @override
  String get appPickerNone => 'En az bir uygulama işaretle';

  @override
  String get appPickerSkip => 'Şimdilik geç';

  @override
  String get noisePopTitle => 'Gürültüyü patlat';

  @override
  String get noisePopCardSubtitle =>
      'En gürültülü uygulamaların baloncuk oldu. Patlat onları.';

  @override
  String get noisePopHint => 'Baloncuklara dokun';

  @override
  String noisePopPopped(int count) {
    return '$count patladı';
  }

  @override
  String noisePopBubbleLabel(String app, int count) {
    return '$app: $count';
  }

  @override
  String get noisePopDoneTitle => 'Ortalık sakinleşti!';

  @override
  String noisePopDoneBody(int total) {
    return '$total bildirim patlattın.';
  }

  @override
  String noisePopLoudest(String app, int count) {
    return 'En gürültülüsü: $app ($count)';
  }

  @override
  String noisePopTurnDown(String app) {
    return '$app bildirimlerini kıs';
  }

  @override
  String noisePopTurnDownNote(String app) {
    return 'Android\'de $app bildirim ayarlarını açar. Orada kapatırsan arşive de gelmezler.';
  }

  @override
  String get noisePopAgain => 'Tekrar oyna';

  @override
  String get noisePopDone => 'Bitti';

  @override
  String get noisePopEmpty =>
      'Henüz patlatacak bir şey yok. Bildirimler geldikçe en gürültülü uygulamalar burada yüzecek.';

  @override
  String get navChats => 'Sohbetler';

  @override
  String get navNotifications => 'Bildirimler';

  @override
  String get chatsSearchHint => 'Sohbetlerde ara';

  @override
  String get chatsEmptyTitle => 'Henüz sohbet yok';

  @override
  String get chatsEmptyBody =>
      'Sakladığın sohbet uygulamalarından (WhatsApp, Telegram, SMS) gelen mesajlar burada kişi kişi toplanır.';

  @override
  String get chatsChooseApps => 'Uygulamaları seç';

  @override
  String chatsNoMatch(String query) {
    return '\"$query\" ile eşleşen sohbet yok';
  }

  @override
  String chatDeletedCount(int count) {
    return '$count silindi';
  }

  @override
  String chatUnreadCount(int count) {
    return '$count okunmamış';
  }

  @override
  String chatMessageCount(int count) {
    return '$count mesaj';
  }

  @override
  String get chatPhoto => 'Fotoğraf';

  @override
  String get chatDeletedBySender => 'Gönderen sildi';

  @override
  String chatCopyCode(String code) {
    return '$code kopyala';
  }

  @override
  String get statisticsTitle => 'İstatistikler';

  @override
  String get statisticsSubtitle => 'En yoğun saatler, günler ve uygulamalar';

  @override
  String statComparedYesterday(int count) {
    return 'dün $count';
  }

  @override
  String appsTodaySummary(int today, int yesterday) {
    return 'Bugün $today · dün $yesterday';
  }

  @override
  String get sectionPrivacy => 'Gizlilik ve güvenlik';

  @override
  String get sectionAlerts => 'Uyarılar';

  @override
  String get sectionStorage => 'Depolama ve yedek';

  @override
  String get aboutTagline =>
      'Her bildirim, içindeki kodlar ve gönderenlerin sildiği mesajlar - bu telefonda saklanır, hiçbir yere yüklenmez.';

  @override
  String appsNotificationCount(int count) {
    return '$count bildirim saklandı';
  }

  @override
  String get appsNothingKeptYet => 'Henüz bir şey saklanmadı';

  @override
  String get statTrendUp => 'Dünden fazla';

  @override
  String get statTrendDown => 'Dünden az';

  @override
  String get statTrendSame => 'Dünle aynı';

  @override
  String get themeLabel => 'Tema';

  @override
  String appsKeepToggle(String app) {
    return '$app saklansın';
  }

  @override
  String activityLoudestOverall(String app, int count) {
    return 'Toplamda en gürültülü: $app ($count)';
  }

  @override
  String get alertsBlockedBody =>
      'Android bu uygulamanın bildirimlerini engelliyor; kodlar ve silinen mesajlar uyarısız geliyor.';

  @override
  String get alertsAllowAction => 'İzin ver';

  @override
  String restoreSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tanesi zaten vardı',
    );
    return '$_temp0';
  }

  @override
  String get restoreFailFileNotFound => 'Dosya bulunamadı.';

  @override
  String get restoreFailPassphraseNeeded =>
      'Bu yedek şifreli. Geri yüklemek için parolasını girin.';

  @override
  String get restoreFailWrongPassphrase =>
      'Parola yanlış ya da dosya değiştirilmiş veya bozulmuş.';

  @override
  String get restoreFailNotABackup =>
      'Bu bir Notification Keeper yedeği değil.';

  @override
  String get restoreFailUnreadable => 'Bu yedek bozuk, okunamıyor.';

  @override
  String get listenerDownTitle => 'Bildirimler uygulamaya ulaşmıyor';

  @override
  String get listenerDownBody =>
      'Android, Notification Keeper\'a bildirim iletmeyi bıraktı; yeni gelenler saklanmıyor. Yeniden deneyin; sürerse bildirim erişimini kapatıp açın.';

  @override
  String get listenerDownBodyXiaomi =>
      'Xiaomi, Notification Keeper\'ı arka planda durdurdu; yeni gelenler saklanmıyor. Uygulama ayarlarında Otomatik başlatmayı açın, Pil tasarrufunu Kısıtlama yok yapın, sonra yeniden deneyin.';

  @override
  String get listenerRetryAction => 'Yeniden dene';

  @override
  String get appSettingsAction => 'Uygulama ayarları';

  @override
  String get keepRunningTitle => 'Xiaomi\'de arka planda çalışsın';

  @override
  String get keepRunningBody =>
      'Uygulama ayarlarında Otomatik başlatmayı açın ve Pil tasarrufunu Kısıtlama yok yapın. Yoksa Xiaomi uygulamayı arka planda durdurur ve bildirimler saklanmayı bırakır.';

  @override
  String get chatSticker => 'Çıkartma';

  @override
  String chatDeletedAfter(String duration) {
    return 'Gönderen $duration sonra sildi';
  }

  @override
  String durationSeconds(int count) {
    return '$count sn';
  }

  @override
  String durationMinutes(int count) {
    return '$count dk';
  }

  @override
  String durationHours(int count) {
    return '$count sa';
  }

  @override
  String get chatSearchAction => 'Bu sohbette ara';

  @override
  String chatSearchCount(int count) {
    return '$count mesaj bulundu';
  }

  @override
  String chatSearchNone(String query) {
    return 'Bu sohbette \"$query\" geçmiyor';
  }

  @override
  String chatPhotoCount(int count) {
    return '$count fotoğraf';
  }

  @override
  String get chatShareAction => 'Metin olarak paylaş';

  @override
  String get chatShareFailed => 'Sohbet paylaşılamadı';

  @override
  String get showInChatAction => 'Sohbette göster';

  @override
  String openAppAction(String app) {
    return '$app uygulamasını aç';
  }

  @override
  String appNotOpened(String app) {
    return '$app açılamadı. Bu telefondan kaldırılmış olabilir.';
  }

  @override
  String get markAllReadAction => 'Tümünü okundu işaretle';

  @override
  String markedReadCount(int count) {
    return '$count bildirim okundu işaretlendi';
  }

  @override
  String pausedUntil(String time) {
    return 'Duraklatıldı, bitiş: $time';
  }

  @override
  String get pauseExplained => 'Duraklatılmışken gelenler saklanmaz.';

  @override
  String get vaultRelockTitle => 'Uygulamadan çıkınca kilitle';

  @override
  String get vaultRelockAtOnce => 'Hemen';

  @override
  String vaultRelockSeconds(int count) {
    return '$count saniye sonra';
  }

  @override
  String vaultRelockMinutes(int count) {
    return '$count dakika sonra';
  }

  @override
  String get vaultLockNow => 'Şimdi kilitle';

  @override
  String chatYou(String message) {
    return 'Sen: $message';
  }

  @override
  String chatOwnTime(String time) {
    return 'Sen, $time';
  }

  @override
  String get chatEdited => 'Düzenlendi · Orijinali gör';

  @override
  String chatEditedFrom(String text) {
    return 'düzenlendi, önce: $text';
  }

  @override
  String get editedBadge => 'Düzenlendi';

  @override
  String get editedTitle => 'Gönderen düzenledi';

  @override
  String get editedOriginal => 'Orijinali';

  @override
  String editedVersion(int number) {
    return '$number. düzenleme';
  }

  @override
  String get editedBefore => 'Düzenlenmeden önce';

  @override
  String get ownReplyLabel => 'Bildirimden yazdığın yanıt';

  @override
  String get chatToLatest => 'Son mesaja git';

  @override
  String get chatArrangeAction => 'Adlandır, sabitle, birleştir…';

  @override
  String get chatRenameAction => 'Adlandır';

  @override
  String get chatRenameTitle => 'Bu sohbetin adı';

  @override
  String chatRenameHint(String title) {
    return '“$title” adına dönmek için boş bırak.';
  }

  @override
  String get chatPinAction => 'En üste sabitle';

  @override
  String get chatUnpinAction => 'Sabitlemeyi kaldır';

  @override
  String get chatPinned => 'Sabitlendi';

  @override
  String get chatMergeAction => 'Başka bir sohbetle birleştir';

  @override
  String get chatMergeHint =>
      'Birden fazla uygulamadan ya da numaradan yazan biri için';

  @override
  String chatMergeTitle(String name) {
    return '“$name” hangi sohbetle birleşsin?';
  }

  @override
  String chatMerged(String other, String name) {
    return '“$other” artık “$name” sohbetinde';
  }

  @override
  String get chatSeparateAction => 'Yeniden ayır';

  @override
  String chatSeparated(String name) {
    return '“$name” yeniden ayrıldı';
  }

  @override
  String get chatHideAction => 'Listeden gizle';

  @override
  String get chatHideHint =>
      'Mesajları saklanmaya devam eder ve aramada çıkar. Gizli sohbetler listenin sonundadır.';

  @override
  String get chatUnhideAction => 'Listede yeniden göster';

  @override
  String chatHidden(String name) {
    return '“$name” gizlendi';
  }

  @override
  String chatsHiddenCount(int count) {
    return '$count gizli sohbet';
  }

  @override
  String get chatNoneDeletedTitle => 'Silinen mesaj görülmedi';

  @override
  String get chatNoneDeletedBody =>
      'Gönderenin sildiği bir mesaj, ancak bildirimi hâlâ ekrandayken fark edilebilir. Sohbeti kendi uygulamasında açınca ya da bildirimi temizleyince bu biter: Android sonradan silineni bildirmez. Mesajın kendisi her durumda burada kalır.';

  @override
  String get chatDeletedMessages => 'Silinen mesajlar';

  @override
  String get chatLinks => 'Bağlantılar';

  @override
  String get chatVideo => 'Video';

  @override
  String get fileVoice => 'Sesli mesaj';

  @override
  String get fileDocument => 'Belge';

  @override
  String get filePlaying => 'Çalıyor';

  @override
  String get fileNoApp => 'Bu telefonda bu dosyayı açacak bir uygulama yok';

  @override
  String get fileNotSaved => 'Kaydedilemedi. Bunun yerine paylaşabilirsin.';

  @override
  String filesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dosya telefona kaydedildi',
      one: 'Telefona kaydedildi',
    );
    return '$_temp0';
  }

  @override
  String get fileSaveAction => 'Telefona kaydet';

  @override
  String fileMatchedByTime(String name) {
    return '$name. Sohbet uygulamasının klasöründen alındı; saatine göre eşleştirildi ya da sen seçtin.';
  }

  @override
  String get galleryTitle => 'Galeri';

  @override
  String get galleryVideos => 'Videolar';

  @override
  String get galleryFiles => 'Ses ve belgeler';

  @override
  String get galleryEmpty =>
      'Burada henüz bir şey yok. Saklanan fotoğraf, video, sesli mesaj ve belgeler burada görünür.';

  @override
  String galleryDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dosya silinsin mi?',
      one: 'Bu dosya silinsin mi?',
    );
    return '$_temp0';
  }

  @override
  String get galleryDeleteBody =>
      'Yalnızca fotoğraf veya dosya silinir, mesaj arşivde kalır. Bu geri alınamaz.';

  @override
  String galleryDeleted(int count) {
    return '$count dosya silindi';
  }

  @override
  String selectedCount(int count) {
    return '$count seçildi';
  }

  @override
  String missingMediaBody(String app) {
    return '$app bu resmi ya da dosyayı bildirimine koymamış. Klasörünü seçersen indirdiklerinin kopyası burada saklanır; bugün gelenler de aranır.';
  }

  @override
  String get missingMediaDismiss => 'Gerek yok';

  @override
  String get missingMediaPick => 'Klasörü seç';

  @override
  String get findMediaAction => 'Resmi veya dosyayı bul';

  @override
  String get findMediaHint => 'Buradaki bir resim ya da dosya bulunamadı.';

  @override
  String get findMediaChoose =>
      'Bu mesajla gelen hangisi? Bunlar mesajdan sonra indirilmiş.';

  @override
  String findMediaNothing(String app) {
    return '$app bu mesaj için klasörüne bir şey kaydetmemiş. Henüz indirmemiş olabilir: orada bir kez aç, sonra yeniden ara.';
  }

  @override
  String findMediaNoFolder(String app) {
    return '$app bunu bildirimine koymamış. Telefonunda varsa buraya ekleyebilirsin.';
  }

  @override
  String findMediaFolder(String folder) {
    return 'Klasör: $folder';
  }

  @override
  String get findMediaFailed => 'Bu dosya okunamadı. Başka birini dene.';

  @override
  String get findMediaAgain => 'Yeniden ara';

  @override
  String get findMediaOtherFolder => 'Başka klasör seç';

  @override
  String get findMediaFromPhone => 'Telefondan seç';

  @override
  String get downloadedMediaTitle => 'Videolar, sesli mesajlar, belgeler';

  @override
  String get downloadedMediaSubtitle =>
      'Kapalı. Sohbet uygulamalarının indirdiklerinin kopyasını sakla';

  @override
  String downloadedMediaApps(int count) {
    return '$count uygulama için açık';
  }

  @override
  String get downloadedMediaIntro =>
      'Sohbet uygulamaları videoları, sesli mesajları ve belgeleri, bazen fotoğrafları ve çıkartmaları da bildirime koymaz, kendi klasörüne indirir. O klasörü seçersen bir şey gelir gelmez kopyası burada saklanır; gönderen herkesten silse bile kalır.';

  @override
  String get downloadedMediaNoApps =>
      'İndirdiklerini başka bir uygulamanın okuyabileceği yerde tutan bir sohbet uygulaması bulunamadı.';

  @override
  String get downloadedMediaOff => 'Kapalı';

  @override
  String get downloadedMediaOn => 'Açık. İndirdiği her şey saklanıyor';

  @override
  String get downloadedMediaLost => 'Klasör artık okunamıyor. Yeniden aç.';

  @override
  String get downloadedMediaStepFolder =>
      'Android\'in klasör seçicisi uygulamanın kendi klasöründe açılır. “Bu klasörü kullan”a, sonra “İzin ver”e dokun.';

  @override
  String get downloadedMediaStepAuto =>
      'Yalnızca inen dosyalar saklanabilir. Sohbet uygulamasında otomatik indirmeyi aç. WhatsApp\'ta Ayarlar > Depolama ve veriler altındadır.';

  @override
  String get downloadedMediaStepTime =>
      'Dosya mesajıyla saatine göre eşleştirilir. İki sohbete aynı anda dosya gelirse karışabilirler.';

  @override
  String get downloadedMediaStepPrivate =>
      'Telefondaki başka hiçbir şey okunamaz, hiçbir şey telefondan çıkmaz. Kendi gönderdiklerin alınmaz.';

  @override
  String get mediaLimitTitle => 'Fotoğraf ve dosyalar için yer sınırı';

  @override
  String get mediaLimitBody =>
      'Sınıra ulaşılınca en eskiler silinir. Yıldızlılar ve gönderenin sildikleri kalır, mesajların kendisi de.';

  @override
  String get mediaLimitNone => 'Sınır yok';

  @override
  String get deleteAllPhotosSubtitle => 'Mesajlar kalır';

  @override
  String get shareAction => 'Paylaş';

  @override
  String get sectionNoise => 'Daha az gürültü';

  @override
  String get rulesTitle => 'Kurallar';

  @override
  String get rulesSubtitle =>
      'Belirli bildirimleri temizle, beklet, yıldızla ya da etiketle';

  @override
  String get rulesIntro =>
      'Kural, uyduğu her bildirime gelir gelmez bir şey yapar. Doğrulama kodu içeren ya da takip ettiğin bir kelimenin geçtiği bildirim asla temizlenmez, dışarıda bırakılmaz.';

  @override
  String get rulesEmpty =>
      'Henüz kural yok. Bunlardan biriyle başla ya da kendin yaz.';

  @override
  String get ruleNew => 'Yeni kural';

  @override
  String get ruleEdit => 'Kuralı düzenle';

  @override
  String get ruleSave => 'Kaydet';

  @override
  String get ruleName => 'Ad (isteğe bağlı)';

  @override
  String get ruleWhen => 'Bir bildirim…';

  @override
  String get ruleThen => '…ise';

  @override
  String get ruleApps => 'şu uygulamalardan birinden geldiyse';

  @override
  String get ruleAnyApp => 'Herhangi bir uygulama';

  @override
  String get ruleWords => 'şu kelimelerden birini içeriyorsa';

  @override
  String get ruleWordsHint => 'Kelime ekle';

  @override
  String get ruleWordsHelp => '“kargo”, “kargonuz” ve “kargoya”yı da bulur';

  @override
  String get ruleTime => 'şu saatler arasında geldiyse';

  @override
  String get ruleAnyTime => 'Her saatte';

  @override
  String get ruleTag => 've şu etiketi ekle (isteğe bağlı)';

  @override
  String get ruleTagNeeded => 've şu etiketi ekle';

  @override
  String get ruleActionTag => 'Yalnızca etiket ekle';

  @override
  String get ruleActionTagHelp => 'Olduğu yerde kalır.';

  @override
  String get ruleActionStar => 'Yıldızla';

  @override
  String get ruleActionStarHelp => 'Yıldızlılar temizlikte silinmez.';

  @override
  String get ruleActionAlert => 'Her zaman uyar';

  @override
  String get ruleActionAlertHelp => 'Sessiz saatlerde de.';

  @override
  String get ruleActionSweep => 'Sakla ve telefonun bildirimlerinden temizle';

  @override
  String get ruleActionSweepHelp =>
      'O zaman yalnızca burada olur. Gönderen sonradan silerse bu artık fark edilemez.';

  @override
  String get ruleActionDigest => 'Özete kadar beklet';

  @override
  String get ruleActionDigestHelp =>
      'Saklanır ve temizlenir; seçtiğin saatlerde diğerleriyle birlikte bildirilir.';

  @override
  String get ruleActionDiscard => 'Saklama';

  @override
  String get ruleActionDiscardHelp =>
      'Telefonun bildirimlerinde kalır ama arşive hiç girmez. Bu geri alınamaz.';

  @override
  String ruleFits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Arşivdeki $count bildirime uyuyor',
      zero: 'Arşivdeki hiçbir bildirime uymuyor',
    );
    return '$_temp0';
  }

  @override
  String get ruleNeedsMore => 'Bir uygulama, kelime ya da saat seç';

  @override
  String get ruleNeedsTag => 'Eklenecek etiketi yaz';

  @override
  String get ruleDelete => 'Kuralı sil';

  @override
  String get ruleDeleted => 'Kural silindi';

  @override
  String get ruleTemplateCargo => 'Kargo ve teslimat';

  @override
  String get ruleTemplateAds => 'Kampanya ve reklam';

  @override
  String get ruleTemplateMoney => 'Harcamalar';

  @override
  String get ruleTemplateNight => 'Geceler';

  @override
  String get ruleTemplateCargoWords => 'kargo,kurye,teslimat,dağıtım,paketiniz';

  @override
  String get ruleTemplateAdsWords =>
      'kampanya,indirim,fırsat,kupon,hediye çeki';

  @override
  String get ruleTemplateMoneyWords =>
      'harcama,ödeme,alışveriş,işleminiz,hesabınız';

  @override
  String get ruleTemplateCargoTag => 'kargo';

  @override
  String get ruleTemplateMoneyTag => 'harcama';

  @override
  String get digestTitle => 'Özet';

  @override
  String get digestSubtitle => 'Kuralların beklettikleri, günde birkaç kez';

  @override
  String get digestTimesTitle => 'Verildiği saatler';

  @override
  String get digestAddTime => 'Saat ekle';

  @override
  String get digestWaiting => 'Sonraki özeti bekleyenler';

  @override
  String get digestEmpty =>
      'Bekletilen bir şey yok. Bildirimleri bekleten bir kural oluşturursan tek tek ses çıkarmak yerine günde birkaç kez burada listelenir.';

  @override
  String get digestMakeRule => 'Kurallara git';

  @override
  String get remindMeAction => 'Hatırlat';

  @override
  String remindAtLabel(String time) {
    return 'Hatırlatma: $time';
  }

  @override
  String get remindCancel => 'Hatırlatmayı iptal et';

  @override
  String get remindHalfHour => '30 dakika sonra';

  @override
  String get remindTwoHours => '2 saat sonra';

  @override
  String get remindTonight => 'Bu akşam 20:00';

  @override
  String get remindTomorrow => 'Yarın 09:00';

  @override
  String get remindPick => 'Zaman seç';

  @override
  String get filterReminders => 'Hatırlatmalar';

  @override
  String get captureLogTitle => 'Neden saklanmadı?';

  @override
  String get captureLogSubtitle =>
      'Bağlantı, deneme ve son bildirimlere ne olduğu';

  @override
  String get captureLogIntro =>
      'Bu uygulamaya bildirilen son 200 bildirim, metinleri olmadan. Kaydedilmez, uygulama yeniden başlayınca sıfırlanır. Burada da olmayan bir bildirim uygulamaya hiç ulaşmamıştır.';

  @override
  String get captureLogEmpty => 'Uygulama başladığından beri bir şey gelmedi.';

  @override
  String get captureKept => 'Saklandı';

  @override
  String get captureKnown => 'Zaten arşivde';

  @override
  String get captureNotMonitored =>
      'Saklanmadı: bu uygulama Uygulamalar\'da kapalı';

  @override
  String get capturePaused => 'Saklanmadı: bu uygulama duraklatılmış';

  @override
  String get captureOngoing =>
      'Saklanmadı: arama ya da indirme gibi süren bir iş';

  @override
  String get captureSummary => 'Saklanmadı: yalnızca bir grubun başlığı';

  @override
  String get capturePlayer => 'Saklanmadı: müzik çalar düğmeleri';

  @override
  String get captureEmpty => 'Saklanmadı: metni yoktu';

  @override
  String get captureDiscarded => 'Saklanmadı: kurallarından biri öyle diyor';

  @override
  String get captureSwept => 'Bir kural telefonun bildirimlerinden temizledi';

  @override
  String get searchFilters =>
      'uygulama: kimden: durum:okunmamış durum:yıldızlı durum:silinmiş içerik:foto içerik:ses içerik:bağlantı içerik:kod önce: sonra:';

  @override
  String get pickedLabel => 'Seçildi';

  @override
  String get copyTextAction => 'Metni kopyala';

  @override
  String get markUnreadAction => 'Okunmadı olarak işaretle';

  @override
  String selectionDeleted(int count) {
    return '$count bildirim silindi';
  }

  @override
  String get shredAllAction => 'Bütün kodları şimdi imha et';

  @override
  String shredAllTitle(int count) {
    return '$count kod imha edilsin mi?';
  }

  @override
  String get shredAllBody =>
      'Rakamlar arşivden kalıcı olarak silinir. Mesajlar kalır.';

  @override
  String get shredAllDone => 'Kodlar imha edildi';

  @override
  String codeMinutesLeft(int minutes) {
    return '$minutes dk kaldı';
  }

  @override
  String get replyHint => 'Yanıtla';

  @override
  String get replySend => 'Gönder';

  @override
  String get replyFailed =>
      'Gönderilemedi: bildirim artık yok. Yanıtlamak için sohbeti aç.';

  @override
  String weekHeatmapTitle(int days) {
    return 'Hafta boyunca, son $days günde';
  }

  @override
  String weekHeatmapPeak(String day, String hour) {
    return 'En yoğun: $day $hour';
  }

  @override
  String get weekHeatmapEmpty => 'Son 30 günde bir şey yok.';

  @override
  String get blackThemeTitle => 'Tam siyah';

  @override
  String get blackThemeSubtitle =>
      'Koyu tema için. OLED ekranda pil tasarrufu sağlar.';

  @override
  String get wallpaperColorTitle => 'Renkler duvar kâğıdından';

  @override
  String get wallpaperColorSubtitle => 'Uygulamanın kendi moru yerine';

  @override
  String get clearClipboardTitle => 'Koddan sonra panoyu boşalt';

  @override
  String get clearClipboardSubtitle =>
      'Kod kopyalandıktan bir dakika sonra. Android o sırada panoda ne olduğunu göstermediği için arada kopyaladığın başka bir şey de gider.';

  @override
  String get keepRunningSamsung =>
      'Uygulama ayarlarında Pil\'i açıp Kısıtlanmamış\'ı seç. Sonra Ayarlar > Pil > Arka plan kullanım sınırları altında “Asla uyku moduna geçmeyen uygulamalar”a ekle. Yoksa telefon uygulamayı uyutabilir ve bildirimler saklanmaz olur.';

  @override
  String get keepRunningHuawei =>
      'Telefonun ayarlarında Uygulamalar > Uygulama başlatma\'yı aç, Notification Keeper için otomatik yönetimi kapat, Otomatik başlatma ve Arka planda çalışma\'ya izin ver. Yoksa telefon uygulamayı durdurabilir ve bildirimler saklanmaz olur.';

  @override
  String get keepRunningOppo =>
      'Uygulama ayarlarında Pil kullanımı\'nı açıp arka plan etkinliğine ve otomatik başlatmaya izin ver. Yoksa telefon uygulamayı durdurabilir ve bildirimler saklanmaz olur.';

  @override
  String get keepRunningVivo =>
      'Telefonun ayarlarında Notification Keeper için Otomatik başlatma\'ya, Pil altında da yüksek arka plan güç tüketimine izin ver. Yoksa telefon uygulamayı durdurabilir ve bildirimler saklanmaz olur.';

  @override
  String get listenerDownBodyMaker =>
      'Telefon Notification Keeper\'ı arka planda durdurdu, bu yüzden yeni bir şey saklanmıyor.';

  @override
  String get appDeleteAllAction => 'Bu uygulamadan gelen her şeyi sil';

  @override
  String appDeleteAllTitle(String app) {
    return '$app geçmişi silinsin mi?';
  }

  @override
  String appDeleteAllBody(int count) {
    return '$count bildirim, fotoğrafları ve dosyalarıyla kalıcı olarak silinir. Yenileri saklanmaya devam eder.';
  }

  @override
  String get linkNotOpened => 'Bunu açacak uygulama yok, kopyalandı.';

  @override
  String get sectionCards => 'Senin için derlenenler';

  @override
  String get parcelsTitle => 'Kargolar';

  @override
  String get parcelsSubtitle =>
      'Kargo firmalarının yazdıkları, Bildirimler sekmesinin başında tek satırda';

  @override
  String get parcelPreparing => 'Hazırlanıyor';

  @override
  String get parcelShipped => 'Yolda';

  @override
  String get parcelOutForDelivery => 'Dağıtımda';

  @override
  String get parcelNotDelivered => 'Teslim edilemedi';

  @override
  String get parcelDelivered => 'Teslim edildi';

  @override
  String parcelCode(String code) {
    return 'Kurye kodu: $code';
  }

  @override
  String get parcelCopyNumber => 'Takip numarasını kopyala';

  @override
  String showAllCount(int count) {
    return 'Hepsini göster ($count)';
  }

  @override
  String get showLessAction => 'Daha az göster';

  @override
  String get spendingTitle => 'Harcamalar';

  @override
  String get spendingSubtitle =>
      'Bankalarının bildirimlerinden bu ayın toplamı, İstatistik ekranında';

  @override
  String get spendingNone => 'Bu ay harcama bildirimi görülmedi.';

  @override
  String spendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bu ay $count ödeme',
      one: 'Bu ay 1 ödeme',
    );
    return '$_temp0';
  }

  @override
  String spendingLastMonth(String sum) {
    return 'Geçen ay: $sum';
  }

  @override
  String get spendingNote =>
      'Bildirimlerden, yalnızca bu telefonda okunuyor. Bankanın bildirmediği ödeme burada yok; doğrusu için hesap özetine bak.';

  @override
  String get hiddenAppsTitle => 'Gizli uygulamalar';

  @override
  String get hiddenAppsSubtitle => 'PIN girilmeden hiçbir yerde görünmezler';

  @override
  String get hiddenAppsIntro =>
      'Bu uygulamalardan gelenler saklanır ama Sohbetler\'de, Bildirimler\'de, İstatistik\'te, galeride, aramada, widget\'larda ve dışa aktarmada görünmez. Uyarılar yalnızca bir şey geldiğini söyler.';

  @override
  String get hiddenAppsShow => 'Şimdilik göster';

  @override
  String get hiddenAppsShowSubtitle =>
      'Uygulamadan çıkana ya da kasayı kilitleyene kadar';

  @override
  String get hiddenAppsLimits =>
      'Bildirimleri telefon göstermeye devam eder; o Android\'in ayarlarındadır. Yedeğin içinde bulunurlar, geri yüklenince de gizli kalırlar. Kasa kapatılınca yeniden görünürler.';

  @override
  String hiddenAppsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uygulama gizli',
    );
    return '$_temp0';
  }

  @override
  String hiddenAppsNoPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uygulama gizli kaldı, görmek için kasayı kur',
    );
    return '$_temp0';
  }

  @override
  String get vaultSetUpAction => 'Kasayı kur';

  @override
  String get vaultFailuresTitle => 'Yanlış PIN denemeleri';

  @override
  String vaultFailuresLast(String time) {
    return 'Sonuncusu: $time';
  }

  @override
  String vaultWrongPins(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Son girişinden beri $count kez yanlış PIN denendi, sonuncusu $time',
      one: 'Son girişinden beri yanlış bir PIN denendi: $time',
    );
    return '$_temp0';
  }

  @override
  String get autoBackupTitle => 'Otomatik yedek';

  @override
  String get autoBackupSubtitle => 'Şifreli, seçtiğin klasöre';

  @override
  String get autoBackupIntro =>
      'Bütün arşivi, uygulama açık olmasa da, seçtiğin klasöre yazar. Yedeğin kendisi hiçbir yere gönderilmez: kopyası başka yerde de dursun istersen, bulut ya da bilgisayar uygulamanın eşitlediği bir klasör seç.';

  @override
  String get autoBackupNote =>
      'Son beş yedek kalır, eskileri silinir. Geri yüklemek için “Yedekten geri yükle”yi kullan.';

  @override
  String get autoBackupPassword => 'Parola';

  @override
  String get autoBackupPasswordAgain => 'Parola, bir daha';

  @override
  String get autoBackupPasswordNote =>
      'Bir yere yaz: o olmadan yedeği kimse açamaz, sen de.';

  @override
  String autoBackupPasswordShort(int count) {
    return 'En az $count karakter';
  }

  @override
  String get autoBackupPasswordDiffers => 'İkisi aynı değil';

  @override
  String get showPassword => 'Parolayı göster';

  @override
  String get hidePassword => 'Parolayı gizle';

  @override
  String get autoBackupDaily => 'Her gün';

  @override
  String get autoBackupWeekly => 'Haftalık';

  @override
  String get autoBackupMonthly => 'Aylık';

  @override
  String get autoBackupStart => 'Klasör seç ve başlat';

  @override
  String get autoBackupDone => 'Yedek yazıldı';

  @override
  String get autoBackupFolderFailed =>
      'Klasöre yazılamadı. Başka bir klasör seç.';

  @override
  String get autoBackupOn => 'Açık';

  @override
  String get autoBackupFailed => 'Son yedek yazılamadı';

  @override
  String autoBackupLast(String time, String size) {
    return 'Sonuncusu: $time, $size';
  }

  @override
  String autoBackupFolder(String name) {
    return 'Klasör: $name';
  }

  @override
  String get autoBackupNowSubtitle => 'Aynı klasöre, aynı parolayla';

  @override
  String get autoBackupChange => 'Klasörü ya da parolayı değiştir';

  @override
  String get autoBackupChangeSubtitle =>
      'Şimdiki yedekler eski parolayla kalır';

  @override
  String get autoBackupStop => 'Otomatik yedeği kapat';

  @override
  String get autoBackupStopped => 'Kapatıldı. Klasördeki yedekler duruyor.';

  @override
  String get notificationsBlockedTitle => 'Bildirimler engelli';

  @override
  String get notificationsBlockedBody =>
      'Android bu uygulamanın bildirim göstermesine izin vermiyor, bu yüzden hatırlatmalar ve özet görünemez. İzin verene kadar beklerler.';

  @override
  String get deleteFailed => 'Silinemedi: bir şey ters gitti';

  @override
  String get bridgeTitle => 'Cihaz Köprüsü';

  @override
  String get bridgeSubtitle => 'Başka bir telefona gelenleri bu telefonda gör';

  @override
  String bridgePairedWith(String name) {
    return '$name ile eşleşti';
  }

  @override
  String get bridgeIntro =>
      'Bir telefonu evde bırak; bildirimlerini, SMS kodlarını ve aramalarını yanındaki telefonda gör.';

  @override
  String get bridgePrivacy =>
      'Her şey gönderilmeden önce telefonda şifrelenir. Sunucu ne yazdığını, hangi uygulamadan geldiğini ya da telefonların adını göremez.';

  @override
  String get bridgeNotSetUp =>
      'Köprü bu sürümde kapalı, çünkü sunucu bilgisi olmadan derlendi. Kendi ücretsiz Supabase projenle nasıl derleneceği supabase/README.md dosyasında yazıyor.';

  @override
  String get bridgeOffline =>
      'Sunucuya ulaşılamıyor. Kendiliğinden yeniden denenecek.';

  @override
  String get bridgeFailed => 'Bir şey ters gitti. Yeniden dene.';

  @override
  String get bridgeThisPhone => 'Bu telefon';

  @override
  String get bridgeOtherPhone => 'Diğer telefon';

  @override
  String get bridgeNameLabel => 'Bu telefonun adı';

  @override
  String get bridgeNameHint => 'ör. Evdeki Cihaz';

  @override
  String get bridgeRoleSends => 'Gönderir';

  @override
  String get bridgeRoleReceives => 'Alır';

  @override
  String get bridgeRoleBoth => 'İkisi de';

  @override
  String get bridgeRoleSendsNote => 'Buraya gelenler diğer telefona iletilir.';

  @override
  String get bridgeRoleReceivesNote => 'Diğer telefona gelenleri gösterir.';

  @override
  String get bridgeRoleBothNote => 'İki telefon da gelenleri birbirine iletir.';

  @override
  String get bridgePairNote =>
      'Telefonlardan birinde kodu göster, diğerinde gir. iPhone yalnızca alıcı olabilir, kodu da burada gösterirsin: Apple hiçbir uygulamaya SMS\'leri ya da başka uygulamaların bildirimlerini okutmuyor.';

  @override
  String get bridgeShowCode => 'Kod göster';

  @override
  String get bridgeEnterCode => 'Kod gir';

  @override
  String get bridgeCodeField => '6 haneli kod';

  @override
  String get bridgeConnect => 'Bağlan';

  @override
  String get bridgeCodeTitle => 'Bu kodu diğer telefonda gir';

  @override
  String bridgeCodeLeft(String time) {
    return '$time daha geçerli';
  }

  @override
  String get bridgeConnecting => 'Telefonlar birbirini buluyor…';

  @override
  String get bridgeCompareTitle => 'İki ekranda da bu sayı mı yazıyor?';

  @override
  String get bridgeCompareBody =>
      'Aynıysa arada kimse yok. Farklıysa onaylama: araya giren biri okuyor olabilir.';

  @override
  String get bridgeSame => 'Evet, aynı';

  @override
  String get bridgeDifferent => 'Hayır, farklı';

  @override
  String get bridgeConfirmed => 'Şimdi diğer telefonda da onayla.';

  @override
  String get bridgeWrongCode => 'Bu kod yanlış ya da süresi dolmuş.';

  @override
  String get bridgeTooMany =>
      'Çok fazla deneme oldu. On dakika bekleyip yeniden dene.';

  @override
  String get bridgeExpired => 'Süre doldu. Baştan başla.';

  @override
  String get bridgeEnded => 'Eşleşmeyi diğer telefon bitirdi.';

  @override
  String get bridgeTampered =>
      'Anahtarlar uyuşmuyor, bu yüzden eşleşme yapılmadı. Güvendiğin bir ağda baştan başla.';

  @override
  String bridgeSeen(String when) {
    return 'Son haber: $when';
  }

  @override
  String get bridgeSeenNever => 'Henüz haber gelmedi';

  @override
  String get bridgeSilent =>
      'Bir saatten uzun süredir ses yok. Kapalı ya da internetsiz olabilir.';

  @override
  String bridgeBattery(int percent) {
    return 'Pil %$percent';
  }

  @override
  String bridgeBatteryCharging(int percent) {
    return 'Pil %$percent, şarj oluyor';
  }

  @override
  String get bridgeTest => 'Deneme gönder';

  @override
  String get bridgeTesting => 'Diğer telefon bekleniyor…';

  @override
  String get bridgeTestNote =>
      'Diğer telefonda, bir kodun geleceği şekilde bir deneme bildirimi gösterir.';

  @override
  String get bridgeTestArrived =>
      'Deneme ulaştı. Diğer telefon şimdi gösteriyor.';

  @override
  String get bridgeTestSent =>
      'Deneme sunucuda, ama diğer telefon henüz almadı. Ekranı kapalıyken bu dakikalar sürebilir; ekran açılınca hemen görünür.';

  @override
  String get bridgeTestOffline =>
      'Deneme gönderilemedi: sunucuya ulaşılamıyor.';

  @override
  String get bridgeWhatGoes => 'Buradan gidenler';

  @override
  String get bridgeSms => 'SMS';

  @override
  String get bridgeSmsNote => 'Kodlarıyla birlikte, geldiği anda';

  @override
  String get bridgeCodesOnly => 'Yalnızca kod içerenler';

  @override
  String get bridgeCalls => 'Aramalar';

  @override
  String get bridgeCallsNote => 'Çalan, cevapsız ve yanıtlanan';

  @override
  String get bridgeApps => 'Uygulama bildirimleri';

  @override
  String get bridgeAppsNone => 'Hiçbiri seçilmedi';

  @override
  String get bridgeAppsAll => 'Arşivin sakladığı hepsi';

  @override
  String bridgeAppsCount(int count) {
    return '$count uygulama';
  }

  @override
  String bridgeAppsAllBut(int count) {
    return '$count uygulama dışında hepsi';
  }

  @override
  String get bridgeAppsIntro =>
      'Yalnızca arşivin sakladığı uygulamalar listelenir. Diğerlerini önce Uygulamalar sekmesinde aç.';

  @override
  String get bridgeAppsOnly => 'Yalnızca bunlar';

  @override
  String get bridgeAppsExcept => 'Bunlar dışında';

  @override
  String get bridgeAppsHidden =>
      'PIN\'in arkasına gizlenen uygulamalar burada listelenmez; yalnızca görünürken seçildilerse giderler.';

  @override
  String get bridgePermissions => 'Gereken izinler';

  @override
  String get bridgeSmsPermission =>
      'Olmazsa kodlar SMS uygulamasının bildiriminden alınır; Android orada gizleyebilir.';

  @override
  String get bridgeCallsPermission =>
      'Aramaları ve kimin aradığını iletmek için.';

  @override
  String get bridgeContacts => 'Kişiler';

  @override
  String get bridgeContactsPermission => 'Numara yerine isim görünsün diye.';

  @override
  String get bridgeBatteryPermission => 'Arka planda çalışma';

  @override
  String get bridgeBatteryPermissionNote =>
      'Olmazsa Android köprüyü bir süre sonra durdurabilir.';

  @override
  String get bridgeAlertsPermission => 'Bildirimler';

  @override
  String get bridgeAlertsPermissionNote =>
      'Olmazsa bir şey geldiğinde gösterilmez.';

  @override
  String get bridgeRestricted =>
      'İzin soluk görünüyor ve açılmıyorsa: uygulama ayarlarında ⋮ menüsünden “Kısıtlanmış ayarlara izin ver”i seç.';

  @override
  String get bridgeUnpair => 'Eşleşmeyi kaldır';

  @override
  String get bridgeUnpairQuestion => 'Telefonların eşleşmesi kaldırılsın mı?';

  @override
  String get bridgeUnpairBody =>
      'Anahtarlar buradan hemen silinir; diğer telefon ilk bağlandığında öğrenir. Gelmiş olanlar kalır.';

  @override
  String get filterRemote => 'Uzak Cihaz';

  @override
  String fromDevice(String name) {
    return '$name cihazından';
  }

  @override
  String get titleOnlyTitle => 'Yalnız başlığı sakla';

  @override
  String get titleOnlySubtitle =>
      'Bildirimlerinin metni, fotoğrafı, dosyası ve kodu saklanmaz. Daha önce saklananlar kalır.';

  @override
  String get appRetentionTitle => 'Saklama süresi';

  @override
  String get appRetentionExplained =>
      'Bu uygulamanın daha eski bildirimleri günlük temizlikte silinir. Yıldızlılar ve hatırlatması olanlar kalır.';

  @override
  String get keepForever => 'Hep';

  @override
  String get blockScreenshotsTitle => 'Ekran görüntüsünü engelle';

  @override
  String get blockScreenshotsSubtitle =>
      'Bu uygulamanın ekran görüntüsü ve kaydı alınamaz, son uygulamalarda içeriği görünmez';

  @override
  String get backupFilesTitle => 'Fotoğraflar ve dosyalar da';

  @override
  String get autoBackupFilesNote =>
      'Saklanan son beş yedeğin her biri o kadar daha yer kaplar.';

  @override
  String get backupWorking => 'Yedek yazılıyor…';

  @override
  String get restoreWorking => 'Geri yükleniyor…';

  @override
  String get backupNoRoom =>
      'Telefonda fotoğraflı ve dosyalı bir yedek için yeterli boş yer yok.';

  @override
  String get readingRest => 'Eski bildirimler okunuyor';

  @override
  String get noText => 'Metin yok';

  @override
  String keepDays(int days) {
    return '$days gün';
  }

  @override
  String appRetentionLikeAll(String period) {
    return 'Bütün uygulamalardaki gibi ($period)';
  }

  @override
  String backupFilesSize(int count, String size) {
    return '$count dosya, $size';
  }

  @override
  String restoredFiles(int count) {
    return '$count fotoğraf ve dosya geri yüklendi';
  }

  @override
  String restoreFilesMissing(int count) {
    return '$count dosya geri yüklenemedi';
  }

  @override
  String get bridgeIdle =>
      'Bu rollerle telefonlar arasında hiçbir şey gitmez: biri göndermeli, diğeri almalı.';

  @override
  String get bridgeEditSelf => 'Ad ve rol';

  @override
  String get bridgeStartAgain => 'Baştan başla';

  @override
  String get bridgeSave => 'Kaydet';

  @override
  String get bridgeCodeIncomplete => '6 hanenin hepsini gir';

  @override
  String get bridgeAppsEmpty =>
      'Henüz saklanan uygulama yok. Önce Uygulamalar sekmesinde birkaçını aç.';

  @override
  String healthWeek(String percent) {
    return 'Son 7 günde bağlantı: $percent';
  }

  @override
  String healthSince(String date, String percent) {
    return '$date tarihinden beri bağlantı: $percent';
  }

  @override
  String get healthNoGaps => 'Kesinti yok. Android hep iletti.';

  @override
  String get healthGaps =>
      'Kesintiler, en yenisi üstte. Sonrasında hâlâ bildirim çekmecesinde duranlar o zaman saklandı.';

  @override
  String healthGapNow(String from) {
    return '$from – şimdi';
  }

  @override
  String healthMoreGaps(int count) {
    return 've daha eski $count kesinti';
  }

  @override
  String healthHoursMinutes(int hours, int minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String get selfTestAction => 'Deneme bildirimi gönder';

  @override
  String selfTestArrived(String seconds) {
    return '$seconds sn sonra ulaştı: Android bu uygulamaya bildirim iletiyor.';
  }

  @override
  String get selfTestLost =>
      'Ulaşmadı: Android bu uygulamaya bildirim iletmiyor.';

  @override
  String get selfTestNoAccess =>
      'Bildirim erişimi kapalı, bu yüzden uygulamaya hiçbir şey ulaşmıyor.';

  @override
  String get selfTestNotAllowed =>
      'Bu uygulamanın bildirim göstermesine izin verilmemiş, bu yüzden kendine deneme gönderemiyor. Diğer uygulamaların bildirimleri yine de saklanır.';
}
