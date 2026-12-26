# Gizlilik politikası / Privacy policy

QuickRemote (Android telefon uygulaması, Wear OS saat uygulaması, Windows ve Linux PC uygulaması)

Son güncelleme / Last updated: 2026-11-08

[English below](#english)

## Türkçe

### Kısaca

QuickRemote geliştiriciye hiçbir veri göndermez. Hesap, reklam, analiz ya da uzak çökme raporu yoktur. Uygulamalar yalnızca senin kendi cihazların arasında konuşur: telefon, saat ve bilgisayarın.

### Telefon ile bilgisayar arasında giden veriler (Wi-Fi)

- Telefon yalnızca senin seçtiğin bilgisayara bağlanır: yerel ağda bulunan, QR koduyla ya da adresiyle girilen. Bağlantı TLS ile şifrelidir; telefon bilgisayarın sertifikasını tanır ve değişirse sorar.
- Telefondan bilgisayara: eşleştirme PIN'i, telefonun adı (verdiğin ad ya da model adı; bilgisayarda bağlı telefonlar listesinde görünür), kumanda komutları, dokunmatik alanın ve lazerin hareketleri.
- Bilgisayardan telefona: slayt numarası, sunum notları, slayt resimleri ve ekran resmi (slayt önizlemesi açıksa), çalan medyanın adı, ses düzeyi, bilgisayarın adı.
- Bu veriler yalnızca iki cihaz arasında gider; geliştiriciye ya da başka birine gitmez. Bilgisayar notları ve resimleri kaydetmez; telefon onları bağlantı süresince bellekte tutar.

### Bluetooth

Bluetooth modunda telefon bilgisayarına Bluetooth klavye ve fare olur: yalnızca tuş ve fare hareketleri gider. "Yakındaki cihazlar" izni bunun içindir.

### Saat

Saat uygulaması yalnızca telefondaki QuickRemote ile konuşur (Google Play hizmetlerinin Wearable Data Layer'ı ve doğrudan bir Bluetooth bağlantısı). Saat komutları, slayt numarası ve sunum süresi telefon ile saat arasında gider.

### Kamera

Kamera yalnızca bilgisayarın ekranındaki QR kodunu okumak için açılır. Görüntüler cihazda işlenir, kaydedilmez ve hiçbir yere gönderilmez.

QR okuma Google'ın ML Kit kütüphanesini kullanır. ML Kit, Google'ın açıkladığı üzere, düzeltmeler ve güncel modeller almak için zaman zaman Google sunucularıyla bağlantı kurabilir ve kütüphanenin performansı ile kullanımı hakkında ölçümleri (cihaz ve uygulama bilgisi) Google'a gönderebilir. Kamera görüntüsü gönderilmez. Ayrıntı: [ML Kit: veri açıklaması](https://developers.google.com/ml-kit/android-data-disclosure).

### Cihazda kalan veriler

- Ayarlar, son bağlanılan beş bilgisayar (adı, adresi, PIN'i, sertifikasının parmak izi) ve sunum geçmişi (başlama saati, slayt başına süreler) yalnızca telefonda saklanır. Uygulamayı silince giderler.
- Hata günlüğü telefonda ve bilgisayarda kalır, kendiliğinden hiçbir yere gönderilmez. PIN'ler, eşleştirme kodları, sunum notları, medya adları ve dosya yolları günlüğe yazılmaz; IP adresleri ve cihaz adları yazılır. Günlük yalnızca sen "Hata günlüğünü paylaş" ya da "Günlüğü dışa aktar" dediğinde, senin seçtiğin yere gider.

### İnternet

- Telefon ve saat internete yalnızca ML Kit için (yukarıda) ve sen bir bağlantıyı açtığında çıkar: "Sorun bildir" GitHub'ı tarayıcıda açar; orada GitHub'ın gizlilik politikası geçerlidir.
- PC uygulaması açılışta ve günde bir kez GitHub'a yeni sürüm olup olmadığını sorar (`api.github.com`). Bu sıradan bir HTTPS isteğidir; GitHub IP adresini görür. Ayarlar'dan kapatılabilir.

### İzinler

Kamera (QR), yakındaki cihazlar (Bluetooth klavye, saatin lazer bağlantısı), bildirimler (arka planda bağlantının sürdüğünü gösteren bildirim), yerel ağ ve Wi-Fi çok noktaya yayın (bilgisayarı ağda bulmak), ön plan hizmeti (kilitli ekranda bağlantıyı tutmak).

### Çocuklar

QuickRemote çocuklara yönelik değildir ve bilerek kimseden kişisel veri toplamaz.

### Değişiklikler ve iletişim

Bu politika değişirse bu sayfa güncellenir ve tarihi değişir. Sorular için: [GitHub'da konu aç](https://github.com/berat-kaan-akcan/QuickRemote/issues).

---

<a id="english"></a>

## English

### In short

QuickRemote sends no data to its developer. There is no account, no ads, no analytics and no remote crash reporting. The apps only talk between your own devices: your phone, your watch and your computer.

### Data between the phone and the computer (Wi-Fi)

- The phone connects only to the computer you pick: found on the local network, scanned from a QR code or entered by address. The connection is encrypted with TLS; the phone knows the computer's certificate and asks if it changes.
- Phone to computer: the pairing PIN, the phone's name (the name you gave it or its model; shown in the computer's list of connected phones), remote commands, touchpad and laser movement.
- Computer to phone: the slide number, presenter notes, slide pictures and a picture of the screen (when slide preview is on), the title of the media playing, the volume, the computer's name.
- This data goes only between the two devices, never to the developer or anyone else. The computer does not store the notes or pictures; the phone keeps them in memory while connected.

### Bluetooth

In Bluetooth mode the phone becomes a Bluetooth keyboard and mouse for your computer: only key presses and mouse movement are sent. The "Nearby devices" permission is for this.

### Watch

The watch app talks only to QuickRemote on your phone (over Google Play services' Wearable Data Layer and a direct Bluetooth link). Watch commands, the slide number and the talk's timer go between the phone and the watch.

### Camera

The camera opens only to read the QR code on your computer's screen. Images are processed on the device, never stored and never sent anywhere.

QR reading uses Google's ML Kit library. As Google describes, ML Kit may contact Google servers from time to time to receive fixes and updated models, and may send metrics about the library's performance and use (device and app information) to Google. Camera images are not sent. Details: [ML Kit data disclosure](https://developers.google.com/ml-kit/android-data-disclosure).

### Data kept on the device

- Settings, the last five computers you connected to (name, address, PIN, certificate fingerprint) and the presentation history (start time, time per slide) are stored only on the phone. They go when you uninstall the app.
- The error log stays on the phone and on the computer and is never sent anywhere by itself. PINs, pairing codes, presenter notes, media titles and file paths are not written to it; IP addresses and device names are. The log goes only where you send it, when you choose "Share error log" or "Export log".

### Internet

- The phone and the watch use the internet only for ML Kit (above) and when you open a link: "Report a problem" opens GitHub in your browser, where GitHub's privacy policy applies.
- The PC app asks GitHub whether a new version exists (`api.github.com`) at start and once a day. This is an ordinary HTTPS request; GitHub sees your IP address. It can be turned off in Settings.

### Permissions

Camera (QR), nearby devices (Bluetooth keyboard, the watch's laser link), notifications (the notice that the connection keeps running in the background), local network and Wi-Fi multicast (finding the computer on the network), foreground service (keeping the connection while the screen is locked).

### Children

QuickRemote is not directed at children and does not knowingly collect personal data from anyone.

### Changes and contact

If this policy changes, this page is updated along with its date. Questions: [open an issue on GitHub](https://github.com/berat-kaan-akcan/QuickRemote/issues).
