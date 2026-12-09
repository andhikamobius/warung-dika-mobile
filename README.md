# Warung Dika (Flutter)

Aplikasi kasir warung: jualan per banyak satuan (butir / ½ kg / 1 kg / renceng / dus), hitung modal dari
kulakan, dan laporan keuntungan per produk & per satuan jual. Data disimpan di **MySQL (XAMPP)** lewat
**REST API PHP**.

## Menjalankan

1. Nyalakan **Apache** dan **MySQL** di XAMPP Control Panel.
2. Buka `http://localhost/phpmyadmin` → tab **Import** → pilih
   `C:\xampp\htdocs\warung_dika_api\database.sql` (membuat database `warung_dika` + data contoh).
3. Cek API di browser: `http://localhost/warung_dika_api/` → harus tampil `"ok":true,"db":true`.
4. Jalankan aplikasi:

```bash
flutter pub get
flutter run
```

Alamat API bawaan untuk emulator: `http://10.0.2.2/warung_dika_api` (10.0.2.2 = localhost laptop).
Untuk HP asli, ubah di layar login (ikon server di kanan atas) atau menu **Lainnya › Alamat server**
menjadi `http://IP-laptop/warung_dika_api` — HP dan laptop harus satu Wi-Fi.

Akun bawaan: **admin / admin123** (pemilik) · **kasir / kasir123** (kasir).

> Catatan: SDK Flutter yang foldernya mengandung spasi (mis. `D:\SDK Flutter`) membuat build hook
> native gagal (`'D:\SDK' is not recognized`). Pindahkan SDK ke folder tanpa spasi (mis. `D:\flutter`),
> atau sementara pakai `subst W: "D:\SDK Flutter"` lalu jalankan `W:\flutter\bin\flutter run`.
> Untuk build Windows, aktifkan Developer Mode (`start ms-settings:developers`).

## Struktur folder

```
lib/
  main.dart                     tema terang/gelap, provider, pesan error server
  core/theme.dart               warna (biru dominan), font, komponen Material 3
  core/format.dart              format Rupiah, tanggal, parse angka "200.000"
  models/models.dart            model 7 tabel
  services/api_client.dart      koneksi HTTP ke API XAMPP (alamat server bisa diubah)
  services/warung_api.dart      semua pemanggilan API (CRUD, transaksi, laporan, foto)
  state/app_state.dart          sesi login, cache produk, keranjang, mode tema
  ui/splash_screen.dart         splash dengan logo beranimasi
  ui/login_screen.dart          login + pengaturan alamat server
  ui/home_shell.dart            navigasi bawah (Beranda, Kasir, Produk, Riwayat, Lainnya)
  ui/dashboard/                 dashboard + laporan untung per produk & per satuan
  ui/pos/                       kasir, keranjang, pembayaran & kembalian
  ui/products/                  daftar, detail, form produk (kemasan bertingkat, multi-satuan)
  ui/history/                   riwayat & detail transaksi (struk)
  ui/more/                      stok masuk, kategori, pengguna, pengaturan
assets/brand/                   logo (diam) & logo beranimasi untuk splash/login
```

## REST API — `C:\xampp\htdocs\warung_dika_api`

| Endpoint | Fungsi |
|----------|--------|
| `index.php` | Cek koneksi server & database |
| `auth.php` | POST login |
| `pengguna.php` | CRUD pengguna (kata sandi di-hash dengan `password_hash`) |
| `kategori.php` | CRUD kategori |
| `produk.php` | CRUD produk + satuan jual |
| `stok_masuk.php` | CRUD kulakan (stok & modal rata-rata dihitung otomatis) |
| `transaksi.php` | Simpan / lihat / hapus transaksi (stok berkurang / dikembalikan) |
| `laporan.php` | Ringkasan, untung per produk & per satuan, untung harian |
| `upload.php` | Unggah / hapus foto produk (folder `uploads`) |
| `database.sql` | Skema 7 tabel + data contoh untuk diimpor di phpMyAdmin |

## Database MySQL `warung_dika` — 7 tabel

| # | Tabel | Isi | Operasi |
|---|-------|-----|---------|
| 1 | `pengguna` | akun pemilik & kasir | **C R U D** (menu Lainnya › Pengguna) |
| 2 | `kategori` | kategori produk (ikon, warna) | **C R U D** (Lainnya › Kategori) |
| 3 | `produk` | nama, foto, satuan dasar, kemasan, stok, modal per satuan dasar | **C R U D** (tab Produk) |
| 4 | `satuan_produk` | cara jual: nama, isi (satuan dasar), harga jual | **C R U D** (di form produk) |
| 5 | `stok_masuk` | kulakan: satuan beli, isi, jumlah, total harga | **C R U D** (Lainnya › Stok masuk) |
| 6 | `transaksi` | header penjualan: total, modal, laba, bayar, kembalian | C R D (kasir, riwayat) |
| 7 | `detail_transaksi` | baris penjualan per produk & satuan | C R (ikut transaksi) |

Relasi:

```
pengguna 1───* transaksi 1───* detail_transaksi *───1 produk
kategori 1───* produk 1───* satuan_produk
                     1───* stok_masuk
```

## Cara hitung untung

**Telur** — satuan dasar butir, kulakan 1 Peti isi 100 butir = Rp 200.000 → modal Rp 2.000 / butir.

| Satuan | Isi | Modal | Jual | Untung |
|--------|-----|-------|------|--------|
| 1 Butir | 1 butir | Rp 2.000 | Rp 3.000 | **Rp 1.000** |
| ½ Kg | 8 butir | Rp 16.000 | Rp 16.500 | **Rp 500** |
| 1 Kg | 16 butir | Rp 32.000 | Rp 32.500 | **Rp 500** |

**Kopi (kemasan bertingkat)** — satuan dasar sachet, 1 Renceng = 12 sachet, 1 Dus = 10 Renceng
→ 1 Dus = 120 sachet (dihitung otomatis). Kulakan 1 Dus Rp 156.000 → modal Rp 1.300 / sachet.

Setiap transaksi menyimpan snapshot modal & harga jual, sehingga dashboard bisa menampilkan untung
per produk lalu dipecah per satuan. Saat kulakan baru dicatat dengan harga berbeda, modal dihitung
ulang dengan **rata-rata tertimbang**.
