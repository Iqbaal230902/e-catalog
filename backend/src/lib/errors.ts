/** Pesan bawaan untuk kode di api-contract.md bagian 10. */
const MESSAGES: Record<string, string> = {
  VALIDATION_ERROR: 'Data belum lengkap atau belum benar',
  WEAK_PIN: 'PIN terlalu mudah ditebak',
  INVALID_CREDENTIALS: 'Nomor HP atau PIN salah',
  TOKEN_EXPIRED: 'Token kedaluwarsa',
  SESSION_EXPIRED: 'Sesi berakhir, silakan masuk lagi',
  ACCOUNT_INACTIVE: 'Akun dinonaktifkan pemilik warung',
  PIN_CHANGE_REQUIRED: 'Ganti PIN dulu',
  FORBIDDEN: 'Hanya pemilik yang bisa melakukan ini',
  NOT_FOUND: 'Data tidak ditemukan',
  PHONE_TAKEN: 'Nomor HP sudah terdaftar',
  DUPLICATE_NAME: 'Nama sudah dipakai',
  DUPLICATE_PRODUCT: 'Barang ini sudah ada',
  DUPLICATE_BARCODE: 'Barcode sudah dipakai barang lain',
  PRODUCT_HAS_STOCK: 'Stok barang harus 0 dulu',
  PRODUCT_IN_OPNAME: 'Barang sedang dihitung di stok opname',
  UNIT_IN_USE: 'Satuan sudah dipakai di transaksi',
  BASE_UNIT_LOCKED: 'Satuan dasar tidak bisa diubah',
  CREDIT_NOT_ALLOWED: 'Pemilik tidak mengizinkan penjaga memberi kasbon',
  PRICE_CHANGE_NOT_ALLOWED: 'Pemilik tidak mengizinkan penjaga mengubah harga',
  INSUFFICIENT_STOCK: 'Stok tidak cukup',
  DEBT_LIMIT_EXCEEDED: 'Melewati batas kasbon',
  AMOUNT_EXCEEDS_DEBT: 'Jumlah melebihi kasbon',
  CUSTOMER_HAS_BALANCE: 'Saldo pelanggan harus 0 dulu',
  CUSTOMER_ARCHIVED: 'Pelanggan ini sudah diarsipkan',
  PRODUCT_ARCHIVED: 'Barang ini sudah diarsipkan',
  UNIT_MISMATCH: 'Satuan tidak cocok dengan barangnya',
  OCCURRED_AT_TOO_OLD: 'Catatan lebih dari 30 hari tidak bisa disimpan',
  IDEMPOTENCY_CONFLICT: 'Catatan ini sudah pernah dikirim dengan isi berbeda',
  NOT_VOIDABLE: 'Catatan ini tidak bisa dibatalkan',
  OPNAME_ACTIVE: 'Masih ada stok opname yang belum selesai',
  OPNAME_NOT_DRAFT: 'Stok opname ini sudah ditutup',
  OPNAME_EMPTY: 'Hitung minimal satu barang',
  LAST_OWNER: 'Harus ada satu pemilik aktif',
  FILE_TOO_LARGE: 'Ukuran foto maksimal 2 MB',
  UNSUPPORTED_FILE: 'Foto harus JPEG, PNG, atau WebP',
  ACCOUNT_LOCKED: 'Terlalu banyak percobaan, coba lagi nanti',
  APP_OUTDATED: 'Perbarui aplikasi dulu',
  RATE_LIMITED: 'Terlalu banyak permintaan, coba lagi sebentar',
  INTERNAL_ERROR: 'Ada gangguan di server',
  SERVICE_UNAVAILABLE: 'Server sedang tidak bisa dihubungi',
};

/** Error yang aman ditampilkan ke klien. */
export class AppError extends Error {
  constructor(
    readonly code: string,
    readonly httpStatus: number,
    readonly details: Record<string, unknown> = {},
  ) {
    super(MESSAGES[code] ?? code);
    this.name = 'AppError';
  }
}

export const notFound = () => new AppError('NOT_FOUND', 404);

export const invalidFields = (fields: Record<string, string>) => new AppError('VALIDATION_ERROR', 400, { fields });
