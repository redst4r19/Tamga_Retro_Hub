# Tanga Retro Hub — Canyon Wing (Vadi Akıncısı)

**Tanga Retro Hub**, Flutter + Flame ile geliştirilmiş modüler bir retro arcade oyun merkezidir. İlk oynanabilir oyunu **Canyon Wing (Vadi Akıncısı)**, dikey kaydırmalı (vertical-scrolling) klasik kanyon uçağı aksiyonunu modern 60 FPS akıcılık, yakıt yönetimi ve sektör tabanlı zorluk artışıyla birleştirir.

> **Created by Özgür Erbulan**

---

## Mimari / Architecture

Proje, yeni retro oyunların kolayca eklenebilmesi için üç bağımsız katmana ayrılmıştır:

```text
lib/
├── core/
│   ├── audio/        # SoundManager (FlameAudio sarmalayıcısı + rate limiting)
│   ├── models/       # RetroGameEntry, ScoreEntry
│   ├── network/      # LeaderboardApiClient, HmacRequestSigner (JWT + HMAC-SHA256)
│   ├── storage/      # LocalScoreRepository, PlayerSettings (Riverpod + SharedPreferences)
│   └── theme/        # RetroColors & Material 3 karanlık retro tema
├── hub/              # Tanga Retro Hub ana ekran, oyun kartları, liderlik tablosu, ayarlar
└── games/
    └── canyon_strike/ # Canyon Wing (Vadi Akıncısı) Flame oyun motoru, bileşenler, HUD
```

Diğer önemli dizinler:

- `assets/audio/` — Oyun ve arayüz WAV ses efektleri
- `launcher_icons/` — Android uyarlanabilir (adaptive) uygulama ikonları ve açılış amblemi
- `tools/configure_android.py` — Android Gradle, Manifest, imza, ikon ve splash yapılandırma betiği
- `.github/workflows/flutter-build.yml` — Otomatik APK/AAB derleme, analiz, test ve 16 KiB ELF hizalama doğrulaması

---

## Yeni Retro Oyun Nasıl Eklenir? / Adding a New Retro Game

1. `lib/games/<game_id>/` altında yeni oyunun Flame `FlameGame` sınıfını ve ekran widget'ını oluşturun.
2. Hub oyun kataloğuna yeni bir `RetroGameEntry` kaydı ekleyin (`isPlayable: true`, özel `accentColor` ve `secondaryColor`).
3. Oyun içi skor kayıtları için `localScoreRepositoryProvider` üzerinden kendi `gameId` anahtarınızla `saveScore` / `loadScores` çağrılarını kullanın.
4. Ses efektleri için paylaşılan `soundManagerProvider` örneğini kullanın.

---

## Kontroller / Controls (Canyon Wing)

- **Dokunmatik / Touch:** Parmağınızı ekranda sürükleyerek uçağı sola/sağa ve yukarı/aşağı (hızlanma/yavaşlama) yönlendirin.
- **Otomatik Ateş / Auto-Fire:** Varsayılan olarak açıktır; Ayarlar ekranından açılıp kapatılabilir veya ekrandaki ateş düğmesiyle manuel kontrol edilebilir.
- **Yakıt Yönetimi / Fuel:** Kanyon boyunca **FUEL** depolarının üzerinden uçarak yakıt doldurun; yakıt bitmeden köprüleri yok ederek sonraki sektöre geçin.

---

## Oracle Cloud Liderlik Tablosu / Leaderboard API (JWT + HMAC-SHA256)

Varsayılan olarak uygulama **Offline Local Mode** (`LocalFallbackLeaderboardClient`) ile çalışır ve her oyun için en yüksek 10 skoru cihazda saklar.

Oracle Cloud arka ucu hazır olduğunda:

1. Derleme sırasında API adresini tanımlayın:
   ```bash
   flutter build apk --release --dart-define=TAMGA_API_BASE_URL=https://api.example.com
   ```
2. `OracleCloudLeaderboardClient` ve `HmacRequestSigner` her isteğe şu başlıkları ekler:
   - `X-Tamga-Timestamp`: UTC Unix epoch saniyesi
   - `X-Tamga-Nonce`: Tek kullanımlık rastgele hex değer
   - `X-Tamga-Signature`: `METHOD\nPATH\nTIMESTAMP\nNONCE\nBODY_SHA256` kanonik dizesinin HMAC-SHA256 özeti
   - `Authorization: Bearer <jwt>` (JWT sağlandığında)
3. Uç noktalar:
   - `GET /v1/games/{gameId}/leaderboard?limit=10`
   - `POST /v1/games/{gameId}/scores`

---

## GitHub Actions & Google Play İmzalama / Signing Secrets

`.github/workflows/flutter-build.yml` iş akışı Android platformunu sıfırdan oluşturur, `tools/configure_android.py` ile yapılandırır, `flutter analyze` ve `flutter test` çalıştırır, ardından hem **APK** hem **AAB** üretip 16 KiB sayfa hizalamasını doğrular.

Google Play kalıcı yükleme imzası için repository **Secrets** bölümünde şu anahtarları tanımlayın:

| Secret Adı | Açıklama |
| --- | --- |
| `TAMGA_KEYSTORE_BASE64` *(veya `TAMGA_UPLOAD_KEYSTORE_BASE64`)* | `.jks` yükleme anahtar deposunun Base64 kodlu içeriği |
| `TAMGA_KEYSTORE_PASSWORD` | Keystore şifresi |
| `TAMGA_KEY_ALIAS` | İmzalama anahtarı takma adı (alias) |
| `TAMGA_KEY_PASSWORD` | Anahtar şifresi |

Bu gizli anahtarlar tanımlı değilse CI otomatik olarak debug imzalama yedeğine düşer ve bunu `diagnostics/signing-mode.txt` dosyasına kaydeder.

---

**Created by Özgür Erbulan**
