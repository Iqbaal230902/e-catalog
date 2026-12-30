# CLAUDE.md — StokWarung

Aplikasi Android untuk mencatat stok dan kasbon warung kelontong dan sayur (UMKM). Pemakainya pemilik warung dan penjaga, sering memakai HP murah, sinyal putus-putus, dan satu tangan sambil melayani pembeli.

"StokWarung" adalah nama kerja, boleh diganti.

## Dokumen acuan

Baca yang relevan sebelum menulis kode. Kalau ada pertentangan, urutan dari yang paling kuat:

1. `schema.md`: tabel, relasi, aturan integritas data
2. `api-contract.md`: endpoint, payload, kode error
3. `docs/prd-backend.md`: logika bisnis, izin akses, validasi, edge case
4. `docs/prd-frontend.md`: alur layar, state UI, validasi form, wireframe

Perubahan model data atau endpoint **ditulis di dokumen dulu, baru di kode**, dalam commit yang sama.

## Tech stack

| Bagian | Pilihan |
|---|---|
| Mobile | Flutter stable 3.50+, Dart 3.14+, Android saja |
| UI | Material 3 lewat paket `material_ui` |
| State / navigasi | `flutter_riverpod` / `go_router` |
| HTTP / DB lokal | `dio` / `drift` (SQLite) |
| Lainnya | `flutter_secure_storage`, `mobile_scanner`, `image_picker`, `decimal`, `intl`, `uuid`, `workmanager`, `flutter_local_notifications`, `timezone`, `share_plus`, `url_launcher`, `fl_chart` |
| Backend | Node.js 24 LTS, TypeScript strict, ESM, Express 5 |
| Validasi / log | `zod` 4 / `pino` |
| ORM / DB | Prisma ORM **7.10.x** / MySQL 8.4 (InnoDB, `utf8mb4`) |
| Auth | `jose` (JWT), `argon2` (hash PIN) |
| Tes | `vitest` + `supertest` / `flutter_test` + `integration_test` |

### Jebakan versi

- **Prisma dikunci di v7.** Tag `latest` CLI `prisma` sudah v8, sedangkan `@prisma/client` masih v7. Pasang versi persis yang sama: `prisma@7.10.1`, `@prisma/client@7.10.1`, `@prisma/adapter-mariadb@7.10.1`. Jangan jalankan `npm i prisma@latest`.
- Prisma 7 wajib memakai driver adapter. Untuk MySQL: `PrismaMariaDb` dari `@prisma/adapter-mariadb`. URL database ada di `prisma7.config.ts`, bukan di `schema.prisma`.
- Client hasil generate ada di `backend/generated/prisma`. Impor dari sana, bukan dari `@prisma/client`. Folder ini tidak di-commit.
- `package:flutter/material.dart` **deprecated** sejak Flutter 3.50. Impor `package:material_ui/material_ui.dart`. Kalau ada paket pihak ketiga yang masih memakai versi lama, pakai `MaterialUiCompatibilityBridge`.

## Struktur repo

```
.
├── CLAUDE.md
├── schema.md
├── api-contract.md
├── docs/
│   ├── layar.md            # panduan layar, gambarnya di layar/
│   ├── prd-backend.md
│   └── prd-frontend.md
├── backend/
│   ├── prisma7.config.ts
│   ├── prisma/{schema.prisma,migrations/,seed.ts}
│   ├── src/
│   │   ├── app.ts, server.ts, env.ts
│   │   ├── lib/            # prisma, errors, money, qty, time
│   │   ├── middleware/     # auth, role, error-handler, rate-limit
│   │   └── modules/<fitur>/{routes,schema,service}.ts
│   └── tests/
└── mobile/
    └── lib/
        ├── core/           # theme, router, network, db, sync, format
        ├── shared/         # widget dipakai lintas fitur
        └── features/<fitur>/{data,domain,presentation}/
```

## Perintah

```bash
# Backend (dari backend/)
npm install
cp .env.example .env                          # sekali saja
docker compose up -d db                       # MySQL lokal, port host 3307
npx prisma migrate dev --name <nama>          # buat + terapkan migrasi
npx prisma generate                           # wajib setelah schema berubah
npx prisma db seed
npm run dev
npm run build && npm start
npm run lint && npm run typecheck && npm test # tes memakai MySQL di TEST_DATABASE_URL
npm run build && npm run check:stock          # periksa invarian I1–I8
npm run build && npm run admin:reset-pin -- <nomor HP pemilik>
npm run test:load                             # uji beban di TEST_DATABASE_URL, ±1 menit
npm run build && npm run db:backup            # ke BACKUP_DIR, disimpan 14 hari
RESTORE_DATABASE_URL=<kosong> npm run db:restore -- <file.sql.gz>
npx prisma migrate deploy                     # staging / production

# Mobile (dari mobile/). Versi Flutter dikunci di .fvmrc: jalankan lewat `fvm flutter` / `fvm dart`
flutter pub get
dart run build_runner build                   # wajib setelah tabel drift berubah; *.g.dart ikut di-commit
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
dart format . && flutter analyze && flutter test
flutter build appbundle --release --dart-define=API_BASE_URL=https://<domain>/api/v1
```

`10.0.2.2` adalah alamat komputer host dari emulator Android. Untuk HP fisik, pakai IP LAN komputer.

Skrip `dev`, `build`, `start`, `lint`, `typecheck`, `test` dibuat saat inisialisasi proyek.

## Aturan yang tidak boleh dilanggar

1. **Stok hanya berubah lewat `StockService`.** Tidak ada `UPDATE` langsung ke `Product.stockQty` atau `StockBatch.qtyRemaining` dari tempat lain.
2. **`StockMovement` hanya boleh ditambah.** Koreksi dilakukan dengan baris pembalik, bukan edit atau hapus.
3. **Setiap query memfilter `warungId` dari token**, tidak pernah dari body, query, atau URL.
4. **Jangan memakai `double` / `number` untuk qty dan harga modal.** Backend: `Prisma.Decimal`. Mobile: `Decimal`. Di JSON: string.
5. **Uang transaksi berupa integer Rupiah.** Tidak ada sen.
6. **Semua transaksi stok dan catatan kasbon membawa `clientRef`** (UUID) supaya aman dikirim ulang.
7. **Harga modal dan laba tidak dikirim ke STAFF.** Penyaringan di backend, bukan hanya disembunyikan di UI.
8. **Saldo kasbon hanya berubah lewat `DebtService`.** `DebtEntry` hanya boleh ditambah, sama seperti `StockMovement`.
9. Jangan mencatat PIN, token, header `Authorization`, atau data pelanggan ke log.

## Konvensi kode

**Umum**
- Kode, nama tabel, dan nama field: Inggris. Teks yang dilihat pengguna: Indonesia.
- Waktu disimpan dan dikirim dalam UTC (ISO 8601). Batas hari mengikuti `Warung.timezone`.
- Commit: Conventional Commits, misalnya `feat(sales): input penjualan per nominal`.

**Backend**
- `routes` hanya mengurus HTTP, `service` berisi logika bisnis. Prisma tidak dipanggil dari `routes`.
- Semua input lewat skema Zod. Object memakai `z.strictObject`.
- Lempar `AppError(code, httpStatus, details)`. Daftar kode ada di `api-contract.md`.
- Raw SQL hanya untuk penguncian baris dan laporan, selalu lewat tagged template `$queryRaw`.
- File `kebab-case.ts`, tipe `PascalCase`, fungsi `camelCase`.

**Flutter**
- Widget tidak memanggil `dio` atau `drift` langsung. Alurnya: widget → provider → repository.
- Warna, spasi, dan teks diambil dari theme. Tidak ada kode hex di dalam widget fitur.
- Semua teks UI ada di `core/strings.dart`.
- Format Rupiah dan qty hanya lewat `core/format/`.
- Setiap layar yang memuat data menangani: loading, kosong, error, offline, dan berisi.

## Definisi selesai

- Lint, typecheck/analyze, dan tes lolos.
- Logika stok, kasbon, uang, dan izin akses punya tes, termasuk edge case terkait di `docs/prd-backend.md`.
- Layar baru dicek di lebar 360 dp dan ukuran font sistem 130%.
- Dokumen acuan ikut diperbarui kalau perilakunya berubah.
