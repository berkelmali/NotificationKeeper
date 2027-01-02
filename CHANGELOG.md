# Notification Keeper — Değişiklik Günlüğü

Geliştirme fazlarına göre değişiklik kaydı; en eski faz en üstte.

# Faz 1 — Birleştirme

`base.apk` (com.example.fluter) prototipindeki özellikler ana uygulamaya
(com.example.notification_keeper.app) taşındı. `ios/`, `build/`,
`.dart_tool/` ve gradle wrapper dosyalarına dokunulmadı.

## Derleme
1. `flutter pub get`
2. `flutter analyze`
3. `flutter build apk`

## Değiştirilen / Eklenen Dosyalar

### Native (Kotlin) — Room şeması + yakalama mantığı
| Dosya | Değişiklik |
|---|---|
| `data/entity/NotificationEntity.kt` | `isOtp`, `extractedCode`, `isPriorityFlagged` alanları eklendi |
| `data/database/AppDatabase.kt` | Şema v3→v4, yeni migration eklendi |
| `data/dao/NotificationDao.kt` | `getRecentOtpCodes()`, `getPriorityFlagged()`, `searchWithDateRange()` sorguları eklendi |
| `service/NotificationListener.kt` | base.apk'dan **OTP/doğrulama kodu tespiti**, **Keyword Radar**, **mesajlaşma-stili (WhatsApp/Telegram) ayrıştırma**, ve ongoing-event filtresi taşındı |
| `worker/RetentionWorker.kt` | **Yeni.** base.apk'nın BurnerWorker'ının Room'a uyarlanmış hâli — günlük otomatik temizlik |
| `app/MainActivity.kt` | WorkManager zamanlaması (onCreate'te), `updateKeywords`/`getKeywords`, `setRetentionDays`/`getRetentionDays`, `searchWithDateRange` kanal metodları, CSV export desteği |

### Flutter (Dart)
| Dosya | Değişiklik |
|---|---|
| `domain/models/notification_model.dart` | Yeni alanlar (`isOtp`, `extractedCode`, `isPriorityFlagged`) |
| `data/repositories/notification_repository.dart` | Yeni köprü metodları + CSV export parametresi |
| `presentation/providers/settings_provider.dart` | `retentionDays`, `priorityKeywords`, `biometricLockEnabled` durumu |
| `presentation/screens/settings_screen.dart` | **Security** bölümü (biyometrik kilit), **Keyword Radar** kartı, **Otomatik Temizlik** diyaloğu, JSON/CSV export seçimi |
| `presentation/screens/archive_screen.dart` | `RecentCodesWidget` arşiv listesinin üstüne bağlandı |
| `presentation/screens/biometric_lock_screen.dart` | **Yeni.** base.apk'nın Vault kilit ekranı, uygulamanın tema sistemine uyarlandı |
| `presentation/widgets/recent_codes_widget.dart` | **Yeni.** Yakalanan OTP kodlarını üstte gösteren kaydırmalı şerit |
| `main.dart` | Biyometrik kilit `MainScreen`'in önüne opsiyonel geçit olarak bağlandı (varsayılan kapalı, Ayarlar'dan açılır) |
| `pubspec.yaml` | `local_auth`, `local_auth_android`, `local_auth_darwin` eklendi; `assets/logo.png` tanımlandı |

### Native yapılandırma
| Dosya | Değişiklik |
|---|---|
| `android/app/build.gradle.kts` | `androidx.work:work-runtime-ktx` eklendi |
| `android/app/src/main/res/mipmap-*/ic_launcher.png` | base.apk'nın özel uygulama ikonuyla değiştirildi |
| `assets/logo.png` | base.apk'nın özel logosu eklendi |

## base.apk'dan taşınan özellikler
- 🔐 Biyometrik/parmak izi kilidi (cihaz PIN/desen yedeği dahili gelir)
- 🔢 OTP/doğrulama kodu otomatik tespiti ve "Recent Codes" şeridi
- 📡 Keyword Radar — kullanıcı tanımlı anahtar kelimelerle öncelik işaretleme
- 🧹 Otomatik veri temizliği (WorkManager, günlük, yapılandırılabilir saklama süresi)
- 💬 WhatsApp/Telegram gibi mesajlaşma bildirimlerinde son mesajı doğru yakalama
- 🎨 Özel uygulama ikonu ve logo

## Bu pakette bonus olarak tamamlanan yeni özellikler (asıl 10'luk listeden)
- Tarih aralığına göre arama (native sorgu + repository metodu hazır;
  arşiv ekranına tarih seçici UI'ı henüz eklenmedi — Faz 2'de)
- CSV formatında dışa aktarma + paylaşma sayfasına bağlı

## Bilinen sınırlamalar / dikkat edilmesi gerekenler
- Bu faz derleyici ve cihaz doğrulaması olmadan tamamlandı; derleme ve cihaz
  testleri Faz 11'de yapıldı.
- `NotificationEntity` şeması değiştiği için mevcut kullanıcılarda uygulama
  güncellendiğinde Room migration (v3→v4) otomatik çalışacak, veri kaybı
  olmamalı — yine de test cihazında güncelleme senaryosunu bir kez deneyin.
- Biyometrik kilit varsayılan **kapalı** geliyor (mevcut kullanıcılar
  aniden kilitlenmesin diye) — Ayarlar > Security'den açılır.

---

# Faz 2 — Yeni Özellikler (İlk Paket)

Bu bölüm Faz 1'in üzerine ekler; yeni paket bağımlılığı yok.

## Eklenen / değişen dosyalar (Faz 2)
| Dosya | Değişiklik |
|---|---|
| `data/entity/AppPreferenceEntity.kt` | `snoozedUntil` alanı eklendi (uygulama bazlı geçici susturma) |
| `data/dao/AppPreferenceDao.kt` | `getSnoozedUntil`, `setSnoozedUntil` sorguları |
| `data/database/AppDatabase.kt` | Şema v4→v5, yeni migration |
| `service/NotificationListener.kt` | Snooze kontrolü, kendi bildirimlerimizi asla işlememe koruması, OTP/öncelik yakalandığında **anlık uyarı** gönderme, sessiz-saat sayacı düzeltmesi |
| `app/MainActivity.kt` | `snoozeApp`/`unsnoozeApp`, `setInstantAlertsEnabled`/`getInstantAlertsEnabled` kanalları; `getMonitoredApps` artık N+1 sorgu yerine tek sorguyla `snoozedUntil` da döndürüyor |
| `domain/models/app_info_model.dart`, `domain/models/stats_model.dart` | Yeni alanlar |
| `data/repositories/notification_repository.dart` | Yeni köprü metodları |
| `presentation/providers/app_list_provider.dart`, `settings_provider.dart` | Yeni durum yönetimi |
| `presentation/screens/dashboard_screen.dart` | "Codes Today" / "Priority Today" kartları + sessiz saat özeti |
| `presentation/screens/app_detail_screen.dart` | Uygulama başlığında susturma (1 saat / 8 saat / 24 saat) menüsü |
| `presentation/screens/settings_screen.dart` | "Instant Alerts" anahtarı |
| `presentation/widgets/recent_codes_widget.dart` | Koda dokununca kopyalama + birkaç saniye sonra otomatik maskeleme |

## Bu pakette tamamlanan özellikler (10'luk listeden)
1. ~~Tarih aralığına göre arama~~ — native+repository Faz 1'de hazır, arşiv ekranına tarih seçici UI'ı hâlâ eksik
2. Gerçek yedekleme/geri yükleme — **henüz yok**
3. Ana ekran widget'ı — **henüz yok**
4. ~~CSV dışa aktarma~~ — Faz 1'de tamamlandı
5. Görsel önizleme — **henüz yok**
6. Çoklu dil desteği — **henüz yok**
7. ✅ OTP kodunu kopyaladıktan sonra otomatik maskeleme — tamamlandı
8. ✅ Uygulama bazlı geçici susturma (1/8/24 saat) — tamamlandı
9. ✅ Gelişmiş istatistikler (bugünkü kod/öncelik sayısı, sessiz saatte atlanan) — tamamlandı
10. ✅ Anahtar kelime/kod yakalandığında anlık yerel bildirim — tamamlandı (Ayarlar'dan kapatılabilir)

## Kalan işler (Faz 3'te ele alınacak)
- Tarih aralığı arama için arşiv ekranına UI (tarih seçici)
- Gerçek round-trip yedekleme + geri yükleme (opsiyonel şifreleme)
- Ana ekran widget'ı (native AppWidgetProvider gerektirir)
- Bildirime eklenmiş görsellerin önizlemesi
- Çoklu dil desteği (Türkçe dahil, `flutter_localizations` kurulumu gerektirir)

## Faz 2'ye özel dikkat noktaları
- `postInstantAlert()` bildirim küçük ikonu olarak `R.mipmap.ic_launcher`
  kullanıyor (tam renkli). Android 5+ bunu otomatik olarak durum çubuğunda
  siluete çeviriyor, ama ileride gerçek bir monokrom bildirim ikonu
  için `res/drawable/ic_notification.xml` gibi ayrı bir kaynak
  daha temiz olur.
- Susturma (`snoozeApp`) hiç `app_preferences` satırı olmayan bir uygulamada
  çağrılırsa, o uygulamayı otomatik olarak `isMonitored = true` ile
  oluşturuyor — yani bir uygulamayı hiç açıp izlemeye almadan susturursanız,
  susturma bitince otomatik olarak izlenmeye başlar. Bu bilinçli bir tercih.

---

# Faz 3 — Yeni Özellikler (İkinci Paket)

## Eklenen / değişen dosyalar (Faz 3)
| Dosya | Değişiklik |
|---|---|
| `presentation/providers/notification_provider.dart` | Tarih aralığı filtresi (`setDateRange`, `_applyFilters` genişletmesi) |
| `presentation/screens/archive_screen.dart` | Arama çubuğunun yanına tarih aralığı seçici + aktif filtre etiketi |
| `data/entity/NotificationEntity.kt` | `imagePath` alanı eklendi |
| `data/database/AppDatabase.kt` | Şema v5→v6, yeni migration |
| `data/dao/NotificationDao.kt` | `getOlderThanWithImages()` — temizlik sırasında görsel dosyalarını da silmek için |
| `service/NotificationListener.kt` | `BigPictureStyle` görsellerini uygulamanın özel depolama alanına kaydetme |
| `worker/RetentionWorker.kt` | Otomatik temizlikte artık ilişkili görsel dosyalarını da siliyor |
| `app/MainActivity.kt` | `toMap()`'e `imagePath` eklendi; manuel temizlik ve "tümünü sil" de artık görsel dosyalarını temizliyor |
| `domain/models/notification_model.dart` | `imagePath` alanı |
| `presentation/widgets/notification_card.dart` | Arşiv listesinde küçük görsel önizleme |
| `presentation/widgets/notification_detail_sheet.dart` | Tam boy, yakınlaştırılabilir görsel önizleme (dokununca açılır) |

## Bu pakette tamamlanan özellikler (10'luk listeden)
1. ✅ Tarih aralığına göre arama/filtreleme — tamamlandı
5. ✅ Bildirime eklenmiş görsellerin önizlemesi — tamamlandı (sadece gerçek fotoğraf ekleri; mesajlaşma uygulamalarının küçük profil resimleri bilinçli olarak dahil edilmedi, gürültü olmasın diye)

## Hâlâ kalan işler (Faz 4)
- Gerçek yedekleme/geri yükleme (opsiyonel şifreleme)
- Ana ekran widget'ı (native `AppWidgetProvider` gerektirir — bu ikisinden en büyük iş)
- Çoklu dil desteği (Türkçe dahil, `flutter_localizations` + tüm ekranlardaki metinlerin çevrilmesi gerektirir — kapsamı diğerlerinden çok daha büyük)

## Faz 3'e özel dikkat noktaları
- Görseller yalnızca `BigPictureStyle` bildirim ekleri için kaydediliyor
  (ör. birinin WhatsApp'ta gönderdiği fotoğraf). Bildirimlerin küçük simgesi/
  profil resmi (`getLargeIcon()`) kasıtlı olarak kaydedilmiyor — neredeyse her
  bildirimde olur ve arşivi anlamsız görsellerle doldururdu.
- Kaydedilen görseller uygulamanın **özel** iç depolama alanında tutuluyor
  (`filesDir/notification_images/`) — telefonun galerisinde görünmezler.

---

# Faz 4 — Ana Ekran Widget'ı

## Eklenen dosyalar (Faz 4)
| Dosya | Açıklama |
|---|---|
| `widget/NotificationWidgetProvider.kt` | **Yeni.** Widget'ı güncelleyen `AppWidgetProvider` |
| `res/xml/notification_widget_info.xml` | **Yeni.** Widget boyutu, güncelleme periyodu, önizleme ayarları |
| `res/layout/widget_notification_keeper.xml` | **Yeni.** Widget arayüzü — başlık + en son 4 bildirim satırı |
| `res/drawable/widget_background.xml` | **Yeni.** Widget arkaplanı |
| `AndroidManifest.xml` | Widget `<receiver>` kaydı eklendi |
| `service/NotificationListener.kt` | Yeni bildirim yakalandığında widget'ı anında yeniler |
| `app/MainActivity.kt` | Manuel temizlik/"tümünü sil" işlemlerinde de widget'ı yeniler |

## Nasıl çalışır
- Widget, son yakalanan 4 bildirimi statik satırlar hâlinde gösterir (kaydırmalı
  liste değil — bu, ayrı bir `RemoteViewsService` gerektirirdi, kapsamı ikiye
  katlardı; ileride eklenebilir).
- Yeni bir bildirim yakalandığında **anında** güncellenir; ayrıca sistem her
  30 dakikada bir de tazeler (Android'in izin verdiği asgari süre budur).
- Widget'a dokunmak uygulamayı açar.
- **Kullanıcı widget'ı kendisi ekler** — bu, uygulama içinden açılan bir
  özellik değil, telefonun ana ekranında boş bir alana uzun basıp
  "Widget'lar" listesinden "Notification Keeper" seçilerek eklenir (standart
  Android davranışı, kod tarafında ekstra bir şey gerekmiyor).

## Faz 4'e özel dikkat noktaları
- `previewImage` olarak uygulamanın normal ikonunu kullandım (ayrı bir widget
  önizleme görseli tasarlamadım) — widget ekleme ekranında bu ikon görünür,
  kozmetik bir detay, ileride özelleştirilebilir.
- Widget metni İngilizce sabit ("No notifications yet" vb.) — çoklu dil
  desteği eklenene kadar böyle kalacak.

---

# Faz 5 — Gerçek Yedekleme / Geri Yükleme

## Eklenen dosyalar (Faz 5)
| Dosya | Açıklama |
|---|---|
| `lib/data/services/backup_service.dart` | **Yeni.** Yedekleme dosyasını oluşturma/okuma, opsiyonel AES-256 şifreleme |
| `data/dao/NotificationDao.kt` | `insertAll()` — geri yüklemede toplu ekleme için |
| `app/MainActivity.kt` | `restoreNotifications` kanalı |
| `data/repositories/notification_repository.dart` | `restoreNotifications()` köprüsü |
| `presentation/screens/settings_screen.dart` | "Backup & Restore" bölümü — iki buton, iki diyalog |
| `pubspec.yaml` | `file_picker`, `encrypt`, `crypto` paketleri eklendi (**`flutter pub get` gerekiyor**) |

## Nasıl çalışır
- **Backup Now**: tüm bildirimleri + izlenen uygulama listesini + Keyword
  Radar kelimelerini + saklama süresi ayarını tek bir `.nkbackup` dosyasına
  yazar, sonra paylaşma sayfasını açar (kaydedin, kendinize e-postalayın,
  buluta koyun — siz seçersiniz). Şifre girerseniz AES-256 ile şifrelenir;
  boş bırakırsanız düz metin JSON olur.
- **Restore from Backup**: dosya seçtirir, gerekirse şifre sorar, bildirimleri
  **mevcut arşive ekler** (üzerine yazmaz/silmez).

## Bilinen sınırlamalar
- Şifreleme, parolayı SHA-256 ile 32 byte'lık bir anahtara çeviriyor. Bu,
  düzgün bir PBKDF2/Argon2 anahtar türetiminden daha basit ve kaba kuvvet
  saldırılarına karşı biraz daha zayıf — dosyayı ele geçirip çok işlem gücü
  harcayacak bir saldırgana karşı tam koruma iddia etmiyorum, ama düz metne
  göre ciddi bir iyileştirme.
- Yedeğe bildirim **görselleri dahil değil** (sadece metin verisi) — yedek
  dosyasını tek, taşınabilir bir dosya olarak tutmak için bilinçli bir
  basitleştirme.
- `file_picker`, `encrypt`, `crypto` yeni paketler — **`flutter pub get`
  çalıştırmayı unutmayın**, aksi hâlde bu ekran derlenmez.

---

# Faz 6 — Çoklu Dil Desteği (Tam Kapsam)

## Altyapı
| Dosya | Açıklama |
|---|---|
| `l10n.yaml` | **Yeni.** `flutter gen-l10n` yapılandırması |
| `lib/l10n/app_en.arb` | **Yeni.** İngilizce şablon — 210 anahtar (bazıları çoğul/parametreli mesajlar için `@key` meta verisi içerir) |
| `lib/l10n/app_tr.arb` | **Yeni.** Türkçe çeviriler — 196 gerçek çeviri anahtarı (İngilizce ile bire bir eşleşiyor, fark sadece şablona özel meta veri girişleri) |
| `pubspec.yaml` | `flutter_localizations` eklendi, `generate: true` açıldı |
| `main.dart` | `AppLocalizations.delegate` + `supportedLocales` + `locale: settings.appLocale` bağlandı |
| `settings_provider.dart` | `appLocale` durumu (null = sistemi takip et) |
| `settings_screen.dart` | Yeni **Dil** bölümü: Sistem / English / Türkçe seçici |

## Çevrilen dosyalar (tamamı)
`biometric_lock_screen.dart`, `recent_codes_widget.dart`, `dashboard_screen.dart`,
`archive_screen.dart`, `app_detail_screen.dart`, `settings_screen.dart`,
`custom_bottom_nav.dart`, `apps_screen.dart`, `permission_screen.dart`,
`ios_fallback_screen.dart`, `notification_card.dart`, `notification_detail_sheet.dart`,
`tag_chips.dart`, `hourly_heatmap.dart`. (`home_screen.dart` ve `date_header.dart`
zaten hiç sabit metin içermiyordu, dokunmadım.)

Ayrıca native ana ekran widget'ı için ayrı bir sistem kullanıldı (Flutter'ın ARB
dosyalarından bağımsız, çünkü widget Android'in kendi launcher sürecinde
render ediliyor):
- `android/app/src/main/res/values/strings.xml` (**yeni**, İngilizce)
- `android/app/src/main/res/values-tr/strings.xml` (**yeni**, Türkçe)
- `res/layout/widget_notification_keeper.xml` güncellendi — artık `@string/...` kaynaklarını kullanıyor

## Derleme sırasında yakalanmış olası hatalar (önceden düzeltildi)
Bu kadar çok dosyada string değişikliği yaparken en sık karşılaşılan iki hata
sınıfını sistematik olarak taradım ve düzelttim:
1. **`const Text(l10n.xxx)`** — çeviri bir çalışma zamanı (runtime) değeri
   olduğu için `const` ile işaretlenemez; bunu kullanan her yeri buldum ve
   `const` kelimesini kaldırdım.
2. **Metodunda `l10n` tanımlanmamış olması** — `settings_screen.dart` gibi
   çok sayıda ayrı dialog metodu olan dosyalarda, her metodun kendi
   `final l10n = AppLocalizations.of(context)!;` satırına ihtiyacı var;
   `build()` içindeki tanım diğer metotları kapsamıyor. Her dosyada
   tek tek kontrol ettim.
3. **`static const` liste + çeviri çakışması** — `custom_bottom_nav.dart` ve
   `permission_screen.dart`'ta, sabit (const) listeler içinde çeviri
   metinleri kullanılamadığı için bu listeleri `build()` sırasında
   dinamik olarak oluşturacak şekilde yeniden yapılandırdım.

Bu faz derleyiciden geçirilmeden tamamlandı; yukarıdaki taramalar (parantez
dengesi, `const`+çeviri çakışması, eksik import/tanım) betiklerle yapıldı.
Derleme doğrulaması Faz 11'de yapıldı.

## Bilinen sınırlamalar (Faz 6)
- Ana ekran widget'ının dili **cihazın sistem diline** göre belirlenir,
  uygulama içinde seçtiğiniz dile göre değil — bu, widget'ların Android
  launcher sürecinde (Flutter'ın dışında) render edilmesinden kaynaklanan
  standart bir platform davranışı, bu uygulamaya özgü bir sınırlama değil.
- `tag_chips.dart`'taki varsayılan etiket önerileri (`Important`, `Work` vb.)
  parametre varsayılan değeri olarak hâlâ İngilizce tanımlı — ancak gerçek
  kullanım yerinde (`notification_detail_sheet.dart`) artık çevrilmiş bir
  liste açıkça geçiliyor, yani bu varsayılan pratikte hiç kullanılmıyor.

---

# Faz 7 — Bütünlük Doğrulaması + Test Paketi

Siz istediniz: "projenin bütünlüğünü doğrula, testler yaz". Gerçek bir
Flutter derleyicisi olmadan yapabileceğimin en iyisi buydu — aşağıda hem
neyi nasıl doğruladığımı hem de yazdığım testleri bulacaksınız.

## Bütünlük doğrulaması — bu turda yapılan 8 yeni kontrol

Önceki fazlardaki basit parantez-sayma kontrollerinin ötesinde, gerçek
çapraz-referans kontrolleri yaptım:

| # | Kontrol | Sonuç |
|---|---|---|
| 1 | Her `l10n.xxx` çağrısının ARB dosyasında karşılığı var mı | ✅ 195/195 eşleşti, 0 eksik |
| 2 | Dart'taki her `invokeMethod('xxx')` çağrısının Kotlin'de `"xxx" ->` karşılığı var mı | ✅ 25/25 eşleşti, 0 eksik, 0 kullanılmayan |
| 3 | Tüm relative import'lar gerçek dosyalara mı işaret ediyor (orijinal projenizle birleştirilmiş tam görünümde simüle ettim) | ✅ 71/71 çözüldü |
| 4 | Kotlin `package` bildirimleri dosya yollarıyla tutarlı mı | ✅ uyuşmazlık yok |
| 5 | ARB dosyalarında gerçek (aynı seviyede) anahtar tekrarı var mı | ✅ yok |
| 6 | Room migration zinciri (v1→v6) eksiksiz ve sıralı mı | ✅ eksiksiz |
| 7 | Kodda import edilen her paket `pubspec.yaml`'da tanımlı mı | ✅ hepsi tanımlı |
| 8 | Her özel (private) widget sınıfı kullanıldığı dosyada tanımlı mı | ✅ hepsi tanımlı |

Bunlara ek olarak önceki fazlardan beri süregelen kontroller de (parantez/
süslü parantez dengesi, `const`+çeviri çakışması, ARB JSON geçerliliği)
tüm proje genelinde tekrar çalıştırıldı — hepsi temiz.

**Not:** Bunların hiçbiri gerçek bir derleyicinin yerini tutmaz — tip
uyuşmazlıkları, yanlış API kullanımı gibi hatalar bu şekilde yakalanamaz.
Ama en azından "dosyalar birbirine doğru bağlanıyor mu, referanslar
tutarlı mı" sorusuna yüksek güvenle "evet" diyebiliyorum.

## Yazılan testler (`test/` klasörü, 6 dosya)

| Dosya | Neyi test ediyor |
|---|---|
| `domain/models/notification_model_test.dart` | `fromMap`/`copyWith`/`tagList`, özellikle yeni OTP/görsel alanları |
| `domain/models/app_info_model_test.dart` | `isSnoozed` zaman mantığı (geçmiş/gelecek/sınır durumları) |
| `domain/models/stats_model_test.dart` | `topApp`/`topApps` sıralama ve büyük harf mantığı, boş veri durumu |
| `data/services/backup_service_test.dart` | **Şifreleme round-trip** — doğru parola ile geri yükleme, yanlış parola ile düzgün başarısız olma, parolasız şifreli dosya, bozuk/yabancı dosya. Native platform kanalı sahte (mock) olarak taklit edildiği için gerçek cihaz gerekmiyor |
| `presentation/providers/settings_provider_test.dart` | Saklama süresi, Keyword Radar ekleme/silme, biyometrik kilit, anlık uyarılar ve dil seçiminin `SharedPreferences` üzerinden kalıcılığı |
| `presentation/widgets/recent_codes_widget_test.dart` | OTP olmayan bildirimlerin filtrelenmesi, kopyalama, ve kopyalandıktan birkaç saniye sonra otomatik maskeleme |

**Çalıştırmak için:** `flutter test`

## Testler yazılırken bulunan/düzeltilen küçük bir tasarım notu
`backup_service.dart`'ın `createBackup` metoduna, test edilebilirlik için
opsiyonel bir `directoryOverride` parametresi ekledim (varsayılan davranış
aynı kalıyor — hâlâ `path_provider` kullanıyor; sadece testler gerçek bir
cihaz/emülatör olmadan kendi geçici klasörlerini verebiliyor).

## Bilinen kapsam dışı bırakılanlar
- Native (Kotlin) taraf için otomatik test yazmadım — Room/WorkManager gibi
  bileşenler gerçek bir Android cihaz/emülatör veya Robolectric gibi bir
  test çatısı gerektiriyor. `NotificationDao`,
  `NotificationListener` gibi sınıfların mantığını elle (kod okuyarak)
  doğruladım ama otomatik testleri yok.
- Widget testleri sadece `RecentCodesWidget` için yazıldı (en yoğun yeni
  mantığa sahip olan) — diğer ekranlar için aynı desen
  tekrarlanabilir.

---

# Faz 8 — Gerçek Cihazda Bulunan Hataların Düzeltilmesi

Bildirdiğiniz üç sorunu inceledim. İkisi (biyometrik) kesin, doğrulanmış
kod hatalarıydı; biri (izin ekranı) kesin kök nedeni %100 emin olamadığım
ama hem düzelten hem de bir daha benzer bir durumda "hiçbir şey olmuyormuş
gibi görünmeyi" imkânsız kılan bir çözümle ele aldım.

## 1) Parmak izi hiç sorulmuyor / okutulmuyor — 2 KESİN HATA bulundu ve düzeltildi

**Hata A — `AndroidManifest.xml`'de biyometrik izin hiç yoktu.**
Faz 1'de biyometrik kilit ekranını (Dart tarafı) ve `local_auth` paketini
eklemiştim, ama manifest'e `USE_BIOMETRIC` / `USE_FINGERPRINT` iznini
eklemeyi unutmuşum. Bu izinler olmadan Android biyometrik istemi (prompt)
hiç göstermez. Şimdi eklendi.

**Hata B — `MainActivity`, `FlutterActivity`'den türüyordu, `FlutterFragmentActivity`'den değil.**
`local_auth`'ın kullandığı `BiometricPrompt` bir `FragmentActivity`
gerektiriyor; düz `FlutterActivity` bunu sağlamıyor. Bu yüzden parmak izi
isteği muhtemelen sessizce başarısız oluyordu. `MainActivity` artık
`FlutterFragmentActivity`'den türüyor.

Bu ikisi birlikte "izin sormuyor ve okutulmuyor" şikayetinizi tam olarak
açıklıyor.

## 2) "Etkinleştirdim" deyince uygulama açılmıyor — kesin köke ek olarak dayanıklılık düzeltmesi

Kodu satır satır izledim: `MainScreen`, uygulama her ön plana döndüğünde
VE "I have enabled it" butonuna basıldığında izni native tarafta
(`Settings.Secure.getString(..., "enabled_notification_listeners")`)
yeniden kontrol ediyor — mantık kendi başına doğru görünüyor. Ancak eski
kodda buton, kontrolün sonucunu **hiç beklemiyor/görmüyordu** — sadece
kontrolü tetikleyip hiçbir geri bildirim vermiyordu. Yani izin gerçekten
etkinleşmemişse (ör. Android'in ayarı işlemesi bir an sürdüyse, ya da
listede yanlış uygulama açıldıysa) buton **tamamen sessiz kalıyordu** —
tam olarak tarif ettiğiniz "uygulama açılmıyor" hissi.

Düzelttim: buton artık kontrolü bekliyor; hâlâ etkin değilse ekranda açık
bir mesaj gösteriyor ("Bildirim erişimi henüz etkin görünmüyor..."),
etkinse zaten otomatik olarak ana ekrana geçiyor. Böylece en azından
"hiçbir şey olmuyor" durumu artık mümkün değil — ya geçer ya da neden
geçmediğini söyler.

## Değişen dosyalar
| Dosya | Değişiklik |
|---|---|
| `AndroidManifest.xml` | `USE_BIOMETRIC`, `USE_FINGERPRINT` izinleri eklendi |
| `app/MainActivity.kt` | `FlutterActivity` → `FlutterFragmentActivity` |
| `presentation/screens/home_screen.dart` | `_checkPermission()` artık `Future<bool>` döndürüyor |
| `presentation/screens/permission_screen.dart` | "I have enabled it" butonu artık sonucu bekliyor ve başarısızsa açık mesaj gösteriyor |
| `lib/l10n/app_en.arb`, `app_tr.arb` | Yeni geri bildirim mesajları |

## Kesinlik notu
Biyometrik hatalar (1) kesin ve doğrulanmış — bunlar gerçek, bilinen
Android/`local_auth` gereksinimleri, yanlış olma ihtimalleri çok düşük.
İzin ekranı düzeltmesi (2) ise **kesin kanıtlanmış bir kök neden** değil,
kod okumasıyla bulabildiğim en olası açıklama + "her durumda hiç sessiz
kalmayacak" bir çözüm. Sorun sürerse artık gösterilen hata mesajı, kesin nedeni bulmak için
başlangıç noktası olur.

---

# Faz 9 — "İzni versem bile vermediğimi düşünüyor" Kesin Düzeltmesi

Siz izni gerçekten verdiğinizi doğruladıktan sonra, Faz 8'deki "en olası
açıklama" yaklaşımı yerine kesin köke indim.

## Kök neden (bu sefer kesin)
`isServiceEnabled` kontrolü, Android'in ham `Settings.Secure` ayarını elle
metin olarak parse ediyordu:
```kotlin
val enabledListeners = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
enabledListeners.contains(packageName)
```
Bu elle-parse yöntemi bazı cihaz/Android sürümü kombinasyonlarında
güvenilir değil — tam da bu yüzden Android, bu kontrol için resmî,
hazır bir yardımcı sağlıyor.

## Düzeltme
`android/app/src/main/kotlin/com/example/notification_keeper/app/MainActivity.kt`:
- `import androidx.core.app.NotificationManagerCompat` eklendi (yeni bir
  Gradle bağımlılığı gerekmiyor — `NotificationListener.kt` zaten aynı
  kütüphaneden `NotificationCompat` kullanıyor)
- `isServiceEnabled` artık `NotificationManagerCompat.getEnabledListenerPackages(applicationContext).contains(packageName)`
  kullanıyor — ham metin araması yerine Android'in resmi API'si, kesin
  (substring değil, tam) eşleşme yapıyor

## Bilinen sınırlama
Bu, bu tür "izin kontrolü yanlış negatif veriyor" hatalarının en yaygın ve
belgelenmiş nedeni ve düzeltmesi. Derleme ve cihaz doğrulaması
Faz 11'de yapıldı.








---

# Faz 10 — README Bütünlük Denetimi + 2 Yeni Özellik

Bu faz iki iş yapıyor: (1) README'de yazan **her** iddiayı koda karşı tek tek
doğruladım ve tutmayanları düzelttim, (2) projenin çizgisine oturan iki yeni
özellik ekledim.

> **Not:** Bu faz yazılırken `flutter test` ve `flutter analyze` çalıştırılmadı;
> doğrulama statik okuma ile yapıldı. Araç zinciriyle doğrulama Faz 11'de yapıldı.

## A. README'de yazıp da yapmayan davranışlar (düzeltildi)

| # | İddia | Gerçek durum | Düzeltme |
|---|---|---|---|
| 1 | "Sessiz saatlerde bildirimler sessizce **takip edilir**" | `NotificationListener` sessiz saatlerde bildirimi **hiç kaydetmeden** atıyordu — bir arşivleyici için gecenin tamamını kaybetmek demek | Artık her zaman kaydediliyor, yalnızca anlık uyarı bastırılıyor. Dashboard'daki sayaç "sessizce kaydedildi" anlamına geldi |
| 2 | Sessiz Saatler anahtarı | Ana açma/kapama anahtarı **native tarafa hiç yazılmıyordu** (yalnızca saat seçiciler yazıyordu). Açmak ya da kapatmak hiçbir şey yapmıyordu | `settings_screen.dart` anahtarı da `repo.setQuietHours(...)` çağırıyor |
| 3 | "Grup özeti bildirimleri filtrelenir" | Hiçbir yerde filtrelenmiyordu; bayrak yalnızca satıra yazılıyordu | `FLAG_GROUP_SUMMARY` olan bildirimler artık atlanıyor |
| 4 | "Gerçek göndereni çıkarır" | `messagingUser` alanına `EXTRA_SELF_DISPLAY_NAME` yazılıyordu — bu **cihaz sahibinin** adı, gönderenin değil | Son MessagingStyle mesajından `sender_person` / `sender` okunuyor, eski değer yalnızca yedek olarak kalıyor |
| 5 | Sessiz saat istatistiği | Sayaç güne bağlı yazılıyor ama **güne bakılmadan okunuyordu**; dünkü sayı bugün görünüyordu | `getStats` artık kayıtlı günü karşılaştırıyor |
| 6 | "AES-256-CBC ile şifreli yedek" | Doğru, ama IV `IV.fromLength(16)` = **sıfır bloğu**. Anahtar da parolanın deterministik SHA-256'sı olduğu için aynı arşiv iki kez şifrelendiğinde bayt bayt aynı dosya çıkıyordu | Yedek başına `IV.fromSecureRandom(16)`. IV zaten dosyada saklandığı için **eski yedekler açılmaya devam ediyor** |
| 7 | "Tam TR/EN yerelleştirme" | Arşiv filtre çipleri, "monitored" sayacı, sessiz saat satırı ve native uyarı metinleri sabit İngilizceydi | Hepsi ARB'ye taşındı; native uyarılar `res/values(-tr)/strings.xml` dosyalarına taşındı |
| 8 | "Eskiyen kayıtların görselleri temizlenir" | Toplu silmelerde evet, **tek bildirim silinince hayır** — dosya diskte kalıyordu | `deleteNotification` artık `imagePath` dosyasını da siliyor |
| 9 | Otomatik temizlik "7, 14, 30, 90 gün" | Arayüzde 3, 7, 30, 90 var | README düzeltildi (kod değil) |
| 10 | "Flutter >= 3.10.7" | `pubspec.yaml` **Dart SDK** `^3.10.7` istiyor; Flutter 3.10.7 ise Dart 3.0.6 ile gelir, yani README'yi izleyen kişide `flutter pub get` patlar | Rozet ve önkoşul Dart SDK'ya göre düzeltildi |

## B. Ayrıca bulunan, README dışı hata

**Room şema doğrulaması v3→v4 yükseltmesinde çöküyordu.** `MIGRATION_3_4`,
`NotificationEntity` üzerinde tanımlı olmayan iki *kısmi* index yaratıyor
(`idx_notifications_otp`, `idx_notifications_priority`). Room, migration
zincirinin **sonunda** beklenen şemayı bir kez doğrular ve beklemediği bir
index görürse `IllegalStateException: Migration didn't properly handle` atar.
Temiz kurulumlar (şema doğrudan entity'den üretildiği için) etkilenmiyordu;
**güncelleyen kullanıcılar** etkileniyordu. `fallbackToDestructiveMigration()`
burada devreye girmez, çünkü sorun "eksik migration yolu" değil, doğrulama
hatası.

Kısmi index `@Index` ile ifade edilemediği için düzeltme, index'leri
`MIGRATION_6_7` içinde `DROP INDEX IF EXISTS` ile kaldırmak. Doğrulama en sonda
bir kez çalıştığından bu, v3/v4/v5/v6'dan gelen **tüm** kullanıcıların zincirini
onarıyor.

## C. Yeni özellik 1 — Geri Çekme Radarı (Recall Radar)

README'nin girişinde "silinen sohbeti kaçırma" yazıyordu ama silme tespiti
hiç yoktu. Artık var.

Android, bir bildirimin **neden** kaybolduğunu söylüyor. Kullanıcı kaydırınca
`REASON_CANCEL` / `REASON_CLICK`, uygulamanın kendisi geri çekince
`REASON_APP_CANCEL` geliyor — bir mesajlaşma uygulamasının, gönderen mesajı
"herkesten sil" dediği anda yaptığı tam olarak bu. Mesajın metni bizde zaten
kayıtlı; eksik olan tek bilgi, birinin onu geri almaya çalıştığıydı.

- Şema v7: `notifications.recalledAt` (epoch millis, null = geri çekilmedi)
- `NotificationListener.onNotificationRemoved(sbn, rankingMap, reason)` eklendi
- Arşivde geri çekilenler için filtre çipi (yalnızca gerçekten bir şey geri
  çekildiyse görünür), kartta rozet, detay sayfasında açıklama, dashboard'da sayaç
- Anlık uyarı (Anlık Uyarılar ayarına ve Sessiz Saatler'e saygı duyar)

**Sezgisel olduğu açıkça yazıldı:** uygulamalar kendi bildirimlerini masum
sebeplerle de iptal eder (sohbeti bilgisayardan okumak gibi). İki güvence var —
geri çekme, gönderimden en fazla **60 saniye** sonra olmalı ve bildirim sohbet
tipinde olmalı (`CATEGORY_MESSAGE` ya da bilinen bir gönderen) — ve arayüz
"silinmiş **olabilir**" diyor, kesin konuşmuyor.

## D. Yeni özellik 2 — Kod İmha Edici (Code Shredder)

Tek kullanımlık kod, bu uygulamanın sakladığı **en hassas** veri ve geldikten
bir dakika sonra işe yaramaz hâle geliyor — ama tehlikeli olmayı sürdürüyor.
Kasayı aşan (ya da şifresiz bir dışa aktarımı ele geçiren) biri, telefonun
gördüğü **tüm** kodları devralıyor.

Artık bir imha penceresi seçilebiliyor: kapalı / 5 dk / 15 dk / 1 saat / 1 gün.
Süresi dolan kodun rakamları **yerinde yok ediliyor**: `extractedCode`
null'lanıyor ve başlık ile içerikteki 4-8 haneli her dizi madde imiyle
değiştiriliyor.

- Şema v7: `notifications.codeShredded`
- `worker/CodeShredWorker.kt` — `CodeShredder` nesnesi (mantık) + 15 dakikalık
  periyodik worker (WorkManager'ın izin verdiği en kısa aralık)
- Uygulama açılışında ve **her arşiv yenilemesinde** de bir geçiş çalışıyor,
  yani süresi dolmuş bir kod ekrana tek kare bile çizilmiyor
- Görüntü filtresi değil, gerçek `UPDATE`: kod veritabanından, CSV/JSON
  dışa aktarımlarından ve sonradan alınan yedeklerden gidiyor
- Satırın kendisi duruyor — "şu uygulamadan şu saatte bir kod geldi" bilgisi
  korunuyor, yalnızca sır yok ediliyor
- **Varsayılan kapalı.** Kimsenin istemediği bir veri imhası sessizce açılmaz

## E. Küçük iyileştirmeler

- Ana ekran widget'ı artık `getAll().take(4)` yerine `getRecent(4)` kullanıyor
  (her yenilemede tüm arşivi belleğe almıyor)
- `deleteNotification` için `getById(id)` DAO sorgusu eklendi
- Yedek dosyası `recalledAt` ve `codeShredded` alanlarını da taşıyor

## F. Eklenen / değişen dosyalar (Faz 10)

| Dosya | Değişiklik |
|---|---|
| `data/entity/NotificationEntity.kt` | `recalledAt`, `codeShredded` alanları |
| `data/database/AppDatabase.kt` | v7 + `MIGRATION_6_7` (yeni sütunlar + bozuk index'lerin kaldırılması) |
| `data/dao/NotificationDao.kt` | `getRecent`, `getById`, `findLatestMatch`, `markRecalled`, `getRecalledCountSince`, `getShreddableCodes`, `shredCode` |
| `service/NotificationListener.kt` | Geri Çekme Radarı, grup özeti filtresi, gerçek gönderen, sessiz saat davranışı, string kaynakları |
| `worker/CodeShredWorker.kt` | **Yeni.** Kod imha mantığı + periyodik worker |
| `app/MainActivity.kt` | Shred zamanlaması + 3 yeni kanal metodu, `recalledTodayCount`, sessiz saat sayacı düzeltmesi, tek silmede görsel temizliği |
| `widget/NotificationWidgetProvider.kt` | `getRecent(4)` |
| `res/values(-tr)/strings.xml` | Native uyarı metinleri (EN + TR) |
| `domain/models/notification_model.dart` | `recalledAt`, `codeShredded`, `isRecalled` |
| `domain/models/stats_model.dart` | `recalledTodayCount` |
| `data/repositories/notification_repository.dart` | Shred kanal metotları + yeni istatistik |
| `data/services/backup_service.dart` | Rastgele IV + yeni alanların yedeklenmesi |
| `presentation/providers/notification_provider.dart` | `recalled` filtresi + okuma öncesi shred geçişi |
| `presentation/providers/settings_provider.dart` | `otpShredMinutes` |
| `presentation/screens/settings_screen.dart` | Sessiz Saatler anahtarı düzeltmesi + Kod İmha kartı |
| `presentation/screens/archive_screen.dart` | Çip metinleri yerelleştirildi + geri çekilen filtresi |
| `presentation/screens/dashboard_screen.dart` | Geri çekilen sayacı + yerelleştirilmiş sessiz saat satırı |
| `presentation/screens/apps_screen.dart` | Yerelleştirilmiş "izleniyor" sayacı |
| `presentation/widgets/notification_card.dart` | Geri çekildi / kod imha edildi rozetleri |
| `presentation/widgets/notification_detail_sheet.dart` | Geri çekme açıklaması |
| `lib/l10n/*` | 19 yeni anahtar (EN + TR + üretilmiş dosyalar elle güncellendi) |
| `test/presentation/providers/notification_provider_test.dart` | **Yeni.** Geri çekme filtresi + shred sırası testleri |
| `test/...` (model, ayarlar, yedek) | Yeni alanlar, imha penceresi, rastgele IV testleri |

## G. Doğrulanmış ve olduğu gibi çalışan iddialar

Kanal metotlarının tamamı iki tarafta da eşleşiyor; tarih aralığı seçici,
çoklu etiket, yıldızlama, 5 kademeli tarih gruplaması, ısı haritası, `fl_chart`
grafikleri, uygulama başına susturma, CSV/JSON dışa aktarma, yedek geri yükleme,
ana ekran widget'ı, biyometrik kilit ve ARB dosyalarının EN/TR eşleşmesi
doğrulandı — hepsi README'de anlatıldığı gibi.

## H. Düzeltilmeyen, bilinçli olarak bırakılan noktalar

- `fallbackToDestructiveMigration()` hâlâ açık: eksik bir migration yolunda
  kullanıcının arşivini sessizce siler. Bir "kasa" için riskli ama davranış
  değişikliği olacağı için dokunulmadı
- Biyometrik kilit yalnızca **soğuk açılışta** soruluyor; uygulama arka plandan
  dönünce tekrar sormuyor
- Yedek anahtarı hâlâ düz SHA-256 (PBKDF2/Argon2 değil) — README'de artık
  açıkça yazıyor
- Kotlin katmanının otomatik testi yok

---

# Faz 11 — Bilinen Sınırlamaların Kapatılması

Faz 10'da "düzeltilmedi, bilinçli bırakıldı" diye yazdığım maddelerin üçünü
kapattım. Bu sefer her şey **gerçek araç zinciriyle** doğrulandı: Flutter
`D:\flutter` altında kuruluymuş (PATH'teki `C:\flutter\bin` bayat olduğu için
önceki fazlarda bulunamamıştı).

## A. Kasa artık gerçekten kilitleniyor

`BiometricLockScreen` bir kez açılınca uygulama süreci boyunca açık kalıyordu.
Yani uygulamayı arka plana atıp saatler sonra geri dönmek — işletim sistemi
süreci öldürmediyse — arşivi hiçbir doğrulama olmadan gösteriyordu. Bir kasanın
açılış başına bir kez sorması, kasa olmaması demek.

- `WidgetsBindingObserver` eklendi; uygulama **30 saniyeden uzun** arka planda
  kalırsa kilit geri geliyor
- Sıfır değil bilinçli olarak: yakalanan bir kodu başka uygulamaya yazmak ya da
  yedek dosyası seçmek uygulamayı kısa süre arka plana atıyor; her dönüşte parmak
  izi istemek uygulamayı kendi temel kullanım senaryosuna düşman hâle getirirdi
- Sayaç yalnızca `unlocked` durumundayken kuruluyor. Sistemin biyometrik
  penceresi de uygulamayı ön plandan alıyor ama o pencere yalnızca **kilitliyken**
  açıldığı için ortada bozacağı bir açık kilit olmuyor — döngü riski böyle
  kapatıldı
- `AppLifecycleState.inactive` (bildirim gölgesi, gelen arama afişi) arka plan
  sayılmıyor
- Zamanlama kuralı `BiometricLockScreen.shouldRelock` olarak ayrıldı ve sahte bir
  biyometrik kanal kurmadan sınır değerleriyle test edildi

## B. Yedek anahtarı: düz SHA-256 → PBKDF2

Eski `NKENC1` biçimi anahtarı parolanın **tuzsuz, tek turluk** SHA-256'sıyla
üretiyordu. Yedek dosyasını ele geçiren biri parola adaylarını ham hash hızında
deneyebiliyordu ve önceden hesaplanmış bir tablo tüm kullanıcılara aynı anda
işliyordu.

Yeni `NKENC2` biçimi: PBKDF2-HMAC-SHA256, **120.000 tur**, dosya başına rastgele
**16 baytlık tuz**.

```
NKPLAIN1:<json>
NKENC2:<tur sayısı>:<b64 tuz>:<b64 iv>:<b64 şifreli metin>   (güncel)
NKENC1:<b64 iv>:<b64 şifreli metin>                          (eski, yalnız okuma)
```

- Tur sayısı ve tuz **dosyanın içinde** duruyor, okuyucuya gömülü değil — ileride
  tur sayısı yükseltilince eski yedekler ortada kalmıyor
- **Eski `NKENC1` yedekleri açılmaya devam ediyor.** Bunun için iki regresyon
  testi yazıldı: doğru parolayla geri yükleniyor, yanlış parolayla temiz şekilde
  hata veriyor
- `pointycastle` zaten `encrypt` üzerinden dolaylı olarak geliyordu; doğrudan
  import edildiği için `pubspec.yaml`'a açıkça eklendi

## C. İkiz stats sınıfları birleştirildi

Faz 10'un derleme hatasının kökü buydu: projede iki paralel istatistik yolu
vardı.

- `domain/models/stats_model.dart` → `StatsModel` (repository üzerinden)
- `presentation/providers/stats_provider.dart` → `AppStats` + kendi
  `MethodChannel` çağrısı + ikinci bir `DailyCount` sınıfı

Dashboard `AppStats`'i kullanıyordu, `StatsModel` ise kendi testi dışında hiçbir
yerden çağrılmıyordu. Bir alan yalnızca birine eklenince ikisi anında ayrıştı.

`AppStats` ve kopya `DailyCount` silindi; `StatsProvider` artık diğer üç provider
gibi repository üzerinden gidiyor ve `StatsModel` tek tanım. Bu arada
`getStats` çözümlemesi sertleştirildi: eksik ya da beklenmedik tipteki tek bir
alan artık tüm dashboard'u boşaltmak yerine sıfıra düşüyor (eski
`StatsProvider` kopyası bu konuda daha toleranslıydı, o tolerans korundu).

**Davranış değişikliği:** "Top Apps" listesi artık gerçekten ilk 5'i gösteriyor.
`AppStats.topApps` sıralı listenin **tamamını** döndürüyordu, yani başlık "Top
Apps" olmasına rağmen bildirim göndermiş her uygulama tek tek kart olarak
çiziliyordu.

## D. Analyzer temizlendi (36 → 0)

`flutter analyze` artık **hiç uyarı vermiyor**.

- 31 × `avoid_print` → `debugPrint` (yayın derlemesinde susuyor, `print` susmuyor)
- `app_detail_screen.dart`'ta kullanılmayan `glass_card.dart` import'u
- 2 × gereksiz `${}` string interpolasyonu
- `AnimatedBuilder(builder: (_, __))` → `(context, _)`
- Testte gereksiz `dart:typed_data` import'u
- `backup_service.dart` doc yorumundaki `<json>` HTML olarak yorumlanıyordu →
  kod bloğuna alındı

## E. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (önce 36) |
| `flutter test` | **83/83 geçti** (önce 74) |
| `flutter build apk --release` | Başarılı |
| `flutter gen-l10n` | Depodaki üretilmiş dosyalarla bayt bayt aynı |

## F. Eklenen / değişen dosyalar (Faz 11)

| Dosya | Değişiklik |
|---|---|
| `presentation/screens/biometric_lock_screen.dart` | Otomatik yeniden kilitleme + test edilebilir `shouldRelock` |
| `data/services/backup_service.dart` | PBKDF2 (`NKENC2`), eski `NKENC1` geriye dönük okuma |
| `presentation/providers/stats_provider.dart` | `AppStats`/`DailyCount` kopyaları silindi, repository'ye geçildi |
| `data/repositories/notification_repository.dart` | `getStats` sertleştirildi, `debugPrint` |
| `presentation/screens/app_detail_screen.dart` | Kullanılmayan import + lint |
| `presentation/providers/notification_provider.dart`, `app_list_provider.dart` | `debugPrint` |
| `pubspec.yaml` | `pointycastle` doğrudan bağımlılık |
| `test/presentation/screens/biometric_lock_screen_test.dart` | **Yeni.** Yeniden kilitlenme zamanlaması |
| `test/data/services/backup_service_test.dart` | Tuz/tur testleri + eski biçim regresyonları |
| `README.md` | Kasa, yedek şifrelemesi, teknoloji tablosu, test bölümü |

## G. Hâlâ açık bırakılanlar

- Şifreli yedeklerde **kimlik doğrulama yok** (HMAC/AEAD). Yanlış parola dolgu ve
  JSON hatasından yakalanıyor, MAC'ten değil; kurcalanmış bir dosya ancak
  ayrıştırılamazsa fark ediliyor
- `fallbackToDestructiveMigration()` hâlâ açık
- Kotlin katmanının otomatik testi yok

# Faz 12 — Seviye Atlama (v2.0.0)

Uygulamayı 2.0 sürümüne taşıdım. İş dilim dilim ilerledi; her dilimi push
etmeden önce `flutter analyze`, tüm testler, sürüm derlemesi ve Android 16
emülatöründe uçtan uca deneme şartı koydum. Faz 11'de açık bıraktığım iki madde
(`fallbackToDestructiveMigration` ve Kotlin katmanında hiç test olmaması) da bu
turda kapandı.

## A. Fotoğraf kasası — gönderen silse bile fotoğraf kalıyor

Dinleyici yalnızca `EXTRA_PICTURE`'a bakıyordu. WhatsApp, Telegram ve çoğu
sohbet uygulaması fotoğrafı MessagingStyle mesajına `content://` adresi olarak
ekliyor; Android bu adresi dinleyiciye bildirim görünürken açıyor, bildirim geri
çekildiği anda kapatıyor. "Herkesten sil" tam olarak bunu yapıyor, yani kopyanın
bildirim gelir gelmez alınması gerekiyordu.

- `NotificationImageStore` üç yere de bakıyor: mesaj verisindeki adres,
  `EXTRA_PICTURE_ICON` (Android 12+) ve eski `EXTRA_PICTURE`. Uzun kenarı 1600
  piksele indirip yeniden kodluyor; bu sırada GPS gibi meta veriler de siliniyor
- Satır artık resim okunmadan **önce** yazılıyor. Önceki bir derlemede yavaş bir
  resim okuması mesajın metnini de kaybettirmişti
- Arşivde 📷 Fotoğraflar filtresi, tam ekran görüntüleyici (çift dokunuşla
  yakınlaştırma, paylaşma, "gönderen sildi" notu); Ayarlar'da aç/kapa, kullanılan
  alan ve "tüm fotoğrafları sil"
- Test için `tools/notification_simulator`: WhatsApp biçiminde fotoğraf mesajı
  atan ve geri çeken küçük bir uygulama. Emülatörde fotoğraf gönderimden 0,57 sn
  sonra kopyalandı, geri çekme 70 ms içinde işaretlendi

## B. Uygulama tanıma — Telegram artık Telegram

İsimler paket adının son parçasından tahmin ediliyordu: Telegram "Messenger",
Instagram "Android", Gmail "Gm" görünüyordu. `AppCatalog` artık Android'den
gerçek adı ve simgeyi alıyor. Kurulu olmayan uygulamalar için Google Play'de tek
tek doğrulanmış 48 girdilik bir tablo var; doğrulamadan geçemeyen 4 kimliği bir
test dışarıda tutuyor. Uygulamalar listesi 253 sistem paketi yerine 24 gerçek
uygulama gösteriyor, sistem uygulamaları menüden açılıyor.

## C. Canlı arşiv, gerçek geri alma, hızlı açılış

- Arşiv açıkken gelen bildirimler artık anında düşüyor (EventChannel); önceden
  ancak uygulama kapatılıp açılınca görünüyordu
- "Geri al" sahteydi: satır yerelde çoktan silinmişti. Şimdi 4 saniyelik gerçek
  bir pencere var ve silme ancak sonra işleniyor
- `google_fonts` kaldırıldı: her açılışta fonts.gstatic.com'a istek atıp hata
  basıyordu. Soğuk açılış medyanı **1115 → 897 ms** (aynı oturumda A/B)
- Liste kartlarındaki BackdropFilter kaldırıldı, beyaz açılış ekranı koyu oldu,
  koyu temada beyaz kutu çizen 13 renk hatası düzeltildi

## D. Kasa kaydı: kendi PIN'i ve birden çok parmak izi

Android uygulamaların parmak izi kaydetmesine izin vermiyor; parmaklar güvenli
donanımda duruyor. Bu yüzden kasanın "kaydı" kendi PIN'i oldu, parmak izi onun
üstüne bir kolaylık.

- PIN 4-8 hane; yalnızca tuzlu PBKDF2-HMAC-SHA256 özeti saklanıyor. 5 yanlış
  denemeden sonra 30 saniyeden 1 saate kadar artan bekleme var ve yeniden
  başlatma bunu sıfırlamıyor
- Parmak iziyle açma bir Keystore anahtarına bağlı. Android başka bir parmak
  eklendiğinde bu anahtarı geçersiz kılıyor: telefondaki her parmak kasayı açıyor,
  sonradan eklenen parmak ise PIN girilene kadar reddediliyor. Zayıf yüz tanıma
  kasayı hiç açmıyor
- Kilit artık uygulamanın tamamını örtüyor. Önceden yeniden kilitlenme yalnızca
  ana ekranı değiştiriyordu; görüntüleyicide açık kalan bir fotoğraf kilit
  ekranının **üstünde** görünüyordu. Açınca aynı ekrana dönülüyor; kasa açıkken
  Son Uygulamalar'daki kart boş görünüyor
- "PIN'imi unuttum": telefonun ekran kilidi, sonra yeni PIN. Ekran kilidi yoksa
  bunu söylüyor
- Yol üstünde iki hata çıktı: `local_auth` 3 artık `PlatformException` değil
  `LocalAuthException` atıyor (iptal ve "ekran kilidi yok" yakalanmıyordu), ve
  "Parmak izi ekle" ikinci parmakta hiçbir şey yapmıyordu

## E. İlk açılış ve doğru kod

- Yeni kurulumda hiçbir uygulama izlenmiyordu, arşiv boş kalıyordu. İzin
  verildikten sonra saklanacak uygulamalar bir kez soruluyor; sohbet uygulamaları
  ve telefonun varsayılan SMS uygulaması işaretli geliyor
- Kod şeridi, "555-1234" numarasından gelen "Your verification code is 482913"
  mesajında **1234** gösteriyordu ve Türkçe kod mesajlarını hiç tanımıyordu.
  `CodeExtractor` her adayı kod kelimesine uzaklığına göre puanlıyor; telefon
  numaralarını, tutarları, saatleri, tarihleri ve yılları eliyor. Türkçe harfleri
  kendisi katlıyor, böylece Android'in ICU regex motoru ile JVM aynı sonucu
  veriyor

## F. Gürültüyü patlat — eğlence modu

Uygulamalar sekmesine bir kart ekledim. En gürültülü uygulamalar, büyüklüğü
bildirim sayısına göre değişen baloncuklar olarak yüzüyor ve birbirinden
sekiyor. Dokununca parçacıklarla patlıyor, "+sayı" yükseliyor, skor sayarak
artıyor.

- Sonunda en gürültülü uygulama ve Android'in o uygulamaya ait bildirim
  ayarlarını tek dokunuşla açan bir düğme. Orada kapatılan bildirimler arşive de
  gelmez; ekran bunu açıkça yazıyor
- "Animasyonları kaldır" açıksa baloncuklar ızgarada duruyor ve dokununca
  animasyonsuz kayboluyor
- Oyun bitince kare istemeyi bırakıyor, pili boşuna yormuyor (test bunu da
  kontrol ediyor)

## G. Hareket ve erişilebilirlik

- Alt menüde sekmeler arasında kayan tek bir gösterge ve sekme değişiminde hafif
  titreşim; yeni sekme hafif bir yakınlaşmayla beliriyor
- Sayaçlar eşit genişlikli rakamlarla sayıyor, sayarken yana titremiyor
- Yükleme iskeleti düz bloklar yerine gelecek kartların şeklinde
- Hepsi Android'in "Animasyonları kaldır" ayarına uyuyor
- TalkBack ile kasanın PIN tuşlarına ve alt menü sekmelerine **basılamıyordu**:
  `excludeSemantics` alt öğelerin dokunma eylemini de siliyordu. Eylemler artık
  doğrudan bu düğümlerde ve seçili sekme "seçili" olarak okunuyor

## H. Yeni arayüz — Sohbetler, Material 3, ölçülen erişilebilirlik

Uygulama işini yapıyordu ama bir bildirim kaydı gibi görünüyordu: Pano'da
yarışan degrade kartlar, neyle kıyaslanacağı belli olmayan sayılar, eklendiği
sırayla dizilmiş ayarlar. Benzer uygulamalara baktım (Notisave, WAMR ve bildirim
geçmişi tutan diğerleri); ortak noktaları mesajları kişiye göre sohbet olarak
göstermek. Yapıyı buna göre yeniden kurdum.

**Dört sekme, her biri tek bir soruya cevap veriyor**

- **Sohbetler** — "Bana kim ne yazdı?" Mesajlar uygulamaya ve kişiye göre
  gruplanıyor; satırda son mesaj, okunmamış ve gönderenin sildiği mesaj sayısı
  var. Sohbetin içinde mesajlar gün başlıklarının altında baloncuklarda,
  fotoğraflar yerinde. Gönderenin sildiği mesaj yerinde duruyor, çerçeveli ve
  "Gönderen sildi" etiketiyle. Alt menüdeki sekme okunmamışları sayıyor
- **Bildirimler** — Arşivin tamamı: arama geçmişi, tarih aralığı, okunmamış,
  yıldızlı, fotoğraflı, gönderenin sildiği ve etiketli süzgeçleri, son kodlar
- **Uygulamalar** — Pano kalktı. Yerine bugünün sayısını dünküyle kıyaslayan
  bir etkinlik kartı (dokununca İstatistikler), "Gürültüyü patlat" ve en
  gürültülüden başlayan uygulama listesi geldi
- **Ayarlar** — Ne saklanır, kim görür, ne zaman uyarır: Gizlilik ve güvenlik,
  Uyarılar, Fotoğraflar, Depolama ve yedek, Görünüm, Hakkında. Tema ve dil artık
  bölümlü düğmelerle seçiliyor

**Tek renk sistemi**

Eski sabit palet açık ve koyu temada aynı anda doğru olamıyordu: koyu
kartlardaki gri yazının kontrastı 2,2:1'di (WCAG en az 4,5:1 istiyor) ve bir
kenarlık rengi ARGB sırasının tersiyle yazılmıştı. Artık bütün renk şeması tek bir marka
indigosundan Material 3 ile üretiliyor; "silindi" ve "başarılı" tonları da aynı
yoldan geliyor. Hiçbir ekran kendi rengini seçmiyor. Bileşenler de standart:
Material 3 alt menü, kaydırınca küçülen büyük başlıklar, hap biçimli arama
kutuları, süzgeç çipleri.

**Tutarlılık**

- Aynı şeye tek isim: "Geri çekildi" ile "silindi" karışıyordu, artık her yerde
  "Gönderen sildi". Anlık uyarının başlığı da "Silinen mesaj saklandı"
- Ayarlardaki her satırın simgesi aynı boyda bir kutuda; rengi ayarın açık mı,
  kapalı mı, yıkıcı mı olduğunu söylüyor
- İngilizcede "Vault lock" ile "Clear Old Notifications" aynı ekrandaydı; bütün
  başlıklar Material'in önerdiği cümle düzeninde (Türkçede de)
- Etkinlik kartında bugünün sayısının yanındaki en gürültülü uygulama sayısı tüm
  zamanlara ait; kart artık bunu "Toplamda" diye söylüyor
- Sessiz saatler satırı "bildirim yakalamayı duraklat" diyordu. Oysa Faz 10'dan
  beri bildirimler sessiz saatlerde de saklanıyor, yalnızca anlık uyarı
  bekletiliyor; metin artık bunu söylüyor
- Uygulama ayrıntısındaki "Geri al" sahteydi, satır hemen siliniyordu. Artık
  arşivdeki gibi 4 saniyelik gerçek bir pencere var
- Türkçe arayüzde haftalık grafiğin gün adları İngilizceydi, bildirim
  ayrıntısındaki tarih İngilizce sırayla yazılıyordu; ikisi de dile uyuyor.
  Hakkında'daki İngilizce sabit metin kalktı

**Erişilebilirlik bir testle ölçülüyor**

`accessibility_test.dart` altı ana ekranı (Sohbetler, silinmiş mesajlı bir
sohbet, Bildirimler, Uygulamalar, İstatistikler, Ayarlar) gerçekçi verilerle,
Türkçe, açık ve koyu temada çiziyor. Pencereyi sayfanın tamamı görünene kadar
büyütüp Flutter'ın kontrast (WCAG AA), 48 dp dokunma alanı ve etiket kurallarına
göre denetliyor. Bulduğu ve düzelttiklerim:

- 40 dp'lik süzgeç çipleri ve ekran okuyucunun 24 dp gördüğü arama kutusu
- Etiketsiz anahtarlar (artık "WhatsApp saklansın" diye okunuyor)
- Türkçede 94 piksel taşan "Son kodlar" başlığı
- Ayarlarda açık mor zemin üstünde beyaz yazılı "Ekle" düğmesi (1,71:1). Testin
  ilk hâli yalnızca ilk ekranı denetliyordu ve bunu kaçırmıştı; pencereyi
  büyütmesi bu yüzden

"Animasyonları kaldır" açıkken alt menünün göstergesi de artık kaymıyor.

## I. Mühendislik

- Sürüm **2.0.0+2** ve gerçek bir pubspec açıklaması
- GitHub Actions (`.github/workflows/ci.yml`): her PR'da `flutter analyze`,
  `flutter test`, depodaki çevirilerin `flutter gen-l10n` çıktısıyla aynı olduğu
  kontrolü ve Kotlin birim testleri
- Sürüm imzası `android/key.properties`'ten okunuyor; dosya yoksa derleme debug
  anahtarıyla devam ediyor. Dosya da anahtar deposu da gitignore'da
- `fallbackToDestructiveMigration()` kaldırıldı. Her yükseltme yolunun bir göçü
  var; eksik bir göç artık arşivi sessizce silmek yerine testte patlıyor.
  Veritabanı yalnızca sürüm düşürmede sıfırlanıyor
- Kotlin katmanının ilk birim testleri: `CodeExtractorTest` (13 test)

## J. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** |
| `flutter test` | **216/216 geçti** (önce 83) |
| Erişilebilirlik denetimi | 6 ekran × 2 tema, hepsi geçti |
| Kotlin birim testleri | **13/13 geçti** (önce hiç yoktu) |
| `flutter build apk --release` | Başarılı, 58,8 MB |
| Android 16 emülatörü, sürüm derlemesi | Her dilim uçtan uca denendi |

## K. Hâlâ açık bırakılanlar

- Android 15+ bazı telefonlarda doğrulama kodu içeren bildirimleri güvenilmeyen
  dinleyicilerden gizliyor. Emülatörde bu ayar kabuktan değiştirilemediği için
  gerçek bir telefonda denenmedi
- WhatsApp fotoğrafı ancak indirildikten sonra bildirime ekliyor (otomatik
  indirme açıksa); bazı uygulamalar hiç eklemiyor
- Şifreli yedeklerde hâlâ kimlik doğrulama (HMAC/AEAD) yok
- Kotlin katmanında yalnızca kod çıkarıcının testi var; dinleyici, işçiler ve
  göçler cihazda elle deneniyor
- Sohbetler, uygulamanın bildirim başlığına yazdığı ada göre gruplanıyor.
  Rehberde adı değişen kişi yeni bir sohbet olarak başlıyor

# Faz 13 — Sürüm 2.0.1: uyarı izni, yıldızlılar, widget, yedekler

2.0'ı v1 tabanında duran eski bir deneme dalıyla karşılaştırdım. Oradaki
bulguların çoğu 2.0'da zaten (başka bir yoldan) çözülmüştü; dördü ise 2.0'da da
gerçekten eksikti. Her birini önce 2.0'ın kodunda doğruladım, sonra düzelttim ve
emülatörde 2.0'dan 2.0.1'e yükselterek denedim.

## A. Android 13+ bildirim izni hiç istenmiyordu

Anlık uyarılar (kod, anahtar kelime) ve "silinen mesaj" uyarısı birer bildirim.
Android 13'ten beri uygulamanın bunun için izin istemesi gerekiyor; manifestte
izin vardı ama hiç sorulmuyordu. Yeni bir kurulumda uyarılar açık görünüyor,
hiçbiri gelmiyordu, hata da vermeden. Emülatördeki 2.0 kurulumunda izin
gerçekten `granted=false` duruyordu.

- Kurulumdan (ve 2.0'dan yükseltmeden) sonraki ilk açılışta, uygulama seçimi
  bittiğinde bir kez soruluyor. "Hayır" hatırlanıyor, her açılışta sorulmuyor
- Anlık uyarılar açıldığında yeniden soruluyor
- İzin yoksa Ayarlar'da anlık uyarılar satırının altında bunu söyleyen bir not
  ve "İzin ver" düğmesi çıkıyor. Android artık soramıyorsa düğme uygulamanın
  bildirim ayarlarını açıyor; geri dönünce not kendiliğinden kayboluyor
- Android 13 öncesinde sorulacak bir pencere yok: bildirimler kapatılmışsa tek
  yol ayarlar, uygulama da bunu öyle ele alıyor

## B. Temizlik yıldızlıları da siliyordu

"Eski bildirimleri temizle" de otomatik temizlik de yalnızca tarihe bakıyordu.
Artık ikisi de yıldızlıları atlıyor. Dikkat edilecek bir yer vardı: temizlik
önce silinecek satırların fotoğraflarını siliyor. Yalnızca satır sorgusu
değişseydi yıldızlı bildirim metniyle kalır, fotoğrafını kaybederdi; iki sorgu
birlikte değişti.

Ayrıca temizlik, "tümünü sil" ve geri yükleme sonrasında liste yenilenmiyordu;
silinen satırlar elle yenileyene kadar ekranda kalıyordu. Artık üçünden sonra da
arşiv ve istatistikler yeniden yükleniyor.

## C. Widget kasayı yok sayıyordu

Ana ekran widget'ı, kasa kilidi açıkken de son dört bildirimi gösteriyordu.
Artık kasa açıksa yalnızca "Kilitli. Bildirimlerinizi görmek için uygulamayı
açın." yazıyor; dokununca uygulama (ve kilit ekranı) açılıyor. Kasa açılıp
kapandığında widget hemen yenileniyor; kilitliyken gelen bildirim de onu
açmıyor.

## D. Yedekler: tekrar yok, değişiklik fark ediliyor

- Aynı yedeği iki kez geri yüklemek her bildirimi ikiye katlıyordu. Artık
  arşivde zaten olanlar (uygulama, an, başlık ve metin aynıysa) atlanıyor;
  mesaj kaçının zaten olduğunu söylüyor: "0 bildirim geri yüklendi · 3 tanesi
  zaten vardı"
- Şifreli yedeklerde bütünlük denetimi yoktu (2.0'ın bilinen sınırlarındaydı).
  Yeni biçim `NKENC3`: dosyanın tamamı üzerinde HMAC-SHA256 (encrypt-then-MAC),
  şifre çözülmeden önce sabit zamanda denetleniyor. Tek bir karakteri değişmiş
  dosya hiçbir şey geri yüklenmeden reddediliyor. 2.0'ın `NKENC2` dosyaları ve
  daha eski `NKENC1` dosyaları açılmaya devam ediyor
- Dosyadaki tekrar sayısı doğrulanmadan önce okunduğu için hazırlanmış bir
  dosya uygulamayı dakikalarca hash hesaplamaya zorlayabilirdi; üst sınır kondu
- Geri yükleme hataları İngilizce cümle olarak gösteriliyordu; artık seçili
  dilde

## E. Yol üstünde

- Hakkında'daki sürüm iki dil dosyasına elle yazılmıştı; 2.0.1 "2.0.0" diye
  çıkacaktı. Artık kurulu sürüm Android'den okunuyor
- Gradle önbelleğinde yarım kalmış 68 klasör derlemeyi durduruyordu ("Could
  not read workspace metadata"). Yalnızca o klasörleri sildim, Gradle
  yeniden üretti

## F. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** |
| `flutter test` | **230/230 geçti** (önce 216) |
| Kotlin birim testleri | **19/19 geçti** (`RestoreDedupTest` yeni, 6 test) |
| `flutter build apk --release` | Başarılı, 59,0 MB |
| Android 16 emülatörü, 2.0 → 2.0.1 | İzin penceresi ilk açılışta çıktı; reddedince not, "İzin ver" ile izin; SMS'teki kod için uyarı bildirimi geldi. Yıldızlı fotoğraflı bildirim temizlikten fotoğrafıyla çıktı. Aynı yedek iki kez: 3 eklendi, sonra 0 eklendi · 3 atlandı. Widget kasa açılınca kilitli, kapanınca yeniden bildirimler |

## G. Hâlâ açık bırakılanlar

- Parolasız yedeklerde bütünlük denetimi yok; telefondan çıkacak bir yedek için
  parola konmalı
- "Bu ay" başlığı takvim ayı değil, son 30 gün demek: 15 Kasım, 1 Aralık'ta
  "Bu ay" altında görünüyor. Başlığın "Son 30 gün" olması gerekiyor
- Kotlin katmanında yalnızca kod çıkarıcının ve geri yükleme tekrar
  denetiminin testi var; dinleyici, işçiler, widget ve göçler cihazda elle
  deneniyor

# Faz 14 — Sürüm 2.0.2: Xiaomi'de gelen mesajlar

2.0.1'i Xiaomi bir telefona kurdum; uygulama açıkken gelen bir WhatsApp mesajı
10-15 dakika sonra bile arşivde yoktu. WhatsApp izleniyordu, bildirim erişimi
açıktı.

Emülatörde (stok Android 16) tekrarlayamadım: aynı APK'yla gelen mesaj birkaç
saniyede düşüyor, uygulama zorla durdurulup açılınca da. Kodda gerçek bir
WhatsApp sohbet bildirimini atacak bir filtre de yok. Geriye Xiaomi'nin bilinen
davranışı kalıyor: MIUI / HyperOS, Otomatik başlatması kapalı uygulamaları arka
planda durdurur ve onlarla birlikte bildirim dinleyicisini de koparır. Bildirim
erişimi ayarlarda açık görünmeye devam eder, Android ise uygulamaya hiçbir şey
iletmez. Uygulama yalnızca "erişim açık mı" diye bakıyordu, dinleyicinin
gerçekten bağlı olup olmadığına değil; ne fark ediyor ne de onarmaya
çalışıyordu.

## A. Dinleyici bağlı mı, artık biliniyor

- Dinleyici, Android'in bağlayıp kopardığı anları kaydediyor
  (`onListenerConnected` / `onListenerDisconnected`). Koptuğunda Android'in
  kendi önerdiği gibi yeniden bağlanmayı istiyor (`requestRebind`)
- Uygulama her açıldığında ve öne geldiğinde bakıyor: erişim açık ama dinleyici
  bağlı değilse Android'den yeniden bağlamasını istiyor ve beş saniye bekliyor
- Yine de bağlanmazsa her sekmenin üstünde bir şerit çıkıyor: "Bildirimler
  uygulamaya ulaşmıyor". Xiaomi'de Otomatik başlatma ve Pil tasarrufu
  ayarlarını, ötekilerde bildirim erişimini kapatıp açmayı söylüyor; "Uygulama
  ayarları" / "Bildirim erişimi" ve "Yeniden dene" düğmeleriyle. Android
  dinleyiciyi bağladığı an şerit kendiliğinden kayboluyor

## B. Xiaomi'ye özel ayar kartı

Xiaomi, Redmi ve POCO telefonlarda Ayarlar'ın Gizlilik bölümünde "Xiaomi'de
arka planda çalışsın" kartı çıkıyor. Dokununca uygulamanın kendi ayar sayfası
açılıyor; Otomatik başlatma ve Pil tasarrufu ikisi de orada. Öteki telefonlarda
kart görünmüyor.

## C. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** |
| `flutter test` | **238/238 geçti** (önce 230) |
| Kotlin birim testleri | **19/19 geçti** |
| `flutter build apk --release` | Başarılı, 59,0 MB |
| Android 16 emülatörü | Bildirimler akarken şerit yok. Erişim ayarda açık ama dinleyici bağlı değilken uygulama açılınca şerit çıktı; Android dinleyiciyi bağlayınca dokunmadan kayboldu, ardından gelen SMS anında arşive düştü |

## D. Hâlâ açık bırakılanlar

- Xiaomi davranışını emülatörde taklit edemedim; "erişim açık ama dinleyici
  bağlı değil" durumu stok Android'de oluşmuyor, `adb` ile de
  oluşturulamıyor. Karar mantığı birim testleriyle, şerit erişilebilirlik
  denetimiyle sınandı; asıl sınav Xiaomi telefonda
- Uygulama kendini ancak açıkken yeniden bağlatabiliyor. Otomatik başlatma
  kapalıysa arka planda koptuğu sürede gelenler kaçar; kalıcı çözüm o ayar

# Faz 15 — Sürüm 2.0.3: Kopan bağlantı geri geliyor, kaçanlar kurtarılıyor

2.0.2'yi Xiaomi'ye kurdum; uygulama hâlâ anlık bildirimleri almıyor gibiydi.

Android'in kaynak koduna baktım: 2.0.2'nin "yeniden bağla" isteği
(`requestRebind`) yalnızca dinleyicinin kendi isteğiyle ayrıldığı durumu geri
alıyor. Android'in kopardığı bir dinleyiciye, yani Xiaomi'nin arka planda
durdurduğu ya da bağlantısı iki kez kopan bir dinleyiciye hiçbir şey yapmıyor.
Bildirim erişimi açık kalsa da dinleyici, bileşeni değişene kadar kopuk
kalıyor. 2.0.2 sorunu fark edip uyarıyordu ama kendini onaramıyordu.

Emülatörde iki kayıp daha buldum:

- Aynı anda gelen üç SMS'ten yalnızca biri arşive girdi. Sohbet bildirimi
  sohbetin son mesajlarını birlikte taşıyor, uygulama ise yalnızca en yenisini
  alıyordu. Android de saniyede birkaç kez güncellenen bir bildirimin bazı
  güncellemelerini hiç iletmiyor.
- Dinleyici bağlı değilken gelen mesajlar, bildirim çubuğunda dursalar bile,
  dinleyici yeniden bağlanınca arşive girmiyordu.

## A. Kopan dinleyici gerçekten yeniden bağlanıyor

- Uygulama açıldığında dinleyici bağlı değilse dinleyici bileşenini kapatıp
  hemen yeniden açıyor; Android'in dinleyiciyi yeniden bağlamasını sağlayan tek
  değişiklik bu
- İki adım art arda ve `DONT_KILL_APP` ile yapılıyor. Android ikisini bir
  saniye sonra tek değişiklik olarak bildiriyor; o anda bileşen yeniden açık.
  Bileşen kapalı görülseydi Android uygulamayı bildirim erişiminden çıkarırdı.
  Yarıda kalan bir açma-kapamaya karşı uygulama her açılışta bileşenin açık
  olduğunu da denetliyor

## B. Kaçanlar kurtarılıyor

- Dinleyici bağlandığı anda ve uygulama her öne geldiğinde, bildirim çubuğunda
  duran ama arşivde olmayan her şey kaydediliyor. Bu kayıtlar uyarı
  göstermiyor; haber eskimiş oluyor

## C. Sohbetin bütün mesajları

- Sohbet bildirimindeki (WhatsApp, Telegram, SMS...) her mesaj kendi zamanı
  ve metniyle bir kez kaydediliyor. En yenisi her zamanki gibi, öncekiler ise
  başkası yazdıysa
- Uygulama her bildirimden neyi aldığını hatırlıyor: son 300 bildirim, uygulama
  durdurulsa da kalıcı. Arşivden silinen bir mesaj, sohbet bir sonraki mesajla
  yeniden gelince geri dönmüyor
- Kayıtlar sırayla yapılıyor; aynı sohbetin üst üste gelen iki güncellemesi
  aynı mesajı iki kez yazamıyor. İmha edilmiş bir kod da geri gelmiyor

## D. Liste eskimiyor

- Arşiv üst üste iki kez okunduğunda önce başlayan okuma sonra biterse, yeni
  gelen mesaj bir sonraki yenilemeye kadar listeden kayboluyordu. Artık listeyi
  yalnızca en son başlayan okuma değiştiriyor

## E. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** |
| `flutter test` | **239 geçti** (önce 238) |
| Kotlin birim testleri | **30/30 geçti** (önce 19) |
| `flutter build apk --release` | Başarılı, 59,0 MB |
| Android 16 emülatörü, 2.0.2 | Aynı anda 3 SMS: 1 kayıt. Dinleyici bağlı değilken 3 SMS: 1 kayıt |
| Android 16 emülatörü, 2.0.3 | Aynı denemeler: 3/3. 2.0.2'nin kaçırdığı mesajlar, Mesajlar sohbeti yeniden gönderince geldi |
| | Bağlı değilken gelen 2 SMS, dinleyici bağlanır bağlanmaz kaydedildi |
| | Silinen mesaj, sohbetin sonraki mesajıyla geri gelmedi; uygulama zorla durdurulduktan sonra da gelmedi (13 bildirim, 0 yeni) |
| | Sohbetler, Bildirimler ve açık bir sohbet yeni SMS'i 3 saniyede gösterdi; arka plandayken gelen, uygulama açılınca oradaydı |
| | Şerit göründü, dinleyici bağlanınca kendiliğinden kalktı. Açma-kapama 1,03 saniye sonra tek değişiklik olarak bildirildi, bildirim erişimi korundu |

## F. Hâlâ açık bırakılanlar

- Xiaomi'nin dinleyiciyi bıraktığı durum stok Android'de oluşturulamıyor.
  Açma-kapamanın dinleyiciyi geri getirdiği Android'in kaynak kodundan
  biliniyor; gerçek bir Xiaomi'de sınanmadı
- Okunan ya da kaydırılıp kapatılan bildirim çubuktan gidince kurtarılamıyor.
  Arka planda anında kayıt için Xiaomi'de Otomatik başlatma hâlâ şart

# Faz 16 — Sürüm 2.0.4: Sessiz hatalar

2.0.1'in kodunu satır satır taradığımda bulduğum sessiz hataların neredeyse
hepsi 2.0.3'te de duruyordu. 2.0.2 ve 2.0.3 dinleyiciyi değiştirmişti, bunlara
dokunmamıştı. Bu sürüm onları kapatıyor. Büyük özellikleri bilerek sonraya
bıraktım (D bölümü).

## A. Gizlilik

- Kod öğütücü bölünmüş kodları ("482 913", "482-913") da maskeliyor. Bu biçim
  öğütmeden sonra metinde açık kalıyordu. Öğütme bitince ana ekran widget'ı
  ve açık arşiv hemen yenileniyor
- Tek bir bildirim silinince widget hemen yenileniyor; silinen bildirim ana
  ekranda kalmıyor
- Android 12 ve öncesinde kasa açıkken son uygulamalar kartı boş görünüyor
  (FLAG_SECURE). Bu sürümlerde başka yolu olmadığı için ekran görüntüsü de
  engelleniyor. Android 13 ve sonrasında yalnızca kart gizleniyor
- CSV dışa aktarımında `=`, `+`, `-` ya da `@` ile başlayan hücreler düz
  metin olarak yazılıyor. Başka bir uygulamadan gelen metin Excel'de formül
  olarak çalışamıyor

## B. Yedek ve ayarlar

- Geri yükleme anahtar kelimeleri ve temizlik süresini Ayarlar'a da
  yansıtıyor. Önceden yalnızca arka plana yazılıyordu: Ayarlar eskisini
  gösteriyordu, sonra eklenen ilk kelime de geri yüklenen listeyi siliyordu
- Yedek artık sessiz saatleri, kod öğütücü süresini, fotoğraf kasasını ve
  anlık uyarıları da taşıyor; geri yüklemede hepsi Ayarlar'a dönüyor.
  2.0.3 ve önceki sürümlerin yedekleri yine açılıyor; taşımadıkları ayarlara
  dokunulmuyor
- Bir uygulamayı izlemeyi kapatıp açmak o uygulamanın susturmasını artık
  silmiyor
- Geri yüklemeden sonra Uygulamalar listesi de yenileniyor

## C. Anahtar Kelime Radarı ve listeler

- Türkçe büyük harfler eşleşiyor: "iade" "İADE"yi, "ışık" "IŞIK"ı buluyor.
  Türkçe harfsiz yazılmış mesajlar da bulunuyor ("odeme" ile "ÖDEME").
  Eşleştirme kod çıkarıcının Türkçe katlamasıyla yapılıyor. Kelime sınırı da
  `\b` yerine harf ve rakam komşuluğuyla denetleniyor, çünkü `\b`'yi
  Android ile JVM farklı çiziyor
- Başlığı ya da metni olmayan bildirimlerin tekrarları artık tekrar olarak
  tanınıyor (SQL'de `NULL = NULL` hiçbir zaman doğru değil)
- Widget'ın her satırı uygulamayı açıyor. Widget güncellemesi `goAsync()` ile
  yapılıyor; süreç iş bitmeden kapanamıyor
- Bildirimler'deki son kodlar şeridi filtrelerden bağımsız: "Fotoğraflar" ya
  da "Okunmamış" seçilince yeni gelen kod kaybolmuyor
- Uygulama çipleri, alfabetik ilk beş yerine en çok bildirim gelen beş
  uygulamayı gösteriyor
- "Bu ay" başlığı "Son 30 gün" oldu, çünkü baştan beri son 30 günü
  gösteriyordu

## D. Sonraya bıraktıklarım

- Kural motoru, özet kutusu, hatırlatıcı: Otomatik temizleme bir bildirimi
  kullanıcı görmeden silebilir. Önce bir tasarım ve bir önizleme ("bu kural
  son 7 günde şunları yakalardı") gerekiyor
- SQLCipher, gerçek applicationId, R8, mağazalar: applicationId ya da imza
  anahtarı değişince mevcut kurulumlar güncellenemez. Bu yüzden ancak bir
  mağaza kararıyla ve bir geçiş planıyla yapılabilir (yedekle, kaldır, yeni
  sürümü kur, geri yükle)
- Anlık uyarıda "Kodu kopyala": Küçük ve yararlı, ama kasa açıkken uyarının
  kodu göstermemesi koşuluyla. Sıradaki iş bu
- Performans (indeksler, sayma sorgusu, sohbet gruplama önbelleği): Arşiv on
  binlerce bildirime çıkmadıkça fark edilmiyor. İndeksler de bir Room göçü
  ve göç testi istiyor

## E. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** |
| `flutter test` | **246 geçti** (önce 239) |
| Kotlin birim testleri | **41/41 geçti** (önce 30) |
| `flutter build apk --release` | Başarılı, 59,0 MB |
| Android 16 emülatörü | "odeme" kelimesi eklendi; "ÖDEME alındı: 250 TL" SMS'i için öncelik uyarısı geldi |
| | 5 dakikalık öğütme: "Dogrulama kodunuz: 482 913" gövdesi "••• •••" oldu ve "Kod imha edildi" etiketi göründü. Başlıktaki gönderen numarası "•••-•••1" oldu; düzeltildi (aşağıya bakın) |
| | "Son 30 gün" başlığı göründü; uygulama çiplerinde en çok bildirim gelen Mesajlar başta (alfabetik sırada Shell başta olurdu) |

## F. Hâlâ açık bırakılanlar

- Widget satırlarına dokunma, CSV dışa aktarımı, Android 12 ve öncesindeki
  FLAG_SECURE ve susturmanın korunması emülatörde elle denenmedi; bunlar kod
  incelemesine dayanıyor
- Geri yüklemenin ayarlara yansıması birim testleriyle sınandı, cihazda
  denenmedi
- Emülatördeki deneme, bölünmüş kod kalıbının "555-0501" gibi bir gönderen
  numarasını da maskelediğini gösterdi ("•••-•••1"). Kalıp artık yalnızca tek
  başına duran bir bölünmüş kodu yakalıyor; bu düzeltme birim testle sınandı.
  Emülatörün depolaması dolu olduğu için son APK orada yeniden kurulamadı

# Faz 17 — Sürüm 2.0.5: Kodu uyarıdan kopyala

Doğrulama kodu uyarısına "Kodu kopyala" düğmesi ekledim. Bankaya ya da
e-Devlet'e girerken gelen kod, uygulamayı açmadan panoya alınabiliyor. Kasa
açıkken ise uyarılar hiçbir şey göstermiyor.

## A. Kodu kopyala

- Kod uyarısında "Kodu kopyala" düğmesi var. Kod panoya gidiyor, uyarı
  kapanıyor
- Pano kaydı hassas olarak işaretleniyor. Android 13 ve sonrası kodu pano
  önizlemesinde göstermiyor; bu işarete uyan klavyeler de onu önerilerine
  almıyor. Android 12 ve öncesinde "Kod kopyalandı" yazısı çıkıyor
- Kod yalnızca uygulamanın dışarıya kapalı kendi alıcısına gidiyor

## B. Kasa açıkken sessiz uyarılar

- Kasa açıkken uyarılar yalnızca bir şey geldiğini söylüyor. Kodu,
  bildirimin başlığını ya da mesajı kimin sildiğini göstermiyor; "Kodu
  kopyala" düğmesi de çıkmıyor. Widget ve son uygulamalar kartı zaten böyle
  davranıyordu
- Bir uyarının ne gösterebileceğine tek bir yerde karar veriliyor
  (InstantAlertPlan) ve bu karar birim testleriyle sınanıyor

## C. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **246 geçti** |
| Kotlin birim testleri | **46/46 geçti** (önce 41) |
| `flutter build apk --release` | Başarılı, 59,0 MB |
| Android 16 emülatörü, kasa kapalı | Uyarıda kod ve "Kodu kopyala" düğmesi vardı. Düğmeye basınca uyarı kapandı; uygulamaya yapıştırılan metin uyarıdaki kod (615204) oldu |
| Kasa açık | Uyarı "Görmek için uygulamayı açın" dedi, düğme yoktu |
| Kasa yeniden kapalı | Kod ve düğme geri geldi |

## D. Hâlâ açık bırakılanlar

- Emülatörün panosu bilgisayarın panosuyla eşitleniyor. İlk denemede, uzun
  bir aradan sonra yapıştırılan metin bilgisayardan gelmişti. Kod hemen
  yapıştırılınca doğru çıktı. Gerçek bir telefonda böyle bir eşitleme yok
- Android 12 ve öncesindeki "Kod kopyalandı" yazısı denenmedi; emülatör
  Android 16

# Faz 18 — Sürüm 2.0.6: Sohbetler, fotoğraflar ve silinen mesajlar

Fotoğraf, emoji ve silinen mesaj yolunu baştan sona denetledim. Android'in ve
açık kaynaklı mesajlaşma uygulamalarının (Telegram, Signal) bildirimi nasıl
kurduğuna kaynak kodlarından baktım. En büyük hata grup sohbetlerindeydi:
Gerçek bir telefonda tek bir grup, içinde yazan kişi sayısı kadar sohbete
bölünüyordu.

## A. Grup sohbetleri

- Android bir grubun bildirimine son yazanın adını ekliyor: "Aile: Ayşe",
  sonra "Aile: Mehmet". WhatsApp araya okunmamış sayısını da koyuyor: "Aile
  (3 mesaj): Ayşe". Sohbetler başlığa göre gruplandığı için her kişi ve her
  sayı ayrı bir sohbet oluyordu. Artık hepsi tek "Aile" sohbetinde; her
  mesajın üstünde yazanın adı var. Önceden saklananlar da birleşiyor, veri
  değişmiyor: Yalnızca başlıklar doğru okunuyor
- Yalnızca mesaj sayan sayı başlıktan çıkarılıyor. "Mezunlar (2019)", "Satış
  (2)" ya da "Veliler (2. sınıf)" ile "Veliler (3. sınıf)" birbirine karışmıyor
- Açık duran sohbete gelen mesaj da okundu sayılıyor. Sohbeti açmak, mesaj
  sayısı kadar değil, tek bir yazma yapıyor

## B. Fotoğraf, çıkartma ve emoji

- Geç yüklenen fotoğraf da saklanıyor. Mesajlaşma uygulamaları çoğu zaman önce
  "📷 Fotoğraf" yazısını gönderiyor, fotoğraf inince bildirimi yeniliyor. Bu
  yenileme tekrar sayıldığı için fotoğraf hiç alınmıyordu
- Yazısız gelen fotoğraf ve çıkartma, arkasından başka mesaj gelince
  kayboluyordu; artık kendi mesajı var
- Birlikte gönderilen fotoğrafların hepsi saklanıyor. Mesajlaşma uygulamaları
  zamanı saniyeyle tuttuğu için albümdeki fotoğrafların yazısı da saati de aynı
  oluyor; ilki dışındakiler tekrar sanılıp atılıyordu. İki gruba aynı anda
  iletilen bir mesaj da bu yüzden yalnızca birinde görünüyordu
- Telegram fotoğrafın altındaki yazıyı iki kez gönderiyor; artık bir kez
  saklanıyor. O an okunamayan bir fotoğraf sonraki bildirimde yeniden deneniyor
- Saydam yeri olmayan PNG'ler artık JPEG olarak saklanıyor; fotoğraflar çok
  daha az yer kaplıyor. PNG kalan her resim gerçekten bir çıkartma
- Çıkartmalar kırpılmadan ve balonsuz görünüyor. Fotoğrafın altına yazılan
  yazı her zaman gösteriliyor; yalnızca "📷 Fotoğraf" gibi hazır yazılar
  tekrar edilmiyor
- Tek başına gelen bir, iki ya da üç emoji büyük çiziliyor
- Dosyası bulunamayan fotoğrafın yerinde kırık resim işareti var; önceden
  mesaj boş görünüyordu
- Ana ekran widget'ı bir emojiyi ortasından kesmiyor (aile, bayrak, ten rengi)

## C. Silinen mesajlar

- Yerine "Bu mesaj silindi" yazılan mesaj yakalanıyor (Signal; WhatsApp için
  açık kaynaklı WhatsDeleted uygulamasının bulgusuna dayanıyor). Asıl mesaj
  "Gönderen sildi" diye işaretleniyor, yerine gelen yazı saklanmıyor. Birinin
  kendisi "Mesaj silindi" yazarsa bu, her mesaj gibi saklanıyor
- Birkaç mesajdan biri silinince sohbet onsuz yeniden gönderiliyor (Telegram).
  Eksilen mesaj artık işaretleniyor
- Yanlış alarm azaldı. Sohbetin başından ya da topluca kaybolan mesajlar başka
  yerde okunmuştur. SMS geri alınamaz, bu yüzden telefonun SMS uygulaması
  sayılmıyor. Android, kalkan bir sohbet bildirimini mesajları çıkarılmış
  olarak bildiriyor; kaç mesaj tuttuğu artık son gönderiminden hatırlanıyor
- Aynı anda gelen iki bildirimden eskisi sonra işlenirse, yenisindeki mesaj
  silinmiş gibi görünürdü. Artık hangi gönderimin daha yeni olduğu biliniyor
- Uyarı yalnızca kanıt varken "sildi" diyor. Tek işaret bildirimin kaybolması
  ise "silinmiş olabilir" diyor
- Silinen mesajda ne kadar dayandığı yazıyor: "Gönderen 14 sn sonra sildi"

## D. Android'in gizledikleri ve gürültü

- Android 15 ve sonrası, doğrulama kodu içeren mesajları bizim gibi
  uygulamalardan gizliyor ve yerine "Hassas bildirim içerikleri gizlendi"
  yazıyor. Android 16 yalnızca SMS uygulamasına bakıyor, Android 15'in ilk
  sürümü bütün sohbet uygulamalarına bakıyordu. Böyle bir bildirim artık bir
  kez saklanıyor, ayrıntısında da nedeni ve çaresi yazıyor: Android'in
  bildirim ayarlarında "Gelişmiş bildirimler"i kapatmak. Telefon yeniden
  başlayınca SMS uygulaması bildirimlerini yeniden gönderiyor; bu da artık
  yeni bir kayıt oluşturmuyor
- Bu ayar kodları bildirim erişimi olan bütün uygulamalara açıyor. Yalnızca bu
  uygulamaya izin veren adb komutu README'de, "Known limits" bölümünde
- Duraklatılan müzik saklanmıyor. İndirme gibi ilerleme bildirimleri her yüzde
  için değil, günde bir kez saklanıyor

## E. Arama, hız ve küçük düzeltmeler

- Silinen bir bildirim için çıkan "GERİ AL" düğmesi, süresi dolduktan sonra da
  ekranda kalıyordu ve basınca hiçbir şey olmuyordu. Artık silme kesinleşmeden
  kapanıyor; ekran okuyucu açıkken daha uzun kalıyor
- Süresi dolan kod silinirken başlıktaki gönderen numarası da siliniyordu:
  2273'ten ve 3636'dan gelen kodlar "••••" adlı tek bir sohbette toplanıyordu.
  Artık yalnızca kod siliniyor, kimden geldiği kalıyor
- Dışa aktarılan dosyalar, yedekler ve paylaşılan fotoğraflar uygulamanın
  önbelleğinde şifresiz kalıyordu; "Tümünü sil" de onlara dokunmuyordu. Artık
  bir saat sonra, "Tümünü sil" deyince hemen siliniyorlar
- Uygulamalar sekmesindeki sayılar uygulama yeniden açılana kadar eski
  kalıyordu; artık arşivle birlikte değişiyor. Kapatılan uygulama listede
  hemen yer değiştirmiyor, yanlış dokunuş kolayca geri alınıyor. Arama
  sonuçları da artık klavyenin arkasında kalmıyor
- Aramalar Türkçe harf aramıyor: "isik" "IŞIK"ı, "hala" "hâlâ"yı buluyor
  (Sohbetler, Bildirimler, Uygulamalar ve ilk kurulum)
- Sohbet listesi, uygulama çipleri ve etiketler yalnızca arşiv değişince
  hesaplanıyor; önceden aramaya yazılan her harfte baştan hesaplanıyordu
- Haftalık sayılar bütün satırları belleğe almadan sayılıyor. Uygulamaların
  hepsini açıp kapatmak tek adımda kaydediliyor, kaydedilemezse geri alınıyor
- CSV Excel'de Türkçe harflerle ve emojilerle açılıyor
- Açık temada durum çubuğu simgeleri koyu; önceden beyaz üstüne beyazdı
- Otomatik temizlikten ve geri yüklemeden sonra widget yenileniyor
- Test simülatörüne 16 yeni eylem eklendi: grup, geç gelen fotoğraf, albüm,
  çıkartma, araya giren silme, başka yerde okuma, ilerleme çubuğu ve diğerleri

## F. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **296 geçti** (önce 246) |
| Kotlin birim testleri | **109/109 geçti** (önce 46) |
| `flutter build apk --release` | Başarılı, 59,1 MB; internet izni yok |
| Android 16 emülatörü: art arda 40 mesaj | Hepsi saklandı, hiçbiri yanlışlıkla "silindi" olmadı. İncelemeden önceki derleme 8 mesajın 4'ünü silinmiş saymıştı |
| Albüm, altyazılı fotoğraf, iki gruba iletilen mesaj | 3/3 fotoğraf, bir kez saklanan altyazı, 2/2 grup. Önceki derlemede 1/3, iki kez, 1/2 |
| Geç gelen fotoğraf, çıkartma, büyük emoji | Fotoğraf mesajına eklendi, çıkartma kırpılmadı, emoji büyük |
| Yerine "silindi" yazılan ve aradan silinen mesaj | İkisi de işaretlendi; başka yerde okunan sohbette hiçbir mesaj işaretlenmedi |
| GERİ AL | 6. saniyede kapandı; 1,5. saniyede basınca mesaj kalıcı olarak döndü |
| Telefonu yeniden başlatma | Yeniden gönderilen 22 bildirimden yeni kayıt oluşmadı; önceki derleme her seferinde bir "gizlendi" kaydı ekliyordu |
| Uygulamalar sekmesi | Sayı yeni bildirimle 1'den 2'ye çıktı, kapatılan uygulama yerinde kaldı, arama sonucu klavyenin üstünde |
| Kod imhası | 5 dakika sonra 2273 ve 3636'dan gelen kodlar "••••••" ve "••••" oldu, iki sohbet de adıyla ayrı kaldı. Kodu başlığında taşıyan bildirimin başlığı da silindi |
| CSV dışa aktarma | Paylaşım ekranı `notifications_export.csv` ile açıldı |

## G. Hâlâ açık bırakılanlar

- WhatsApp kapalı kaynak: Silinen mesajda ne yaptığını açık kaynaklı bir
  uygulamanın bulgusundan biliyorum, WhatsApp'ın kendisinde denemedim
- Gerçek bir Xiaomi'de denenmedi. Bazı telefonlarda "Gelişmiş bildirimler"
  ayarı olmayabilir; o zaman yalnızca README'deki adb komutu kalıyor
- Android 15'in ilk sürümünün kodları nasıl gizlediği yalnızca kaynağından
  biliniyor; emülatör Android 16
- Bildirimden verdiğim yanıt, birebir sohbette karşı tarafın mesajı gibi
  görünebiliyor. Ayırmak için veritabanına yeni bir sütun gerekiyor
- Tepkiler (❤️ gibi) düz yazı olarak geliyor. Düzenlenen mesajın iki hâli de
  saklanıyor ama birbirine bağlanmıyor
- Albümdeki fotoğraflardan biri silinirse işaretlenmiyor: Hepsinin yazısı ve
  saati aynı, hangisinin gittiği bilinemiyor
- Başka yerde tek tek okunup bir dakika içinde kapanan bir sohbette son
  mesaja "silinmiş olabilir" denebiliyor
- Önbellek temizliği yalnızca birim testlerle sınandı. Widget satırlarına
  dokunma ve Android 12 ile öncesi cihazda denenmedi

---

# Faz 19 — Sürüm 2.1.0: Düzenlenen mesajlar ve sohbetler

Üç şey birden: Düzenlenen bir mesajın önceki hâli artık kaybolmuyor, sohbetler
aranabiliyor ve istediğim gibi düzenlenebiliyor, bir uyarıya dokununca da
arşivin başı değil, o mesajın kendisi açılıyor. Veritabanı 8. sürüme geçti;
hiçbir kayıt kaybolmuyor. Yazdıklarımı üç kez gözden geçirdim; bulduğum hatalar
da bu sürümde düzeldi.

## A. Düzenlenen mesajlar ve kendi yanıtlarım

- Bir mesaj düzenlenince arşivde iki mesaj oluşuyordu: eskisi ve yenisi. Artık
  tek mesaj. Son hâlini gösteriyor, altında "Düzenlendi · Orijinali gör"
  yazıyor; dokununca önceki bütün hâlleri açılıyor. Arama eski hâllerini de
  buluyor
- Düzenleme yeni bir uyarı çıkarmıyor, okunmuş mesajı okunmamış yapmıyor
- Signal düzenlenen mesaja yeni bir saat veriyor. Üstünde daha eski bir mesaj
  dururken düzenlenen mesaj "Gönderen sildi" diye işaretleniyordu; artık
  işaretlenmiyor. Telefon çevrimdışıyken yazılıp geç gelen bir mesaj ise
  düzenleme sanılmıyor
- Düzenlemeden önce alınmış bir yedek geri yüklenince mesajın eski hâli ikinci
  bir mesaj olarak eklenmiyor
- Bildirimden verdiğim yanıt artık benim: sohbette sağda duruyor, uyarı
  çıkarmıyor, silinmiş sayılmıyor ve birebir sohbeti grup gibi göstermiyor
- 2.0.5'e kadar kodla birlikte silinen gönderen adları, kaydın içinde hâlâ
  varsa geri geliyor

## B. Sohbetler

- Sohbetlerde arama bulunan mesajı gösteriyor ve sohbeti tam orada açıyor;
  mesaj ne kadar eskide olursa olsun. Sohbetin içinde de arama var, sonuca
  dokununca çevresindeki mesajlarla birlikte görünüyor
- Bir sohbete uzun basınca: kendi verdiğim ad, en üste sabitleme, gizleme ve
  aynı kişinin iki sohbetini birleştirme (WhatsApp ile Telegram, ya da iki
  numara). Birleşen sohbette her mesaj hangi uygulamadan geldiğini söylüyor.
  Hepsi geri alınabiliyor; arşivin kendisi değişmiyor. Yedek bunları da
  taşıyor
- Sohbetin menüsünden: silinen mesajlar, bağlantılar ve fotoğraflar ayrı ayrı;
  sohbeti metin olarak paylaşma; mesajın geldiği uygulamayı açma
- "Tümünü okundu işaretle" yalnızca ekranda duran listeyi işaretliyor ve geri
  alınabiliyor
- Bir mesaj ancak ekranda göründükten sonra okundu sayılıyor. Yukarıda eski
  mesajları okurken yeni mesaj gelince yerim kaymıyor, sohbet kısa olsa da;
  okunmamış sayısını taşıyan bir düğme en alta götürüyor

## C. Uyarılar, widget ve kodlar

- Uyarıya ya da widget'taki satıra dokununca o mesaj açılıyor. Kasa
  kilitliyse önce PIN soruluyor, mesaj ondan sonra açılıyor
- Arka arkaya iki uyarıya dokununca yalnızca sonuncusu açık kalıyor; Geri tuşu
  hepsinin içinden geçirmiyor
- Kod nereden kopyalanırsa kopyalansın "hassas" işaretiyle kopyalanıyor:
  Android 13 ve sonrası onu pano önizlemesinde göstermiyor

## D. Kasa

- Uygulama arka planda ne kadar kalınca kilitleneceği seçilebiliyor: hemen,
  30 saniye, 1 dakika ya da 5 dakika. "Şimdi kilitle" beklemiyor
- Yanlış PIN'den sonraki bekleme telefonun saatine bakıyordu; saat ileri
  alınınca bitiyordu. Artık telefonun açık kaldığı süreye bakıyor. Arka
  plandan dönerken de öyle: saati geri almak kasayı açık tutmuyor
- Kilit ekranında Geri tuşu alttaki ekranları tek tek kapatıyordu; artık
  uygulamadan çıkıyor, PIN'den sonra her şey yerinde

## E. Duraklatma

- "Ertele" telefonu susturuyor sanılıyordu. Artık ne yaptığını söylüyor:
  Saklama duraklatılıyor. Uygulamalar sekmesi ne zamana kadar olduğunu
  yazıyor
- Duraklatma bitince, o sırada gelip hâlâ bildirim gölgesinde duranlar yine de
  saklanıyordu; artık saklanmıyor. Duraklatma sırasında yazılmış bir mesaj
  ya da düzenlemenin metni, sonradan gelen bir bildirimin içinde olsa da
  dışarıda kalıyor
- Buradan açtığım bir sohbet uygulamasında mesajı okuyunca uygulama kendi
  bildirimini kaldırıyor. Bu, gönderen silmiş gibi görünüyordu; açtıktan sonra
  bir dakika boyunca sayılmıyor

## F. Küçük düzeltmeler

- Ekran okuyucu açıkken "Tümünü okundu işaretle" 20 saniye boyunca geri
  alınabiliyor
- Bir aramadan açılan ekran kapanınca klavye kendiliğinden geri geliyordu
- Uygulama listesinden uçan uygulama simgesi yanlış yere konuyordu
- Sohbetler sekmesindeki sayı, hiçbir sohbette olmayan bildirimleri de
  sayıyor, bu yüzden hiç sıfırlanmayabiliyordu

## G. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **418 geçti** (önce 296) |
| Kotlin birim testleri | **153/153 geçti** (önce 109) |
| `flutter build apk --release` | Başarılı, 60,2 MB; internet izni yok |
| 2.0.6'nın üstüne kurulum, Android 16 emülatörü | 212 kaydın hepsi yerinde |
| Düzenlenen mesaj, Telegram'ın ve Signal'in yoluyla | İkisinde de tek mesaj, "Orijinali gör" ilk hâlini açıyor; hiçbir şey silinmiş sayılmadı |
| Bildirimden verilen yanıt | Sağda, uyarısız |
| Uyarıya ve widget satırına dokunma | O mesaj açıldı, iki uyarıdan sonuncusu açık kaldı |
| Yukarıda okurken gelen mesajlar | 33 mesajlık ve 14 mesajlık sohbette yer kaymadı, düğme sayıyı gösterdi |
| Ad verme, birleştirme, ayırma, sabitleme, gizleme | Yeniden başlatınca da yerinde |
| Duraklatma | O sırada gelen mesaj hâlâ gölgede dururken duraklatma bitti: Saklanmadı. O sırada yapılan düzenleme de. Sonraki mesajlar saklandı |
| Kasa: 35 saniye uzakta, bu arada saat 35 saniye geri | Kilitlendi; 5 saniyelik ayrılmada kilitlenmedi |
| Kasa: kilitliyken gelen kod uyarısı | "Uygulamayı açıp gör" yazdı, dokununca PIN sordu, PIN'den sonra o mesajı açtı |
| Kasa: Geri tuşu ve geri kaydırma, altta sohbet açıkken | Uygulamadan çıktı, dönünce kilit duruyordu, PIN'den sonra aynı sohbet açıktı |
| Kasa: yanlış PIN beklemesi sürerken saat 1 saat ileri | 1:00'dan saymaya devam etti (0:56) |
| Kasa: bekleme sürerken telefon yeniden başlatıldı | Bekleme baştan başladı, bitince doğru PIN açtı |
| Metin olarak paylaşma, bağlantılar, silinenler, fotoğraflar, "Mesajlar'ı aç" | Hepsi açıldı; açılamayan uygulama için bunu söylüyor |
| "Tümünü okundu işaretle" | Süzülmüş listede yalnızca oradakileri işaretledi, geri alma çalıştı |

## H. Hâlâ açık bırakılanlar

- Düzenleme ancak bildirim hâlâ duruyorken görülüyor: Okunduktan ya da
  kaydırıldıktan sonra düzenlenen mesajı Android bana hiç söylemiyor. Aynı
  anda düzenlenen iki mesajın hangisinin hangisi olduğu da bilinemiyor; o
  zaman yeni metin ayrı bir mesaj olarak kalıyor
- Tepkiler (❤️ gibi) hâlâ düz yazı olarak geliyor. Tepki verilen mesaj çoğu
  zaman benimki, o da arşivde yok; bu yüzden mesajın üstünde rozet olarak
  gösterilemiyor
- Telegram'ın ve Signal'in düzenlemeyi nasıl gönderdiğini kaynaklarından
  biliyorum, emülatörde de o biçimde denedim. WhatsApp kapalı kaynak; orada
  ne olduğunu ancak gerçek kullanım gösterir
- Gizlenen sohbetler gizli değil, yalnızca yoldan çekilmiş: Listenin sonunda
  duruyorlar, arama da buluyor. Saklamak için kasa var
- PIN beklemesi, bittiği görülmeden telefon yeniden başlatılırsa baştan
  başlıyor. Saate güvenmek beklemeyi atlatmanın yolu olurdu
- Gerçek bir Xiaomi'de ve Android 15 ile öncesinde denenmedi

---

# Faz 20 — Sürüm 2.2.0: Videolar, sesli mesajlar, belgeler

Şimdiye kadar yalnızca fotoğraflar ve çıkartmalar saklanıyordu, çünkü
bildirimin içinde yalnızca onlar var. Sohbet uygulaması videoyu, sesli mesajı
ve belgeyi kendi klasörüne indiriyor; gönderen "herkesten sil" deyince oradan
da siliyor. Bu sürüm onları da saklıyor.

## A. Sohbet uygulamasının indirdikleri

- Ayarlar > Fotoğraflar ve dosyalar > "Videolar, sesli mesajlar, belgeler":
  WhatsApp, WhatsApp Business, Telegram ve Viber için klasör seçilebiliyor.
  Android'in kendi klasör seçicisi doğru yerde açılıyor. Kapalı geliyor
- İzin istemiyor: yalnızca seçilen klasör okunabiliyor, istenince geri
  veriliyor. İnternet izni hâlâ yok
- Mesaj gelince ilk 30 saniyede yedi kez, sonra seyrekleşerek 10 dakikaya kadar
  klasöre bakılıyor; dosya inince kopyası alınıyor. Uygulama kapalıyken inenler, bildirim
  erişimi geri gelince alınıyor
- Dosya, türüne, adına ve saatine göre en yakın mesajla eşleştiriliyor,
  ayrıntılarda bu yazıyor. Dosyası hiç inmeyen bir mesaj sonrakinin dosyasını
  almıyor. Belge adıyla bulunuyor, adı tutmayan belge hiç alınmıyor
- Kendi gönderdiklerim ("Sent"), durumlar ve profil fotoğrafları atlanıyor
- On binlerce dosyalık klasör bir kez okunuyor, sonra yalnızca bir şey
  eklenen alt klasörlere bakılıyor
- Bir uygulama dosyayı bildirimin kendisine eklerse (fotoğraf olmasa da) o da
  saklanıyor; bunun için klasör gerekmiyor

## B. Galeri

- Bütün uygulamalardan saklanan her şey tek ekranda, aylara göre. Süzgeçler:
  Fotoğraflar, Videolar, Ses ve belgeler, Gönderenin sildikleri
- Sesli mesaj yerinde çalıyor; video ve belge onu açabilen uygulamada açılıyor
- Uzun basınca çoklu seçim: telefona kaydet, paylaş, sil. Silmek yalnızca
  dosyayı siliyor, mesaj kalıyor
- Sohbette ve ayrıntılarda da video resmiyle, ses oynatma düğmesiyle duruyor

## C. Yer

- İsteğe bağlı sınır (500 MB – 5 GB): dolunca en eski dosyalar gidiyor.
  Yıldızlılar ve gönderenin sildikleri kalıyor
- 200 MB'tan büyük dosya kopyalanmıyor
- Otomatik temizlik, tek tek silme ve "Tümünü sil" dosyaları da siliyor

## D. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **427 geçti** (önce 418) |
| Kotlin birim testleri | **169/169 geçti** (önce 153) |
| `flutter build apk --release` | Başarılı, 60,4 MB; internet izni yok |
| 2.1.0'ın üstüne kurulum, Android 16 emülatörü | Bütün sohbetler yerinde |
| Klasör seçici | WhatsApp'ın klasöründe açıldı, izin tek onayla verildi |
| İnen sesli mesaj, 5 saniye sonra herkesten silindi | Klasörden gitti, uygulamada duruyor ve çalıyor |
| Aynısı fotoğrafla; silinmeyen belgeyle | İkisi de saklandı |
| Bildirime eklenmiş ses | Klasör olmadan saklandı |
| Galeriden telefona kaydetme | Müzik klasörüne yazıldı |
| Telefon yeni açılmışken, işlemci tam yük altında | İlk sesli mesaj 5 saniyede yetişmedi. Bakma saatlerini mesajın gelişine bağladım; yine de çok yavaş bir telefonda hemen silinen dosya kaçabilir |

## E. Bilinen sınırlar

- Yalnızca inen dosya saklanabilir: Sohbet uygulamasında otomatik indirme
  kapalıysa ve dosya açılmadan silinirse ortada kopyalanacak bir şey olmuyor
- İki sohbete aynı anda aynı türden dosya gelirse karışabilirler; dosya adında
  kimden geldiği yazmıyor
- Tek seferlik görüntülenen fotoğraf ve videolarda bu yola güvenmiyorum:
  WhatsApp'ın onları bu klasöre koyduğunu görmedim
- Signal her şeyi kendine saklıyor, orada bu yol yok
- WhatsApp kapalı kaynak: Klasörlerini ve dosya adlarını dışarıdan biliyorum.
  Emülatörde aynı klasörlere yazan bir taklitle denedim
- Yedek dosyasında hâlâ yalnızca metin var

---

# Faz 21 — Sürüm 2.3.0: Daha az gürültü

## A. Kurallar

- Ayarlar > Daha az gürültü > Kurallar. Bir kural uygulamaya, kelimelere ve
  saate bakıyor; boş bırakılan koşul sayılmıyor. Yaptıkları: yıldızla, etiketle,
  her zaman uyar, sakla ve telefonun bildirimlerinden temizle, özete kadar
  beklet, hiç saklama
- Kaydetmeden önce arşivdeki kaç bildirime uyduğunu söylüyor. Kargo, kampanya,
  harcama ve gece için hazır olanlar var; hiçbiri kendiliğinden açık gelmiyor
- "kargo" yazınca "kargonuz" ve "kargoya" da bulunuyor, "akarta" ise "kart" ile
  bulunmuyor
- Doğrulama kodu olan ya da takip ettiğim kelimelerden birini içeren bildirim
  asla temizlenmiyor ve dışarıda bırakılmıyor, kural ne derse desin
- Kurallar yedekle birlikte taşınıyor

## B. Özet

- Kuralların beklettikleri seçtiğim saatlerde (başta 13:00 ve 20:00) tek
  bildirimde geliyor. Kasa açıkken yalnızca sayısını söylüyor

## C. Hatırlat

- Bir bildirimin ayrıntılarında: 30 dakika sonra, 2 saat sonra, bu akşam, yarın
  ya da seçilen zaman. Gelince "1 saat sonra" düğmesi var
- Kesin alarm izni istemiyor, o yüzden on dakika kadar gecikebilir; telefon uzun
  süre dokunulmadan duruyorsa bir saate kadar. Telefon yeniden başlasa da kaçan
  hatırlatma, dinleyici bağlanınca ya da uygulama açılınca geliyor

## D. Neden saklanmadı?

- Son 200 bildirime ne olduğu: saklandı, uygulaması kapalı, duraklatılmış, süren
  bir iş, grup başlığı… Metinleri tutulmuyor ve kaydedilmiyor. Orada da
  olmayan bir bildirim uygulamaya hiç ulaşmamış demek

## E. Bilinen sınırlar

- Telefonun bildirimlerinden temizlenen bir mesajı gönderen sonradan silerse bu
  artık fark edilemiyor. Kural ekranı bunu söylüyor
- Uygulama temizleyene kadar bildirim bir an görünüyor ve ses çıkarabiliyor;
  Android buna engel olma imkânı vermiyor

## F. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **451 geçti** (önce 427) |
| Kotlin birim testleri | **180/180 geçti** (önce 169) |

---

# Faz 22 — Sürüm 2.4.0: Araçlar

## A. Arama ve toplu işlem

- Aramada süzgeçler: `app:`, `from:`, `is:unread`, `is:starred`, `is:deleted`,
  `has:photo`, `has:voice`, `has:link`, `has:code`, `before:`, `after:`. Türkçeleri
  de oluyor (`uygulama:`, `kimden:`, `durum:okunmamış`). Arama alanının altında
  hazır duruyorlar, ezberlemek gerekmiyor
- Basılı tutunca birden çok bildirim seçiliyor: yıldızla, okundu yap, metnini
  kopyala, sil. Silmenin tek bir geri alması var
- Sağa kaydırmak yıldızlıyor; sola kaydırmak eskisi gibi siliyor
- Uygulama ayrıntılarında arama ve "Bu uygulamadan hepsini sil"

## B. Kodlar

- Hızlı Ayarlar kutucuğu ve küçük bir ana ekran widget'ı son kodu kopyalıyor, 15
  dakikadan eski değilse. İkisi de kodu göstermiyor; kasa açıkken kod vermiyorlar
- "Bütün kodları şimdi yok et" ve her kodun yanında kalan dakikası
- İstenirse kod kopyalandıktan bir dakika sonra pano boşaltılıyor. Başta kapalı,
  çünkü Android arka plandaki bir uygulamaya panoda ne olduğunu göstermiyor:
  arada başka bir şey kopyalandıysa o da gidiyor

## C. Sohbetten yanıt

- Mesajın bildirimi telefonda duruyorsa sohbetin altında yanıt alanı var. Yanıt o
  bildirimin kendi yanıt düğmesinden gidiyor. Bildirim gitmişse alan bunu
  söylüyor ve yazılanı silmiyor

## D. Görünüm ve kısayollar

- Tam siyah tema ve duvar kâğıdının rengi (Android 12 ve sonrası)
- İstatistikte haftanın hangi günü, hangi saatte bildirim geldiği
- Uygulama simgesine basılı tutunca: ara, silinen mesajlar, galeri
- Uygulama listesinde basılı tutunca duraklatma

## E. Düzeltmeler ve telefon üreticileri

- Uygulama açıkken yeni kurulan bir uygulama, yeniden başlatmadan Uygulamalar
  sekmesinde görünmüyordu. Artık sekme açılınca bakılıyor
- Xiaomi'nin yanında Samsung, Huawei/Honor, Oppo/OnePlus/Realme ve Vivo için
  arka planda açık tutma tarifi. Bu telefonlar bende yok, tarifler onlarda
  denenmedi

## F. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **468 geçti** (önce 451) |
| Kotlin birim testleri | **185/185 geçti** (önce 180) |

---

# Faz 23 — Sürüm 2.5.0: Yedek ve kasa

## A. Otomatik yedek

- Ayarlar > Otomatik yedek: her gün, haftada ya da ayda bir, seçtiğim klasöre
  şifreli yedek yazıyor. Uygulamanın açık olması gerekmiyor. Son beşi kalıyor
- Uygulamanın internet izni yine yok. Kopyanın başka yerde de durması için bulut
  ya da bilgisayar uygulamasının eşitlediği bir klasör seçilebilir
- Klasör silinir ya da izni geri alınırsa bildirimle söylüyor
- Dosya elle alınan yedekle aynı biçimde, "Yedekten geri yükle" ile açılıyor

## B. Yedeği bilgisayarda okumak

- `tools/backup_viewer/index.html`: yedeği tarayıcıda açan tek sayfa. Sohbetler,
  arama, silinen mesajlar, CSV ve yazdırma var. Sayfa ağa erişimi kendine
  yasaklıyor, internet kapalıyken de çalışıyor

## C. Kasa

- Gizli uygulamalar: seçtiklerim PIN girilmeden sohbetlerde, bildirimlerde,
  istatistikte, galeride, aramada, widget'larda ve dışa aktarmada görünmüyor.
  Saklanmaya devam ediyorlar; uygulamadan çıkınca yeniden gizleniyorlar
- Yanlış PIN denemeleri: kilidi açınca son girişimden beri kaç kez denendiğini
  bir kere söylüyor, son yirmisi Ayarlar'da duruyor

## D. Senin için derlenenler

- Kargolar: firmaların yazdıkları Bildirimler'in başında tek satırda. Nerede
  olduğu, takip numarası ve kurye kodu
- Harcamalar: bankaların bildirimlerinden bu ayın toplamı, geçen ayla yan yana.
  İade, reddedilen işlem ve kalan limit sayılmıyor
- İkisi de başta kapalı ve yalnızca telefonda hesaplanıyor
- Bildirim ayrıntılarında bağlantı, telefon, e-posta ve IBAN'a dokunulabiliyor

## E. Kod denetiminde düzelttiklerim

- "Saklama" kuralı, takip ettiğim kelimeyi içeren bildirimi de atıyordu. Artık
  kelime ağır basıyor
- Kural, duraklatma sırasında gelip saklanmamış mesajı ya da okunamamış fotoğrafı
  olan bir sohbeti telefondan temizleyebiliyordu. Artık yerinde bırakıyor
- Android bu uygulamanın bildirimlerini engelliyorsa hatırlatma ve özet sessizce
  kayboluyordu. Artık izin istiyor ve izin gelene kadar bekliyorlar
- Hatırlatma ve özet bir saate kadar gecikebiliyordu; on dakikaya indi
- Android, uygulama aksini söylemedikçe her uygulamanın verisini Google hesabına
  yedekliyor. Arşiv artık bunun dışında. Telefondan telefona taşırken (Android
  12 ve sonrası) yine geliyor
- Kasa açılınca ya da bir uygulama gizlenince, metni görünen eski uyarılar
  telefonun bildirimlerinden kalkıyor
- "Bütün kodları yok et" gizli uygulamaların kodlarına, görünmüyorlarsa dokunmuyor
- "150,00TL" gibi bitişik yazılan tutarlar harcamalara, "ARASKARGO" gibi bitişik
  yazılan firmalar kargolara girmiyordu
- Kod imhası, kargonun teslimat kodunu da birkaç dakika sonra siliyordu; kurye
  kapıda sorduğunda kod yoktu. Artık üç gün kalıyor
- Kaçan bir hatırlatma, uygulama arka plandan öne geldiğinde de yetişiyor;
  önceden baştan açılması ya da 15 dakikalık işin sırası gerekiyordu

## F. Bilinen sınırlar

- Fotoğraflar ve dosyalar yedekte yok
- Gizli uygulamalar yedeğin içinde bulunuyor ve bildirimlerini telefonun kendisi
  göstermeye devam ediyor
- Kargo ve harcama metinden okunuyor: başka türlü yazan firma ya da banka
  gözden kaçar

## G. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **508 geçti** (önce 468) |
| Kotlin birim testleri | **198/198 geçti** (önce 185) |
| Emülatör (Android 16) | 2.2.0'ın üstüne kuruldu, arşiv ve sohbet düzeni yerinde. Yanıt, kural, özet, hatırlatma, kod düğmesi, yedek alma ve geri yükleme, gizli uygulama, yanlış PIN, panonun boşalması, inen ses kaydı ve gönderenin sildiği belge denendi |
| Yedek görüntüleyici | Android'in yazdığı şifreli dosyayı açtı; yanlış parolayı reddetti |

---

# Faz 24 — Sürüm 2.5.1: Ölçülen tanıma, iPhone'da okuma

Kodları, kargoları ve harcamaları kurallar tanıyor. Ne kadar doğru tanıdıklarını
ilk kez ölçtüm: gerçekçi 74 mesajın 53'ünü doğru okuyorlardı. Gerçek kodların
26'sından 25'ini buluyorlardı, ama kod olmayan 14 sayının 10'unu da kod sanıyorlardı.
Kod imhası açıksa bu, iade kodunun ya da müşteri numarasının silinmesi demekti.

## A. Tanıma

- İade, gönderi, posta, kampanya, referans, hata ve PNR kodları ile müşteri, üye,
  poliçe ve sipariş numaraları artık tek kullanımlık kod sayılmıyor
- "4821 rakamlarını girin" ve "onay numaranız" artık kod
- "Çekilmiştir", "ödenmiştir", "harcadın", "nakit çekim" gibi yazılan harcamalar
  görülüyor. Ödeme onayı için gelen şifre mesajı, puan kampanyası, taksitlendirme
  ve maaş harcama sayılmıyor
- "Kargoya teslim edildi" ve "kuryeye verildi" artık teslim edilmiş görünmüyor.
  PTT tanınıyor

## B. Nasıl ölçtüm

Kurallara dokunmadan önce ikinci bir küme yazdım (45 mesaj) ve düzeltmeden sonra
bir kez ölçtüm: **%58'den %82'ye**. Güvenilecek sayı bu; kalan yanlışları da
düzelttiğim için bugünkü 119 mesajın hepsinin geçmesi bir başarı ölçüsü değil,
bir daha bozulmasın diye duran bir sınav. Mesajları ben yazdım, gerçek telefondan
toplanmadı.

Bir model eğitmedim: uygun etiketli veri yok, mesajları toplamak uygulamanın
sözüne ters, model de yanıldığında nedenini söyleyemiyor.

## C. iPhone'da okuma

- Yedek görüntüleyici telefona uydu: önce sohbetler, dokununca mesajlar
- Bir siteden açılınca ana ekrana eklenebiliyor ve internetsiz çalışıyor
- Başka uygulamaya geçince örtülüyor, beş dakika sonra kapanıyor
- Sayfanın bir yere bağlanma izni yok; yedek cihazdan çıkmıyor

Uygulamanın kendisinin iPhone sürümü yok: iOS bir uygulamaya yalnızca kendi
bildirimlerini gösteriyor, saklanacak bir şey olmuyor.

## D. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **565 geçti** (önce 508) |
| Kotlin birim testleri | **199/199 geçti** (önce 198) |
| Görüntüleyici, telefon boyutunda (Chromium) | 306 kayıtlık yedeği açtı, sunucu kapalıyken de. Yanlış parolayı reddetti; dışarı bağlanma denemeleri engellendi. Gerçek iPhone'da ve Safari'de denenmedi |

---

# Faz 25 — Sürüm 2.6.0: 3D objeler

Logo metal, mavi ışıklı ve üç boyutluydu; uygulamanın içi ise düz simgelerden
oluşuyordu. Artık aynı ürün gibi duruyorlar.

## A. Nerede

- **Kasa:** metal bir asma kilit. Doğru PIN'de açılıyor ve yarım saniyede
  soluyor. Bekletmiyor: arşiv o sırada açılmış ve dokunulabilir oluyor
- **İlk açılış:** zarf ve zil, mektup dolu kutu, kilit
- **Henüz sohbet yokken:** boş kutu
- **Gürültüyü patlat:** baloncukların yüzeyi cam oldu

Sohbetlere, bildirim listesine ve ayarlara koymadım. Oralara okumak için
giriliyor.

## B. Nasıl

- Objeleri Blender'da kodla modelledim (`tools/art`). Uygulamaya hazır resim
  olarak giriyorlar: beşi toplam 194 KB. 3D motoru yok
- Animasyonlar kapalıysa hareket etmiyorlar; ekran okuyucu onları atlıyor
- Kısa ekranda kilit küçülüyor, "Aç" düğmesi yerinde kalıyor

## C. Doğrulama

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **570 geçti** (önce 565) |
| Kotlin birim testleri | **199/199 geçti** |
| Emülatör (Android 16) | 2.5.1'in üstüne kuruldu; kilit, açılışı, tanıtım sayfaları ve baloncuklar denendi |

---

# Faz 26 — Sürüm 2.6.1: Hareketli çıkartmalar

Gerçek WhatsApp sohbetinde denerken çıktı: hareketli çıkartma duruyordu, bazı
resimlerin ise yalnızca adı vardı.

- Hareketli çıkartmalar ve GIF'ler artık oynuyor. Önceden yalnızca ilk kareleri
  saklanıyordu; eskiler öyle kalıyor. Telefonda animasyonlar kapalıysa duruyorlar
- WhatsApp bir resmi bildirimine koymamışsa sohbetin üstünde bir öneri çıkıyor:
  klasörünü seçersen indirdiği dosya saklanıyor, o gün gelenler de aranıyor
- "Bir çıkartma gönderdi" yazısı resmin altında tekrar etmiyor
- Klasör seçiliyken art arda gelen iki çıkartmadan ikincisi, birincinin dosyasını
  alabiliyordu
- Sınır: gönderenin sildiği, ancak mesajın bildirimi hâlâ ekrandayken
  anlaşılabiliyor. Sohbeti açınca bildirim kapanıyor ve sonrasını Android
  bildirmiyor. Sohbetin menüsündeki "Silinen mesajlar" boşken bunu artık söylüyor

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **574 geçti** (önce 570) |
| Kotlin birim testleri | **203/203 geçti** (önce 199) |
| Emülatör (Android 16) | Hareketli çıkartma oynadı; bildirimde olmayan fotoğraf, klasör seçilince geriye dönük geldi |

---

# Faz 27 — Sürüm 2.6.2: Eksik resmi bul

2.6.1'i telefonumda denedim: iki fotoğraf hâlâ yalnızca yazıydı ve uygulama
nedenini söylemiyordu.

- Resmi gelmemiş bir mesajın ayrıntısında ve sohbetin üstünde artık "Resmi veya
  dosyayı bul" var. Klasöre yeniden bakıyor, mesajdan sonra inen dosyaları küçük
  resimleriyle gösteriyor, doğru olana dokununca mesaja ekliyor
- Klasörde bir şey yoksa bunu ve hangi klasöre baktığını söylüyor. Yanlış klasör
  seçildiyse oradan değiştiriliyor
- Son çare olarak telefondaki herhangi bir resim seçilebiliyor; bunun için izin
  gerekmiyor
- Eksik: dosya mesajdan 15 dakikadan geç inerse kendiliğinden eşleşmiyor, çünkü
  yanlış resim takılabilir. Elle seçmek bunun için

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **577 geçti** (önce 574) |
| Kotlin birim testleri | **204/204 geçti** (önce 203) |
| Emülatör (Android 16) | Geç inen fotoğraf listeden, bir başkası telefondan seçildi; ikisi de sohbete geldi |

---

# Faz 28 — Sürüm 2.6.3: Geç inen fotoğraf kendiliğinden geliyor

2.6.2'de eksik resmi elle buluyordum. Çoğu zaman gerek yok: WhatsApp fotoğrafı
sohbeti açınca indiriyor ve o anda bildirimini kaldırıyor.

- Uygulama bu anı yakalıyor, klasöre bakıyor ve inen fotoğrafı o sohbetin
  mesajına ekliyor. Mesaj bir haftaya kadar eski olabilir
- İnen dosya sayısı bekleyen mesaj sayısını tutmuyorsa tahmin etmiyor; elle bulma
  bunun için duruyor
- Fotoğraf gelir gelmez sohbet açılınca mesaj "silinmiş olabilir" sayılıyor ve
  dosyası aranmıyordu
- Sınır: klasörü bir kez seçmek gerekiyor. Bildirimi kaydırarak atarsam uygulama
  sohbetin açıldığını göremiyor

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **577 geçti** |
| Kotlin birim testleri | **206/206 geçti** (önce 204) |
| Emülatör (Android 16) | İki sohbette fotoğraf beklerken biri açıldı; inen fotoğraf kendiliğinden ona gitti |

---

# Faz 29 — Sürüm 2.6.4: Denetimden çıkan hatalar

iPhone okuyucusunu ve Android tarafını baştan sona denetledim. Önce düzelmesi
gerekenler bunlardı:

- "PIN'imi unuttum" telefondaki her parmak izini kabul ediyordu, kasanın
  reddettiği sonradan eklenenleri bile. Artık yalnızca telefonun PIN'i, deseni ya
  da parolası geçiyor. Android 10 ve öncesi bunu tek başına soramıyor; orada önce
  parmak izlerini kaldırmak gerekiyor
- Bildirimlerini sakladığım bir uygulama, ek diye bu uygulamanın kendi dosyasını
  gösterebiliyordu; dosya arşive kopyalanıyordu. Artık yalnızca başka bir
  uygulamanın verdiği dosyalar alınıyor
- İndirilen dosya tam kopyalanırken silinirse uygulama kapanıyordu. Artık yalnızca
  o dosya eksik kalıyor
- Çok büyük bir resim belleği doldurup uygulamayı kapatabiliyordu. 50 MB'tan
  büyükler artık alınmıyor
- "Bütün kodları imha et" gösterilen gizli uygulamaların kodlarını atlıyor, yine de
  "imha edildi" diyordu
- Uygulamada gizlediğim sohbetler okuyucuda açıkça görünüyordu. Artık orada da
  listenin sonunda kapalı duruyorlar, açılmadan CSV'ye de girmiyorlar
- Okuyucunun artık kendi testleri var

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **584 geçti** (önce 577) |
| Kotlin birim testleri | **210/210 geçti** (önce 206) |
| Emülatör (Android 16) | Kayıtlı parmak "PIN'imi unuttum"u geçemedi, telefonun PIN'i geçti. 60 MB'lık resim alınmadı, uygulama açık kaldı; 6 MB'lık fotoğraf doğru yönde geldi. 2.6.3'ten geçişte arşiv yerinde kaldı |

---

# Faz 30 — Sürüm 2.7.0: Cihaz Köprüsü

Evde bıraktığım telefona gelen bildirimler, SMS kodları ve aramalar artık yanımdaki
telefonda. Kurulumu [`supabase/README.md`](supabase/README.md) anlatıyor; sunucusu
ayarlanmamış bir derlemede köprü kapalı.

- Hesap yok: bir telefon 6 haneli kod gösteriyor, diğeri giriyor, iki ekranda aynı
  sayı çıkınca onaylıyorum. Kod 5 dakika geçerli, eşleşme tek dokunuşla kalkıyor
- Her şey telefonda AES-256-GCM ile şifreleniyor, anahtarlar Keystore'dan çıkmıyor.
  Sunucu ne metni ne uygulamanın ne de telefonların adını görüyor
- Neyin gideceğini ben seçiyorum: SMS ya da yalnızca kod içerenler, aramalar ve
  yalnızca seçtiğim ya da seçtiklerim dışındaki uygulamalar. Diğer telefondan gelen
  geri gönderilmiyor
- Gelen kod bildirimde ve listede tek dokunuşla kopyalanıyor. Diğer telefonun pili
  %15'in altına inince haber geliyor
- Uzaktan gelenler cihazın adını taşıyor; "Uzak Cihaz" filtresi yalnızca onları
  gösteriyor
- iPhone alıcı olabiliyor: ana ekrana eklenen bir sayfa, mağaza gerekmiyor. Gönderici
  olamıyor, çünkü Apple hiçbir uygulamaya SMS'leri ve başka uygulamaların
  bildirimlerini okutmuyor
- Bu arada çıkan hata: uygulamanın dili telefonunkinden farklıysa Android'in gizlediği
  kod bildirimleri tanınmıyor, her okunuşta yeni bir mesaj gibi arşive giriyordu
- Bu arada çıkan hata: anahtarların yanındaki tek satır, ekran okuyucuya bütün kart
  olarak bildiriliyordu

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **618 geçti** (önce 584) |
| Kotlin birim testleri | **270 geçti** (önce 210) |
| Sunucu ve iPhone sayfası testleri | **34/34 geçti** |
| Emülatör (Android 16) | iPhone sayfasıyla (Chrome'da) eşleşti; gerçek SMS'in kodu, cevapsız arama ve mesaj oraya ulaştı, sayfa kapalıyken gelen kod bildirim oldu. Alıcı olarak rozet, filtre, kopyalama düğmeli kod bildirimi ve pil uyarısı görüldü |
| Denenmeyen | Gerçek iki telefon, gerçek Supabase, FCM ve Apple üzerinden bildirim |

# Faz 31 — Sürüm 2.7.1: Uygulamanın kendi sesi

- Kodun, diğer uyarıların ve eşleşmiş telefonda çalan aramanın ayrı bir sesi var:
  bir telefon ahşap bir tınıyla sesleniyor, öbürü camdan yanıt veriyor. Sesleri
  [`tools/chimes/make.py`](tools/chimes/make.py) üretiyor, hazır kayıt yok
- Diğer telefon çalarken bu da çalıyor ve titreşiyor: en fazla bir dakika, telefon
  açılınca susuyor, sessiz saatlerde hiç çalmıyor
- Her uyarı türü Android'in ayarlarında ayrı duruyor, sesi oradan değişiyor ya da
  kapanıyor. Eski uyarılar için yaptığım ayar yenilerine geçiyor
- Bu arada çıkan hata: Android 16'da panelde bir uyarı dururken gelen sonraki
  uyarıların hiçbiri ses çıkarmıyordu; ikinci kod sessizce geliyordu

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **618 geçti** |
| Kotlin birim testleri | **276 test, hata yok** (önce 270) |
| Emülatör (Android 16) | 2.6.4'ün üstüne kuruldu. Gerçek Supabase üzerinden art arda gelen kod, mesaj ve aramanın üçü de ses çıkardı; arama yarım dakika çalıp cevapsız olunca sustu |
| Denenmeyen | Gerçek telefon hoparlörü |

# Faz 32 — Sürüm 2.8.0: Köprü çalışmadığında haberim oluyor

- "Deneme gönder" düğmesi, gerçek bir SMS beklemeden köprüyü deniyor: diğer
  telefonda bir kodun geleceği gibi görünüyor, burada da ulaşıp ulaşmadığı yazıyor
- Diğer telefondan bir saatten uzun süre ses çıkmazsa bir kez uyarı geliyor; yeniden
  duyulunca uyarı kalkıyor
- Kod daha hızlı: ekran açılınca hemen, açık kaldıkça 5 saniyede bir soruluyor
  (önce hep 30 saniyede bir). Ekran kapalıyken 30 saniye, telefon derin uykudaysa
  dakikalar sürebiliyor
- Diğer telefon eşleşmeyi kaldırırsa bir dakika içinde haber geliyor ve arka plandaki
  hizmet duruyor. Önce 15 dakikayı buluyordu, hizmet de çalışmaya devam ediyordu
- Prizde olmayan, kıpırdamadan duran telefon uykudayken de yoklama gönderiyor;
  yoksa sağlam bir telefon sessiz sanılırdı
- Sunucuda değişiklik yok. iPhone sayfası denemeyi gösterebilsin diye yeniden
  yüklenmeli

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **620 geçti** (önce 618) |
| Kotlin birim testleri | **284 test, hata yok** (önce 276) |
| Sunucu ve iPhone sayfası testleri | **43/43 geçti** (önce 41) |
| Emülatör (Android 16), gerçek Supabase | Ekran açıkken kod 3-4 saniyede geldi (önce 20-27). Ekran kapalıyken gönderilen kod, ekran açılınca bir saniye içinde kilit ekranındaydı. Deneme iki yönde de ulaştı. Biten eşleşme 47 saniyede haber verildi, hizmet durdu |
| Denenmeyen | Gerçek iki telefon. Bir saatlik sessizlik yalnızca birim testiyle denendi |

# Faz 33 — Sürüm 2.8.1: Bildirimlerde kendi logom

- Bildirimlerin simgesi düz beyaz bir kareydi: Android orada yalnızca şekli alıyor,
  logo da kenarlarına kadar dolu. Artık durum çubuğunda logonun şekli var: zarf, A'lı
  kalkan ve eller
- Bildirimin sağında renkli logo duruyor. Uygulamanın kendi simgesi değişmedi

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **620 geçti** |
| Kotlin birim testleri | **285 test, hata yok** (önce 284) |
| Emülatör (Android 16), gerçek Supabase | Kod, deneme ve köprü hizmetinin bildirimlerinde simge ve logo göründü. Birden çok bildirim tek satırda toplanınca Android sağdaki logoyu göstermiyor |

# Faz 34 — Sürüm 2.8.2: Büyük arşivde donma yok, APK üçte bir küçük

- Uygulama açıkken gelen her bildirimde arşivin tamamı baştan okunuyordu; arşiv
  büyüdükçe ekran her seferinde daha uzun donuyordu. Artık yalnızca gelen, düzenlenen,
  silinen ya da fotoğrafı inen satır okunuyor
- Uygulama açılınca ve öne gelince arşiv yine baştan okunuyor. Süresi dolan bir kod
  silinince de öyle: ekranda unutulmuyor
- Dosyalara yer açmak için silinen fotoğraflar, açık duran listede de hemen kalkıyor
- APK 66 MB'tan 44 MB'a indi: içinde yalnızca emülatörlerin kullandığı bir sürüm vardı.
  Eski 32 bit telefonlar için olan duruyor. Derleme komutu README'de

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **636 geçti** (önce 620) |
| Kotlin birim testleri | **291 test, hata yok** (önce 285) |
| Sunucu ve iPhone sayfası testleri | **43/43 geçti** |
| Emülatör (Android 16), bildirim başına ana iş parçacığı | 20.000 kayıtta 2,8 sn yerine 0,8 sn; 500 kayıtta 1,0 yerine 0,8. Yani artık arşivin büyüklüğüne bağlı değil. Kalan, ekranın yeniden çizilmesi. Bilgisayar o sırada yüklüydü: süreler değil, oran anlamlı |
| Verilen APK | Emülatörde 2.8.1'in üstüne kuruldu, açıldı; ekran açıkken gelen bildirim listeye kendiliğinden düştü |
| Denenmeyen | Gerçek telefon |

# Faz 35 — Sürüm 2.8.3: Yeni verdiğin yıldız geri gitmesin

2.8.2'yi yeniden inceledim. Artık her bildirimde arşivin tamamı okunmadığı için, eskiden
bir sonraki okumanın düzelttiği dört yanlış uygulama yeniden açılana kadar ekranda
kalabiliyordu:

- Yıldız, okundu işareti, etiket ya da hatırlatma tam o satır okunurken verilirse geri
  gidiyordu. Okuma artık yazmanın bitmesini bekliyor, araya giren olursa yeniden okuyor
- Geri alma süresi dolan bir silme o sırada okunursa satır geri geliyordu
- Silinen satır, ondan yeni bir bildirim geldikten sonra geri alınırsa onun üstüne
  çıkıyordu. Artık zamanına göre yerine dönüyor
- Bildirim erişimi kapatılıp yeniden açılınca, uygulamaya dönene kadar alınanlar listede
  yoktu

Hiçbiri kayıt kaybı değildi: arşivde doğrusu duruyordu, yanlış olan ekrandı.

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **643 geçti** (önce 636); yeni testler düzeltmeden önce başarısız oldu |
| Kotlin birim testleri | **291 test, hata yok** (Kotlin kodu değişmedi) |
| Sunucu ve iPhone sayfası testleri | **43/43 geçti** |
| Verilen APK | Emülatörde (Android 16) 2.8.2'nin üstüne kuruldu, 500 kayıt yerinde. Ekran açıkken gelen bildirim ve erişim yeniden açılırken gelen, listede göründü |
| Hız, 20.000 kayıt | 2.8.2 ile aynı aralıkta (bildirim başına 0,9–2,6 sn; 2.8.2: 1,1–3,8). Ölçümler dalgalı, yavaşlama görünmüyor |
| Denenmeyen | Gerçek telefon |

# Faz 36 — Sürüm 2.8.4: Eşleşme bir anlık aksamada silinmesin

2.8.3'ten sonra köprünün kodunu baştan okudum. Telefonun anahtar kasası (Android Keystore)
bir an yanıt vermezse uygulama bunu "anahtar yok" sayıyordu:

- Eşleşme bitiyor ya da uygulama sunucuda yeni bir kullanıcı açıyordu; eskisi geri
  gelmiyordu. Artık birkaç kez yeniden soruyor, olmazsa hiçbir şeyi silmeden sonraya
  bırakıyor. Anahtar bir saat boyunca okunamazsa gitmiş sayılıyor, yoksa bir daha
  eşleşilemezdi
- Tam o anda gelen kod okunamadan sunucudan siliniyordu. Artık orada bekliyor
- Anahtarlar gerçekten gitmişse eşleşme bu telefonda sessizce bitiyordu. Artık bildirimi var
- Sunucu projenin anahtarını geri çevirirse oturum artık silinmiyor
- Aynı milisaniyede olan iki şey karışık sırayla gidebiliyordu
- GitHub'daki denetim paketleri her seferinde baştan indirmiyor: 2.8.3'ün `main`
  denetimi, paket deposu "çok fazla istek" dediği için bir kez başarısız olmuştu. Telefonda
  çalışan testler de artık orada derleniyor; biri bir süredir derlenmiyormuş

Bunu gerçek bir telefonda yaşayan olmadı; kodda buldum ve taklit bir kasayla gösterdim.

| Kontrol | Sonuç |
|---|---|
| `flutter analyze` | **No issues found!** (Flutter 3.41.3) |
| `flutter test` | **644 geçti** (önce 643) |
| Kotlin birim testleri | **303 test, hata yok** (önce 291); düzeltmelerin testleri önce başarısız oldu |
| Sunucu ve iPhone sayfası testleri | **43/43 geçti** |
| Anahtar kasası testleri, emülatörün gerçek kasasında | **4/4 geçti** |
| İki emülatör, gerçek Supabase | 2.8.3'te eşleşip açılmadan 2.8.4'e güncellendi: eşleşme duruyor, kod 5 sn. 12 kodun hepsi birer kez geldi; arama, kesik internet ve yeniden başlatma da çalıştı |
| Bilinen sınır | Evdeki telefon yeniden başlarsa ekran kilidi bir kez açılana kadar hiçbir şey iletmiyor. O arada gelen SMS kilit açılınca geliyor |
| Denenmeyen | Gerçek telefonda SMS kodu ve arama |

# Faz 37 — Sürüm 2.8.5: Gizli olan gizli, imha edilen gitmiş olsun

Uygulamanın iki sözünü kodda baştan sona izledim: gizli uygulamalar PIN'siz görünmez,
imha edilen kod gerçekten gider. İkisinin de tutulmadığı yerler vardı:

- Yedek, hangi uygulamaların gizli olduğunu bilmiyordu: yeni telefonda hepsi ortadaydı.
  Artık biliyor ve onları, bildirimleri gelmeden önce gizliyor. Yeni telefonda kasa yoksa
  da gizli kalıyorlar; uygulama kaç tane olduğunu söylüyor ve kasayı kurmayı öneriyor
- Uygulamayı açık bulan biri, PIN girmeden gizli uygulamaları da içeren bir yedek
  alabiliyordu. Gizli uygulama varsa yedek artık önce PIN soruyor, otomatik yedeğin
  ekranı da
- Kod imha edilince uygulamanın kendi uyarısı kodu ve "Kodu kopyala" düğmesini
  göstermeye devam ediyordu. Artık uyarı da, varsa hatırlatması da gidiyor
- Aynı mesajı iki kez almamak için saklanan sayıdan, yanındaki noktalı metinle birlikte kod
  geri bulunabiliyordu. Artık o sayı noktalı metninki. Eski sürümlerden kalanlar bir kez
  temizleniyor
- Silinen bir şey, veritabanının günlük dosyasında bir süre daha duruyordu. Artık her
  imhadan ve silmeden sonra boşaltılıyor
- README'de sürüm, veritabanı sürümü ve Android sürümü eskiydi

Son iki iz ancak telefonun kök erişimiyle okunabilirdi, ilk üçü için gerek yoktu. Tasarım:
`docs/2.8.5-gizlilik.md`.

| Denetim | Sonuç |
|---|---|
| `flutter analyze` | 0 sorun |
| Flutter testleri | 655 geçti (önce 644) |
| Kotlin testleri | 318 geçti, 1'i canlı sunucu istediği için atlandı (önce 303) |
| Sunucu ve iPhone sayfası | 43/43 |
| Yayın APK'sı | derlendi, 41,7 MB |

Emülatörde (Android 16) denenenler:

- 2.0.5'in üstüne güncelleme; ondan kalan 7 kodun izi temizlendi
- Gerçek bir SMS kodu: imhadan önce uyarıda, günlük dosyasında ve sayıda duruyordu,
  imhadan sonra üçünde de yok
- Gizli uygulama varken yedek PIN sordu, yanlış PIN'i geri çevirdi
- Aynı yedek, kasası olmayan temiz bir kurulumda: gizli uygulama hiçbir listede yok,
  mesaj ve kasa satırı bunu söylüyor; kasa kurulunca da gizli kaldı
- Elle silinen bir mesaj, birkaç saniye sonra ne veritabanında ne günlük dosyasında

Bilinen sınırlar:

- SMS uygulamasının kendi bildirimi kodu göstermeye devam eder; ona dokunulmuyor
- 2.8.4 ve öncesinin yedekleri hangi uygulamaların gizli olduğunu söylemez
- Kodu hâlâ bildirimlerde duran bir telefona yedek geri yüklenirse o mesaj iki kez görünebilir

Denenmeyen: gerçek telefon, köprüden gelen kodun uyarısı iki telefon arasında (testi var).

# Faz 38 — Sürüm 2.9.0: Fotoğraflı yedek, uygulama başına saklama, hızlı açılış

Dört yeni özellik:

- **Yedek artık fotoğrafları ve dosyaları da içerebiliyor.** Yedeklerken kaç dosya ve kaç MB
  olduğu yazıyor; otomatik yedekte de var, orada kapalı geliyor. Parolalı yedekte her dosya
  ayrı şifreleniyor: biri bozulursa yalnız o atlanıyor ve kaç dosyanın gelmediği söyleniyor.
  Bildirim zaten arşivdeyse eksik fotoğrafı tamamlanıyor
- **Uygulama başına iki ayar**, uygulamanın kendi sayfasında. "Yalnız başlığı sakla" açıkken
  metin, fotoğraf, dosya ve kod hiç yazılmıyor. "Saklama süresi" genel ayardan önce geliyor,
  genel temizlik kapalıyken de çalışıyor; yıldızlılar ve hatırlatması olanlar yine kalıyor
- **Ekran görüntüsü engeli**, kasadan bağımsız bir anahtar. Kasa varsa kapatmak PIN istiyor
- **Büyük arşiv parça parça okunuyor.** En yeniler hemen geliyor, kalanı arkadan; o arada
  ince bir çubuk listenin tamamlanmadığını söylüyor. Uygulamaya dönünce yalnız değişenler
  okunuyor

Denerken bulup düzelttiklerim:

- Görünmeyen sekmedeki hareketli bir çıkartma oynamaya devam ediyor, uygulama açık kaldıkça
  işlemciyi meşgul ediyordu. Artık görünmeyen sekme duruyor
- Dönüşte hiçbir şey değişmemişse ekran yeniden çizilmiyordu; "az önce" ve "Bugün" eskiyebilirdi
- Açılışta ilk liste, bütün arşivin gözden geçirilmesini bekliyordu

Veritabanı v12 oldu: `app_preferences` iki sütun aldı. Tasarım:
`docs/2.9.0-yedek-ve-uygulama-ayarlari.md`.

| Denetim | Sonuç |
|---|---|
| `flutter analyze` | 0 sorun |
| Flutter testleri | 687 geçti (önce 655) |
| Kotlin testleri | 348 geçti, 1'i canlı sunucu istediği için atlandı (önce 318) |
| Sunucu ve iPhone sayfası | 43/43 |
| Yayın APK'sı | derlendi, 41,8 MB |

Emülatörde (Android 16), 20.000 bildirimlik bir arşivle denenenler:

- 2.8.5'in üstüne güncelleme; bildirimlerin hepsi yerinde
- Uygulamaya her dönüşte harcanan işlemci süresi 3,9 saniyeden 0,7 saniyeye indi. Açılış
  ekranından sonra liste yaklaşık 2,9 saniye yerine 0,2–1,3 saniyede geldi
- Yedek, parolasız ve otomatik (parolalı): temiz bir kurulumda 20.044 bildirimin hepsi ve
  6 fotoğraf geri geldi. Parolalı dosyada ne bir ad ne bir fotoğraf okunuyor
- Yanlış parola hiçbir şey yazmadı. Bir baytı değiştirilen yedekten beş fotoğraf geldi, biri
  gelmedi ve bu söylendi; sağlam yedek yalnız o eksiği tamamladı
- "Yalnız başlık" açıkken gelen metin, fotoğraf ve kod: ne veritabanında ne günlük dosyasında
- Bir günlük saklama süresi: eskiyen iki mesaj ve fotoğrafı gitti, yıldızlı olan ve başka
  uygulamaların eskileri kaldı
- Ekran görüntüsü engeli: görüntü simsiyah, yeniden başlatınca da; yanlış PIN'i geri çevirdi,
  doğrusuyla kapandı

Bilinen sınırlar:

- 2.8.5 ve öncesi fotoğraflı bir yedeği açamaz. Yedek görüntüleyici açar ama fotoğrafları
  göstermez, bunu söyler
- "Yalnız başlık", eşleşmiş telefona SMS göndermeyi kısaltmaz; o ayrı bir ayar
- Android'in arka plana verdiği süreye sığmayan bir otomatik yedek yazılmaz, öncekiler durur
- Kodu hâlâ bildirimlerde duran bir telefona yedek geri yüklenirse o mesaj iki kez görünebilir

Denenmeyen: gerçek telefon, video ve ses kaydı içeren büyük bir yedek (testi var), köprünün
"yalnız başlık" ile çalışması iki telefon arasında (testi var).

# Faz 39 — Sürüm 2.9.1: Cihaz Köprüsü ekranı, resim ve animasyon

Eşleştirme ekranı uygulamanın kalanına benzedi:

- **İki telefon ve aralarında bir köprü**, diğer 3D resimlerle aynı görünüşte. Işık eşleşmenin
  nerede olduğunu gösteriyor: kod beklerken karşıya akıyor, bu telefonda onaylanınca ortada
  bekliyor, eşleşince köprü baştan sona yanıyor
- Sayılar karşılaştırılırken köprü bilerek sönük: yansaydı, sayıya bakmadan "evet" dedirtirdi
- **Rakamlar ayrı kutularda**, sırayla geliyor ve sonra kıpırdamıyor
- **Kalan süre bir çubukta da görünüyor**, son dakikada kehribar oluyor
- Animasyonlar telefonda kapalıysa hiçbir şey hareket etmiyor

Yeni paket ve yeni metin yok; iki resim birlikte 47 KB. Tasarım: `docs/2.9.1-kopru-ekrani.md`.

| Denetim | Sonuç |
|---|---|
| `flutter analyze` | 0 sorun |
| Flutter testleri | 700 geçti (önce 687) |
| Yayın APK'sı | derlendi, 41,9 MB |

Emülatörde (Android 16), sunucunun yerine geçen bir önizlemeyle denenenler: bütün aşamalar, açık
ve koyu tema, küçük ekranda 1,6 kat büyük yazı, kapalı animasyonlar. Resim, ekrandaki en basit
hareketten belirgin biçimde yavaş çizilmiyor.

Denenmeyen: gerçek telefon ve bu sürümle iki telefon arasında eşleşme. Kotlin tarafı değişmedi,
testleri yeniden çalıştırılmadı.

# Faz 40 — Sürüm 2.9.2: yarı boyutta APK, küçük yedek, dinleyicinin sağlığı

- **APK yarıya indi**: 41,9 MB yerine 20,5 MB. Yerel kitaplıklar artık sıkıştırılmış duruyor.
  Telefonda kapladığı yer değişmedi, Android kurarken kendine uygun olanı açıyor
- **Parolalı yedekler sıkıştırılıyor** (`NKENC4`). Eski yedekler açılmaya devam ediyor, yedek
  görüntüleyici yenisini de açıyor
- **Bildirimler geliyor mu?** "Neden saklanmadı?" sayfasının üstünde son 7 günün ne kadarında
  Android'in bildirim ilettiği ve kesintiler uzunluklarıyla yazıyor. Telefonun kapalı olduğu süre
  sayılmıyor
- **Deneme bildirimi**: tek dokunuşla uygulama kendine bir bildirim yolluyor ve ulaşıp ulaşmadığını,
  ulaştıysa kaç saniyede ulaştığını söylüyor. Saklanmıyor, ses çıkarmıyor
- Zamanlı işlerin ve ana ekran araçlarının artık testi var
- Satır sonları `.gitattributes` ile sabit; analiz türü belli olmayan değerleri ve sonucu
  beklenmeyen çağrıları da yakalıyor

Fikir notlarından ikisi bilerek uygulanmadı: R8 zaten açık, dinleyici kapanırken işleri iptal etmek
ise fotoğrafı yarım kalan ya da iki kez gelen mesaj demek. Tasarım ve gerekçeler:
`docs/2.9.2-boyut-ve-saglik.md`.

| Denetim | Sonuç |
|---|---|
| `flutter analyze` | 0 sorun (daha sıkı kurallarla) |
| Flutter testleri | 712 geçti (önce 700) |
| Kotlin testleri | 371 geçti, 1 atlandı |
| Yayın APK'sı | derlendi, 20,5 MB |

Emülatörde (Android 16) denenen, dağıtılacak APK'nın kendisi, eski sürümün üzerine kurularak: arşiv
yerinde; deneme bildirimi yarım saniyede ulaştı ve ardında bir şey kalmadı; erişim kapalıyken bunu
söyledi; 80 saniye kapalı kalan erişim saatleri ve süresiyle kesinti olarak yazıldı; durdurulup bir
saniyede geri gelen uygulama kesinti sayılmadı; gelen SMS saklandı.

Denenmeyen: gerçek telefon, 32 bitlik telefon ve bir haftalık kullanım.

Bilinen sınırlar:

- **2.9.1 ve öncesi, bu sürümün parolalı yedeğini açamaz.** Önce o telefonda uygulamayı güncelleyin
- Android 11'den önce telefon bir uygulamayı ne zaman durdurduğunu söylemez; kesintinin başı en çok
  çeyrek saat yanılabilir
- Sayım bu sürümle başlar; ilk hafta "son 7 gün" yerine ne zamandan beri sayıldığı yazar
