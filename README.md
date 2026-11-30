# SmartFi Mobile (Android)

> **Catat Keuangan Cerdas + Wishlist Saving + Mentor AI Pribadi**  
> *"Cukup ucapkan atau ketik seperti ngobrol, SmartFi bantu catat, pantau, dan analisis keuanganmu."*

**Versi Saat Ini:** `v1.3.0` (`Build 4`)  
**Unduh APK Rilis:** [GitHub Releases — Irghazi/SmartFi-mobile](https://github.com/Irghazi/SmartFi-mobile/releases)

SmartFi Mobile adalah aplikasi keuangan pribadi Android berbasis **Flutter** dengan gaya antarmuka khas **Neobrutalism** (kontras tinggi, border tegas, hard solid shadow, blueprint grid background, efek audio klik mekanik `SoundPool`, serta dukungan penuh **Mode Terang & Mode Gelap** hingga layar sempit `320px`).

---

## ✨ Fitur Utama (`v1.3.0`)

### 1. Autentikasi & Onboarding Akun Baru
- **Masuk & Daftar**: Mendukung Email/Kata Sandi serta **Google Sign-In** (dengan fallback Firebase OAuth Web Provider agar tetap berjalan lintas perangkat).
- **Persistensi Sesi Aman**: Sesi pengguna dipulihkan instan lewat cache lokal + Firebase Auth meskipun aplikasi ditutup dari latar belakang (*recents*).
- **Alur Pengguna Baru (1x)**: Sambutan **Welcome Greeting** → **Tutorial Interaktif Berpanah** (*spotlight coach mark* 7 langkah lintas tab) → **Pengaturan Saldo Awal** yang fleksibel (`> Rp 0` atau mulai dari `Rp 0`), serta tombol **Panduan App** di Pengaturan untuk memutar ulang tutorial kapan saja.

### 2. Beranda (`Dashboard`) & Deteksi Anomali
- **Ringkasan Real-Time**: Kartu Saldo Aktif, Total Pemasukan, Total Pengeluaran, serta **Widget 2x2** (*Saldo vs Target Bulanan, Arus Kas Bulan Ini, Aktivitas*).
- **Visualisasi Grafik**: Grafik batang pengeluaran 7 hari terakhir dan diagram pie distribusi kategori (`fl_chart`), plus daftar 5 transaksi terbaru.
- **Detektor Anomali Pengeluaran Harian**: Mendeteksi lonjakan pengeluaran dibanding rata-rata historis, batas harian kustom, maupun rasio terhadap pemasukan—tampil lewat banner peringatan, ikon lonceng, dan notifikasi lokal.

### 3. Pencatatan Transaksi, Smart Input AI & Input Suara
- **Smart Input AI**: Ketik kalimat alami (mis. *"Makan siang di warteg habis 25 ribu"*), AI otomatis mengekstrak tipe, nominal, kategori, dan tanggal ke pratinjau sebelum disimpan (dilengkapi fallback parser lokal jika offline).
- **Input Suara (`Voice-to-Transaction`)**: Tombol mikrofon berbahasa Indonesia (`id-ID`) lewat native Android `RecognizerIntent` yang langsung mengisi teks dan memprosesnya.
- **Validasi Saldo & Kategori Kustom**: Mencegah pengeluaran melebihi saldo aktif, filter riwayat bulanan/pencarian, dan kelola kategori kustom (20 ikon & 15 warna).

### 4. Wishlist Saving (Folder, Sub-Folder, & Item)
- **Struktur Proyek Bertingkat**: Buat folder target (mis. *Modifikasi Motor*), tambah sub-folder (mis. *Kaki-kaki*, *Mesin*), dan masukkan item beserta **Harga Satuan**, **Qty**, serta catatan opsional.
- **Kalkulasi Otomatis**: Total target proyek otomatis dihitung dari jumlah `(Harga × Qty)` seluruh item (tetap mendukung nominal target manual jika folder belum memiliki item).
- **Lacak Pembelian & Setor Dana**: Lencana **`SIAP DIBELI`** otomatis muncul saat dana folder mencukupi harga item, fitur tandai item **Sudah Dibeli** (memotong dana tabungan folder tanpa memotong ulang saldo dompet), estimasi setoran bulanan, serta pintasan cepat langsung di **AppBar atas** dan **Beranda**.

### 5. Transaksi Rutin & Pengingat Tagihan Otomatis
- Jadwalkan pemasukan atau pengeluaran rutin secara **mingguan** maupun **bulanan** (`/recurring`).
- Mendukung mode **Auto-Catat** saat jatuh tempo atau konfirmasi **1-ketuk** dari layar Jadwal Rutin, banner Beranda, maupun Lonceng Notifikasi (dengan antiduplikasi per periode).

### 6. Mentor Keuangan AI (Multi-Key Failover)
- Chat interaktif berbasis konteks keuangan pengguna saat ini (saldo, arus kas bulan berjalan, kategori terbesar, dan transaksi terbaru).
- Menggunakan transport HTTP native Android (`HttpURLConnection`) dengan batas token lapang, guardrails topik keuangan (`AiTopicGuard`), serta **failover otomatis antar beberapa API key cadangan** bila key utama terkena limit/error (`401/402/403/429`).

### 7. Laporan Keuangan & Ekspor PDF / CSV
- Saring transaksi berdasarkan rentang tanggal dan jenis (`Semua`, `Pemasukan`, `Pengeluaran`).
- Ekspor & bagikan laporan langsung dalam format **PDF** (`pdf`, `printing`) dan **CSV** (`share_plus`).

### 8. Pengaturan Grid, Keamanan PIN/Biometrik, Bug Report & Auto-Update
- **Tampilan Grid 2 Kolom + Modal Blur**: Setiap menu pengaturan tampil sebagai kartu ringkas kiri-kanan; saat diketuk membuka jendela detail di tengah layar dengan latar belakang gelap & blur (`BackdropFilter`).
- **Kunci Keamanan Aplikasi**: PIN **6 angka** tersalt (`AppLockService`) dengan perlindungan **cooldown 30 detik** setelah 5x percobaan salah, serta autentikasi **Sidik Jari / Biometrik Android** (`BiometricPrompt` + fallback kunci perangkat).
- **Lapor Bug & Saran (Hybrid)**: Kirim laporan masalah atau masukan langsung dari dalam aplikasi; otomatis diarsipkan ke Cloud Firestore (`bug_reports`) dan diteruskan ke email support (`smartfisupport@gmail.com`) via Web3Forms HTTP relay.
- **Auto-Update OTA (Firestore + GitHub Releases)**: Cek versi terbaru otomatis & manual lewat `app_config/android`, unduh APK dengan progress bar, dan luncurkan installer Android.
- **Widget Beranda Android 4×2**: Menampilkan saldo, progres target bulanan, arus kas, ikon logo SmartFi, toggle sensor saldo privasi, dan deep-link ke tab *Transaksi* atau *Mentor AI*.

---

## 🚀 Cara Menjalankan & Build Aplikasi

### 1. Prasyarat
- Flutter SDK (`3.24+` / Dart `3.13+`)
- Android SDK & perangkat Android / emulator

### 2. Konfigurasi `env.json`
Buat file `env.json` di root proyek (mengacu pada `env.example.json`, tidak di-commit ke Git):
```json
{
  "AI_BASE_URL": "https://router.bangunweb.com/v1",
  "AI_MODEL": "deepseek-v4.1-flash",
  "AI_API_KEY": "YOUR_PRIMARY_AI_API_KEY",
  "AI_BACKUP_API_KEYS": "OPTIONAL_BACKUP_KEY_1,OPTIONAL_BACKUP_KEY_2",
  "SUPPORT_EMAIL": "smartfisupport@gmail.com",
  "WEB3FORMS_ACCESS_KEY": "OPTIONAL_WEB3FORMS_ACCESS_KEY"
}
```

### 3. Jalankan, Uji, & Build Release
```bash
# Jalankan pengujian unit & widget
flutter test --dart-define-from-file=env.json

# Jalankan aplikasi di perangkat / emulator
flutter run --dart-define-from-file=env.json

# Build APK release
flutter build apk --release --dart-define-from-file=env.json
```

---

## 🔒 Konfigurasi Firebase & Auto-Update

SmartFi memakai **Firebase Authentication** (`Email/Password` & `Google`) dan **Cloud Firestore** (dengan offline persistence aktif), serta otomatis fallback ke **Mode Offline (Dummy)** apabila Firebase belum terkonfigurasi.

- **Package ID Android**: `smartfi.app.mobile` (Kotlin package: `com.smartfi.mobile`)
- **Aturan Keamanan**: Terletak di [`firebase/firestore.rules`](firebase/firestore.rules) (mengatur isolasi `users/{uid}`, `categories`, `transactions`, write-only `bug_reports`, dan read-only `app_config/{docId}`).
- **Metadata Auto-Update Firestore (`app_config/android`)**:
  ```json
  {
    "latestVersion": "1.3.0",
    "latestBuildNumber": 4,
    "minSupportedBuildNumber": 1,
    "forceUpdate": false,
    "releaseNotes": "Logo baru SmartFi, Wishlist Folder & Item, Tutorial Onboarding, PIN & Biometrik, Input Suara, Jadwal Rutin, dan Lapor Bug.",
    "downloadUrl": "https://github.com/Irghazi/SmartFi-mobile/releases/download/v1.3.0/smartfi.apk"
  }
  ```

---

## 📁 Struktur Proyek

```text
SmartFi-mobile/
├── android/                            # Native Android (MainActivity, Widget 4x2, Adaptive Icons)
├── assets/
│   ├── images/                         # logo.png, logo.svg
│   └── sounds/                         # click.mp3, chat.mp3
├── docs/
│   └── PARITY_MATRIX.md
├── firebase/
│   ├── firestore.rules
│   └── firestore.indexes.json
├── lib/
│   ├── core/
│   │   ├── config/                     # ai_config.dart, ai_prompts.dart, support_config.dart
│   │   ├── router/                     # app_router.dart
│   │   ├── services/                   # app_lock, app_update, audio, bug_report, home_widget, notification, anomaly, voice, topic_guard
│   │   ├── theme/                      # neo_colors.dart, neo_theme.dart
│   │   └── utils/                      # currency_formatter.dart, date_formatter.dart, validators.dart
│   ├── data/
│   │   ├── models/                     # user, category, transaction, recurring_transaction, saving_goal, app_update
│   │   ├── repositories/               # dummy/, firebase/, openai/
│   │   └── services/                   # pdf_export_service.dart, csv_export_service.dart
│   ├── features/
│   │   ├── ai_advisor/
│   │   ├── auth/
│   │   ├── categories/
│   │   ├── dashboard/
│   │   ├── goals/                      # Wishlist Saving (Folder, Sub-Folder, Item Explorer)
│   │   ├── main/
│   │   ├── onboarding/                 # Welcome Greeting & Tutorial Coach Mark Berpanah
│   │   ├── recurring/                  # Transaksi Rutin & Pengingat Tagihan
│   │   ├── reports/
│   │   ├── security/                   # App Lock PIN 6-Digit & Biometrik
│   │   ├── settings/                   # Grid Pengaturan 2 Kolom & Lapor Bug
│   │   ├── transactions/
│   │   └── update/
│   └── shared/widgets/                 # Komponen UI Neobrutalism
├── test/widget_test.dart
├── env.example.json
└── pubspec.yaml
```
