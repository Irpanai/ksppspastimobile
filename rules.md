# Rules & Roadmap Integrasi Ekosistem Intirasolusi ↔ KSPPS PASTI ↔ Mobile Si Hijau

Dokumen ini menjadi acuan tunggal (*Single Source of Truth*) bagi seluruh pengembangan integrasi antara 3 aplikasi:
1. **Intirasolusi** (`C:\laragon\www\intirasolusi`) — **Sistem Utama** operasional bisnis (Gadai Konvensional & Syariah, Manajemen Cabang, FO, Nasabah Panel, Kas Cabang).
2. **KSPPS PASTI** (`C:\laragon\www\ksppspasti-git`) — **Sistem Pendukung Koperasi Syariah** (Keanggotaan Koperasi, Simpanan Pokok/Wajib/Sukarela, Sijaka, Pembukuan/Jurnal Koperasi, SHU).
3. **Mobile KSPPS "Si Hijau"** (`C:\laragon\www\mobilekspps`) — **Satu-satunya Aplikasi Mobile Nasabah** (menggantikan Mobile App Intirasolusi; ke depan fitur pinjaman/gadai Intirasolusi juga ditampilkan di aplikasi ini).

---

## 1. Aturan Bisnis Utama (*Core Business Rules*)

### 1.1 Posisi & Peran Sistem
- **Intirasolusi adalah Sistem Utama (Master Cabang & Operasional FO).**
- **KSPPS PASTI adalah Sistem Pendukung (Master Simpanan & Status Keanggotaan Koperasi).**
- **Aplikasi Mobile Intirasolusi dinonaktifkan/tidak digunakan.** Seluruh layanan mobile nasabah terpusat di **Mobile KSPPS (`mobilekspps` / Si Hijau)**.

### 1.2 Aturan Master Cabang & User FO
1. **Sumber Data Cabang:**
   - Tabel `branches` di Intirasolusi adalah sumber utama.
   - KSPPS PASTI wajib mengambil daftar cabang dari tabel `cabangs` (hasil sinkronisasi `BranchSyncService` berdasarkan `code` dan `external_id`), **bukan** lagi dari file `config/cabang.php`.
2. **Keterhubungan FO ke Cabang:**
   - Di KSPPS PASTI, setiap user dengan role `fo` memiliki `cabang_id` (FK ke `cabangs.id`).
   - Saat FO dibuat atau diedit di Intirasolusi (`UserController` / `UsersImport`), Intirasolusi otomatis mengirim `POST` ke KSPPS PASTI agar FO tersebut dapat langsung login ke KSPPS PASTI menggunakan **email dan password yang sama** serta terikat ke cabangnya.
   - Tidak perlu memaksa validasi jumlah cabang FO di form Intirasolusi (`UserRequest`); saat sinkronisasi ke KSPPS PASTI, gunakan **cabang aktif pertama** milik FO tersebut jika ada lebih dari satu (atau `null` jika belum ditugaskan).

### 1.3 Aturan Transaksi Gadai & Pengecekan Status Simpanan (*Gating*)
1. **Ruang Lingkup Transaksi yang Dibatasi:**
   - Pengecekan status keanggotaan KSPPS **HANYA berlaku** untuk produk **Syariah (`is_sharia = true`)**.
   - Transaksi konvensional (`is_sharia = false`) tetap berjalan normal tanpa wajib keanggotaan KSPPS.
2. **Jenis Transaksi yang Diblokir vs Diizinkan:**
   - **Diblokir jika status KSPPS != `aktif`:**
     - Pembuatan transaksi/akad gadai baru (`PawnTransactionController::store`).
     - Pengajuan gadai online baru & konversi pengajuan online menjadi transaksi (`PawnRequestController` / `PawnRequestDetail::convert`).
   - **Tetap Diizinkan walau status `menunggak` / belum `aktif`:**
     - Perpanjangan gadai (*extension*).
     - Pelunasan / tebus barang jaminan (*repayment* via `PawnRepaymentService`).
3. **Kriteria Lolos (*Eligibility*):**
   - Intirasolusi melakukan `GET` status simpanan ke KSPPS PASTI berdasarkan **NIK**.
   - Nasabah **boleh bertransaksi gadai syariah baru HANYA JIKA `status === 'aktif'`** (Simpanan Pokok Rp 15.000 lunas + tidak ada tunggakan Simpanan Wajib Rp 2.500/bulan).
   - Jika status `keluar`, transaksi ditolak dan nasabah diarahkan mengurus **reaktivasi lewat KSPPS PASTI** terlebih dahulu.

### 1.4 Aturan Pembayaran Simpanan Pokok & Wajib dari Intirasolusi
1. **Aliran Dana & Akuntansi:**
   - Pembayaran Simpanan Pokok & Wajib yang diproses FO di Intirasolusi **langsung masuk ke KSPPS PASTI** (menggunakan `SimpananService` + jurnal akuntansi KSPPS).
   - Dana simpanan **tidak dicatat** ke `BranchCashLedger` / kas cabang Intirasolusi.
   - Tidak perlu input metode/jenis pembayaran di payload simpanan (cukup nominal/daftar bulan & `reference_id`).
2. **Cakupan Pembayaran Wajib:**
   - FO di Intirasolusi dapat memproses pelunasan **Simpanan Pokok + tunggakan Wajib s/d bulan berjalan**, dan juga boleh menginputkan **pembayaran di muka sampai akhir tahun berjalan (`sampai_akhir_tahun`)** seperti fitur di web KSPPS PASTI.
3. **Idempotensi Wajib (`reference_id`) & Fallback Pencatat Jurnal (`created_by`):**
   - Setiap request `POST` pembayaran simpanan dari Intirasolusi wajib menyertakan `reference_id` unik (UUID / kode referensi transaksi).
   - KSPPS PASTI wajib mengecek `reference_id` sebelum menjalankan mutasi agar tidak terjadi pencatatan/saldo ganda jika terjadi *retry* atau *double click*.
   - Untuk kolom `created_by` pada `transaksi_simpanan` dan `jurnal_umums`: gunakan user FO KSPPS yang cocok emailnya; jika pemroses di Intirasolusi tidak memiliki akun FO di KSPPS (misal Manager/Superadmin Intirasolusi), gunakan **akun Superadmin KSPPS sebagai fallback** sambil mencatat nama petugas pemroses di kolom `keterangan`.

### 1.5 Aturan Sinkronisasi Bolak-Balik Nasabah/Anggota (Kunci: NIK)
Karena nasabah bisa mendaftar dari **Intirasolusi Panel (FO)** maupun dari **Mobile Si Hijau (KSPPS PASTI)**, sinkronisasi data nasabah bersifat **dua arah (bidirectional)** dengan **NIK (`nik` / `no_ktp`) sebagai kunci utama pencocokan (*Upsert Key*)**:
1. **Intirasolusi → KSPPS PASTI:**
   - Dipicu otomatis saat FO membuat atau mengedit nasabah di Panel (`Panel/CustomerController::store` & `update`).
   - Data wajib di tabel `anggota` KSPPS PASTI yang belum tersedia di Intirasolusi:
     - Kolom bertipe string (`tempat_lahir`, `alamat`, `no_telpon`, `agama`, `pekerjaan`, `provinsi`, `kabupaten_kota`, `kecamatan`, `kelurahan`) diisi `'-'` jika kosong.
     - Kolom `tanggal_lahir` di tabel `anggota` diubah menjadi **`nullable()`** agar tidak error jika `birth_date` kosong.
     - Kolom `jenis_kelamin` tetap `nullable` (konversi `'L'` → `'Laki-laki'`, `'P'` → `'Perempuan'`, kosong → `null`).
2. **KSPPS PASTI → Intirasolusi:**
   - Dipicu saat anggota mendaftar atau memperbarui profil lewat Mobile Si Hijau (`Api/AuthController`, `MemberProfileController`) atau web KSPPS (`AnggotaController`), maupun melalui tombol **Sinkronisasi Manual**.
   - Jika NIK **belum ada** di Intirasolusi: membuat `User` (role `customer`) + `Customer` baru di Intirasolusi berdasarkan NIK dan cabang (`cabangs.external_id` / `code`).
   - **Aturan Resolusi Konflik (*Last-Write-Wins* untuk Perubahan Harian):**
     - Jika terjadi perubahan data nasabah dari **Mobile Si Hijau / Web KSPPS**, data di **Intirasolusi** juga ikut diperbarui (nama, email jika tidak bentrok NIK lain, biodata, wilayah, cabang, rekening bank, serta **foto profil**), tanpa mengubah `nik`, `code`, maupun riwayat transaksi gadai.
     - Sebaliknya, perubahan dari **Intirasolusi** juga memperbarui biodata, email, cabang, rekening bank, dan **foto profil** di KSPPS PASTI (kolom koperasi inti `no_anggota`, `status`, dan `simpananBalance` tetap dipertahankan).
     - Sebelum mengganti `users.email` di kedua sistem, lakukan pengecekan apakah email baru tersebut tidak sedang dipakai oleh akun dengan NIK lain agar terhindar dari *SQL unique constraint error*.
3. **Penanganan File Foto:**
   - **Foto Profil (`profile_photo`):** Disinkronkan dua arah antara Intirasolusi (`profile_photos`) dan KSPPS PASTI (`users.profile_photo_path`).
   - **Foto KTP / Selfie KTP (`foto_ktp`/`selfie_photo`):** Tidak disalin antar-server untuk menghemat penyimpanan dan menjaga privasi.
4. **Anti Infinite Loop (*Ping-Pong Prevention*):**
   - Endpoint penerima internal (`/api/internal/...`) di kedua sistem **dilarang keras memicu webhook keluar kembali**. Outbound sync hanya dipicu dari aksi UI/Mobile aplikasi asal, atau menyertakan flag/context `withoutIntegrationSync`.

### 1.6 Aturan Tombol Sinkronisasi Manual (Khusus Superadmin)
1. **Di Web KSPPS PASTI:**
   - Disediakan **1 tombol Sinkronisasi** di halaman **Anggota** dan halaman **Kelola FO** (diletakkan di samping tombol **Export**).
   - Tombol ini hanya muncul dan dapat dieksekusi oleh role **`superadmin`** untuk menarik/menyamakan data terbaru dari Intirasolusi (dengan aturan Intirasolusi menang jika NIK sama tapi email/biodata berbeda).
2. **Di Panel Intirasolusi:**
   - Disediakan tombol **Sinkronisasi** di samping tombol **Tambah** pada halaman **Nasabah (`customers`)**, **Cabang (`branches`)**, dan **Pengguna (`users`)**.
   - Tombol ini hanya muncul dan dapat dieksekusi oleh role **`superadmin`** untuk mendorong/menyelaraskan data dari Intirasolusi ke KSPPS PASTI.

---

## 2. Aturan Teknis & Keamanan Komunikasi API

1. **Autentikasi Server-to-Server:**
   - Seluruh endpoint internal di KSPPS PASTI dan Intirasolusi wajib berada di balik middleware khusus yang memvalidasi header `X-Internal-Token` terhadap `env('INTERNAL_SYNC_TOKEN')` dengan `hash_equals()`.
   - Wajib logging request/response integrasi di channel log khusus (misal `storage/logs/integration.log`) tanpa mencatat plaintext password.
2. **Penanganan Password Sinkronisasi:**
   - Untuk user baru/ganti password: kirim password terenkripsi transport HTTPS atau hash Bcrypt yang kompatibel (pastikan KSPPS/Intirasolusi tidak melakukan *double-hash* jika menerima password hash Bcrypt yang diawali `$2y$` / `$2b$`).
3. **Penanganan Kegagalan Jaringan:**
   - **Endpoint `GET` Cek Status Simpanan & `POST` Bayar Simpanan:** Bersifat **synchronous** dengan timeout ketat (misal 5 detik). Jika server KSPPS tidak terjangkau, transaksi gadai syariah baru ditahan (fail-closed) atau pembayaran simpanan menampilkan pesan gagal yang jelas untuk dicoba ulang.
   - **Endpoint `POST` Sinkronisasi Master (FO & Nasabah):** Disarankan menggunakan mekanisme *non-blocking* / Queue Job dengan retry otomatis (plus fallback tombol manual *"Sinkronkan Sekarang"* di UI) agar operasional FO tidak terhenti jika ada gangguan jaringan sesaat.

---

## 3. Rancangan Kontrak API Internal

### A. Endpoint yang Disediakan KSPPS PASTI (Dipanggil Intirasolusi)

| Method | Endpoint | Fungsi | Catatan Kunci |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/internal/members/simpanan-status` | Cek status & tunggakan anggota | Query `?nik=...`. Return: `registered`, `eligible`, `status`, `is_pokok_paid`, `tunggakan_wajib`, `total_tunggakan_nominal`, `opsi_sampai_akhir_tahun`. |
| `POST` | `/api/internal/simpanan/pay` | Catat setoran Pokok & Wajib dari FO Intirasolusi | Payload: `nik`, `reference_id`, `bayar_pokok` (bool), `bayar_wajib` (bool), `sampai_akhir_tahun` (bool), `bulan_list` (opsional), `fo_email`/`fo_external_id`. Wajib idempoten by `reference_id`. |
| `POST` | `/api/internal/fo/sync` | Upsert akun User FO KSPPS | Payload: `external_id`, `name`, `email`, `password` (atau `password_hash`), `branch_code`, `is_active`. |
| `POST` | `/api/internal/members/sync` | Upsert akun User & Anggota KSPPS | Payload: `external_id`, `nik`, `name`, `email`, `password_hash`, `phone`, `birth_place`, `birth_date`, `gender`, `address`, nama wilayah, `branch_code`. |

### B. Endpoint yang Disediakan Intirasolusi (Dipanggil KSPPS PASTI)

| Method | Endpoint | Fungsi | Catatan Kunci |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/branches` | Sumber sinkronisasi master cabang | Sudah ada; pastikan dilindungi/konsisten dipakai `BranchSyncService`. |
| `GET` | `/api/internal/fo` | Tarik daftar user FO untuk tombol Sinkronisasi FO di KSPPS | Protected `VerifyInternalToken`; support pagination/batch. |
| `GET` | `/api/internal/customers` | Tarik daftar nasabah untuk tombol Sinkronisasi Anggota di KSPPS | Protected `VerifyInternalToken`; support pagination/batch (tanpa file foto). |
| `POST` | `/api/internal/customers/sync` | Upsert akun User & Customer dari KSPPS / Si Hijau | Payload: `external_id`, `nik`, `name`, `email`, `password_hash`, `phone`, `birth_place`, `birth_date`, `gender`, `address`, `province_name`, `city_name`, `district_name`, `village_name`, `branch_code` (tanpa file foto). |

---

## 4. Step-by-Step Pengembangan

### Fase 1 — Refactor Cabang & Struktur Database KSPPS PASTI (Fondasi)
1. **Migrasi Database `ksppspasti-git`:**
   - Tambah `cabang_id` (FK nullable ke `cabangs.id`), `external_id` (nullable, index), dan `is_active` (boolean default `true`) pada tabel `users`.
   - Ubah `anggota.tanggal_lahir` menjadi `nullable()`.
   - Tambah tabel/kolom pelacakan `reference_id` (unique nullable) pada `transaksi_simpanan` atau tabel log `integration_payment_logs` untuk idempotensi pembayaran dari Intirasolusi.
2. **Refactor `config('cabang.list')` → Model `Cabang`:**
   - Sinkronkan semua cabang dari Intirasolusi lewat `BranchSyncService`.
   - Ganti semua pemanggilan `config('cabang.list')` di `AnggotaController`, `DashboardController`, `BukuAnggotaController`, `ExportController`, `MonitoringPeriodeController`, `fo/member-create.blade.php`, dan `fo/anggota-edit.blade.php` menggunakan `Cabang::getList()` / query `Cabang`.
   - Pastikan `AnggotaController::store()` & `update()` menyimpan `cabang_id` sekaligus `cabang` (nama).
   - Untuk user login ber-role `fo`: kunci/isi otomatis cabang sesuai `auth()->user()->cabang_id`, dan blokir login jika `users.is_active === false`.

### Fase 2 — Middleware Keamanan & API Internal di KSPPS PASTI
1. Buat middleware `VerifyInternalToken` di `ksppspasti-git` dan daftarkan route group `prefix('internal')` di `routes/api.php`.
2. Implementasikan `InternalIntegrationController` (atau controller terpisah per domain):
   - `simpananStatus(Request $request)`: lookup `Anggota` by `no_ktp` (NIK), hitung `resolveEffectiveStatus()` & `getBulanTunggakan()`, hitung estimasi nominal Pokok (jika belum bayar) + Wajib tunggakan + opsi lunas sampai Desember.
   - `paySimpanan(Request $request)`: cek idempotensi `reference_id`; jalankan `SimpananService::setor()` (dengan flag bypass batas bulan FO agar tunggakan masa lalu & bayar s/d akhir tahun bisa diproses sekaligus) dalam `DB::transaction`; kembalikan status anggota terbaru (`aktif`).
   - `syncFo(Request $request)`: upsert `User` (role `fo`), ikat `cabang_id` dari `Cabang::where('code', $branchCode)->orWhere('external_id', $branchId)`, sinkronkan password & `is_active`.
   - `syncMember(Request $request)`: upsert `User` (role `member`) + `Anggota` berdasarkan `no_ktp`, isi string kosong dengan `'-'`, `tanggal_lahir` `null` jika kosong, status awal `nonaktif` jika baru.

### Fase 3 — Endpoint Penerima Customer, Endpoint Pull, & Service Client di Intirasolusi
1. Buat middleware `VerifyInternalToken` di `intirasolusi` (`INTERNAL_SYNC_TOKEN` yang sama di `.env`).
2. Buat endpoint di `intirasolusi`:
   - `POST /api/internal/customers/sync` untuk menerima data anggota baru/update dari KSPPS / Mobile Si Hijau (`upsert` `User` role `customer` + `Customer` by `nik`, resolve `branch_id` by `branch_code`, generate `username` & `code` `CST-...` jika baru, tanpa file foto).
   - `GET /api/internal/fo` & `GET /api/internal/customers` agar KSPPS PASTI dapat menarik data terbaru saat Superadmin menekan tombol Sinkronisasi Manual.
3. Buat `app/Services/KsppsIntegrationService.php` di `intirasolusi` dengan helper:
   - `checkSimpananStatus(string $nik)`
   - `paySimpanan(array $payload)`
   - `syncFo(User $user)`
   - `syncCustomer(Customer $customer)`
   - `syncAllBranchesToKspps()`, `syncAllFoToKspps()`, `syncAllCustomersToKspps()` (untuk tombol Sinkronisasi Superadmin)

### Fase 4 — Pemasangan Hook Sync, Tombol Superadmin, & Gating Transaksi di Intirasolusi
1. **Sync FO Otomatis:**
   - Hubungkan `Panel/UserController::store()` & `update()` (serta `UsersImport` jika role `fo`) untuk memanggil `syncFo` ke KSPPS Pasti (baik saat create, edit profil/password/cabang, maupun perubahan `is_active`).
2. **Sync Nasabah Otomatis:**
   - Hubungkan `Panel/CustomerController::store()` & `update()` untuk memanggil `syncCustomer` ke KSPPS Pasti.
3. **Tombol Sinkronisasi Manual (Khusus Role `superadmin`):**
   - Tambahkan tombol **Sinkronisasi** di samping tombol **Tambah** pada halaman **Nasabah (`panel.customers.index`)**, **Cabang (`panel.branches.index`)**, dan **Pengguna (`panel.users.index`)**.
4. **Gating Transaksi Gadai Syariah (`is_sharia = true`) + Pembayaran Simpanan di Panel FO:**
   - Di form & validasi `PawnTransactionController::store()` **dan** `PawnRequestDetail::convert()` (serta submit pengajuan online `PawnRequestController` jika relevan):
     - Jika `is_sharia == true`: panggil `checkSimpananStatus($customer->nik)`.
     - Jika `status !== 'aktif'`: tolak pembuatan transaksi.
     - Di UI FO pembuatan gadai syariah: tampilkan badge status KSPPS; jika `belum_aktif` atau `menunggak`, tampilkan panel/modal **"Bayar Simpanan KSPPS (Pokok / Wajib)"** (lengkap dengan opsi *"Bayar sampai akhir tahun"*) yang memanggil `paySimpanan` (dengan `reference_id` UUID). Setelah sukses & status menjadi `aktif`, FO bisa langsung melanjutkan akad gadai syariah.
     - Jika status `keluar`, tampilkan pesan untuk mengurus reaktivasi di KSPPS PASTI.
   - Pastikan `PawnRepaymentService` (perpanjangan & tebus/pelunasan) **tetap bebas** dari pemblokiran ini.

### Fase 5 — Sinkronisasi Arah Balik & Tombol Superadmin di KSPPS PASTI
1. Buat `IntiraIntegrationService` di `ksppspasti-git` (mencakup *push* anggota ke Intirasolusi serta *pull* batch FO & Nasabah dari `GET /api/internal/fo` dan `GET /api/internal/customers`).
2. Pasang trigger push ke `POST /api/internal/customers/sync` milik Intirasolusi pada:
   - Registrasi & daftar ulang anggota di Mobile Si Hijau (`Api/AuthController::register`).
   - Update profil anggota (`Api/MemberProfileController`).
   - Pembuatan/edit anggota langsung oleh FO di web KSPPS (`AnggotaController::store` & `update`).
3. Tambahkan **1 tombol Sinkronisasi (khusus `superadmin`)** di samping tombol **Export** pada halaman **Anggota** dan halaman **Kelola FO** di web KSPPS PASTI.
4. Pastikan request yang masuk lewat `/api/internal/members/sync` **tidak** memicu push balik ke Intirasolusi.

### Fase 6 — Migrasi Data Awal (*Backfill*) & Pengujian End-to-End
1. Buat Artisan command satu kali (idempoten) di kedua sistem:
   - `kspps:sync-branches` → sinkronkan seluruh 102+ cabang dari Intirasolusi ke KSPPS.
   - `intira:sync-all-fo` → kirim seluruh user `fo` aktif dari Intirasolusi ke KSPPS.
   - `intira:sync-all-customers` & `kspps:sync-all-members` → sinkronkan nasabah/anggota eksisting bolak-balik berbasis NIK.
2. Jalankan skenario uji lengkap:
   - Create/Edit/Nonaktifkan FO di Intirasolusi → tes login di KSPPS Pasti (cabang otomatis terkunci).
   - Daftar anggota di Mobile Si Hijau → cek masuk otomatis di daftar Customer Intirasolusi.
   - Daftar customer baru oleh FO di Panel Intirasolusi (termasuk yang `birth_date` kosong) → cek masuk di KSPPS Pasti dengan status `belum_aktif`.
   - Coba buat gadai konvensional (`is_sharia = false`) → lolos tanpa cek KSPPS.
   - Coba buat gadai syariah (`is_sharia = true`) saat belum aktif/menunggak → tertolak; lakukan bayar Pokok+Wajib (dan tes opsi s/d Desember + tes retry `reference_id` sama tidak double saldo) → status jadi `aktif` → gadai syariah berhasil dibuat.
   - Buat anggota `menunggak`, lalu tes perpanjangan & tebus barang di Intirasolusi → tetap diizinkan.

### Fase 7 — Tahap Lanjutan (*Future Milestone*: Fitur Gadai di Mobile Si Hijau)
- Setelah integrasi Intirasolusi ↔ KSPPS stabil, `mobilekspps` (Si Hijau) akan ditambahkan modul **Simulasi, Pengajuan, dan Pemantauan Gadai Syariah**, dengan memanfaatkan data nasabah yang sudah tersinkron by NIK antara KSPPS PASTI dan Intirasolusi.
