/// Semua teks yang dilihat pengguna.
abstract final class S {
  static const appName = 'StokWarung';
  static const sampleData = 'Data contoh';
  static const sampleNotice =
      'Data contoh. Layar ini belum tersambung, jadi belum menyimpan apa pun.';

  // Error
  static const loading = 'Memuat';
  static const retry = 'Coba lagi';
  static const offlineBar = 'Tanpa sinyal. Catatan tetap disimpan di HP.';
  static const refreshFailed = 'Gagal memperbarui.';
  static const needsSignal =
      'Tidak ada sinyal. Sambungkan internet, lalu coba lagi.';
  static const serverTrouble = 'Ada gangguan. Coba lagi sebentar lagi.';
  static String reportCode(String id) => 'Kode laporan: $id';
  static const checkInput = 'Periksa lagi isian yang ditandai.';
  static const wrongCredentials = 'Nomor HP atau PIN salah';
  static const wrongPin = 'PIN sekarang salah';
  static const sessionExpired = 'Sesi Anda sudah berakhir. Silakan masuk lagi.';
  static const accountInactive = 'Akun ini dinonaktifkan oleh pemilik warung.';
  static const ownerOnly = 'Hanya pemilik yang bisa melakukan ini';
  static const phoneTaken = 'Nomor ini sudah terdaftar. Silakan masuk.';
  static const notFound = 'Data ini sudah tidak ada. Coba segarkan daftar.';
  static String lockedFor(int minutes) =>
      'Terlalu banyak salah PIN. Coba lagi dalam $minutes menit.';
  static String tooManyRequests(int seconds) =>
      'Terlalu sering mencoba. Tunggu $seconds detik.';
  static const productHasStock =
      'Stok masih ada. Habiskan atau catat Rusak/Susut dulu, baru arsipkan.';
  static const productInOpname =
      'Barang ini sedang dihitung di Stok Opname. Selesaikan dulu.';
  static const unitInUse =
      'Isi satuan yang sudah pernah dipakai tidak bisa diubah. '
      'Arsipkan, lalu buat satuan baru.';
  static const fileTooLarge = 'Foto terlalu besar. Pilih foto lain.';
  static const fileUnsupported = 'Pakai foto JPEG, PNG, atau WebP.';
  static const updateTitle = 'Perbarui aplikasi';
  static const updateMessage =
      'Versi ini sudah tidak didukung. Pasang versi terbaru untuk melanjutkan.';

  // Validasi
  static const errWarungName = 'Isi nama warung';
  static const errName = 'Isi nama Anda';
  static const errPhone = 'Nomor HP belum benar';
  static const errPinLength = 'PIN harus 6 angka';
  static const errPinWeak =
      'PIN terlalu mudah ditebak. Hindari 123456 atau 111111';
  static const errPinRepeat = 'PIN tidak sama';
  static const errPinSame = 'PIN baru harus berbeda dari PIN lama';
  static const errProductName = 'Isi nama barang';
  static const errPrice = 'Isi harga jual';
  static const errStock = 'Angka stok belum benar';
  static const errCost = 'Isi total modal supaya laba bisa dihitung';
  static const errUnitName = 'Isi nama satuan';
  static const errUnitTaken = 'Nama satuan sudah dipakai';
  static const errFactor = 'Isi harus lebih dari 0';
  static const errBarcode = 'Barcode 4–32 huruf atau angka';
  static const errCategoryName = 'Isi nama kategori';
  static const nameTaken = 'Nama ini sudah dipakai';
  static const productTaken = 'Barang ini sudah ada';
  static String barcodeTaken(String name) => 'Barcode dipakai oleh $name';

  // Umum
  static const save = 'Simpan';
  static const saved = 'Tersimpan';
  static String savedAmount(String amount) => 'Tersimpan $amount';
  static const undo = 'Batalkan';
  static const cancel = 'Batal';
  static const close = 'Tutup';
  static const next = 'Lanjut';
  static const finish = 'Selesai';
  static const add = 'Tambah';
  static const edit = 'Ubah';
  static const delete = 'Hapus';
  static const deleted = 'Dihapus';
  static const all = 'Semua';
  static const total = 'Total';
  static const quantity = 'Jumlah';
  static const reason = 'Alasan';
  static const noteOptional = 'Catatan (boleh kosong)';
  static const noteRequired = 'Catatan (wajib diisi)';
  static const moneyPrefix = 'Rp ';
  static const hiddenMoney = 'Rp•••••';
  static const hideMoney = 'Sembunyikan angka uang';
  static const showMoney = 'Tampilkan angka uang';
  static const decrease = 'Kurangi';
  static const increase = 'Tambah';
  static String days(int count) => '$count hari';
  static String removeItem(String name) => 'Hapus $name';

  // Navigasi bawah
  static const navHome = 'Beranda';
  static const navProducts = 'Barang';
  static const navRecord = 'Catat';
  static const navHistory = 'Riwayat';
  static const navMore = 'Lainnya';

  // Lembar Catat
  static const recordTitle = 'Catat apa?';
  static const recordSell = 'Jual';
  static const recordPurchase = 'Barang Masuk';
  static const recordWaste = 'Rusak/Susut';
  static const recordDebtPayment = 'Bayar Kasbon';

  // Akun
  static const welcomeTagline =
      'Catat stok dan kasbon warung, tetap jalan tanpa sinyal.';
  static const registerWarung = 'Daftar Warung';
  static const login = 'Masuk';
  static const logout = 'Keluar';
  static const phone = 'Nomor HP';
  static const phoneOptional = 'Nomor HP (boleh kosong)';
  static const phoneHint = '0812 3456 7890';
  static const pin = 'PIN 6 angka';
  static const createPin = 'Buat PIN 6 angka';
  static const repeatPin = 'Ulangi PIN';
  static const currentPin = 'PIN sekarang';
  static const newPin = 'PIN baru';
  static const changePin = 'Ganti PIN';
  static const changePinNote =
      'Setelah PIN diganti, HP lain yang memakai akun ini harus masuk lagi.';
  static const forgotPin = 'Lupa PIN?';
  static const forgotPinHelp =
      'Penjaga: minta pemilik warung mengganti PIN Anda.\n\n'
      'Pemilik: hubungi bantuan StokWarung.';
  static String registerStep(int step) => 'Langkah $step dari 2';
  static const finishRegister = 'Daftar';
  static const warungName = 'Nama warung';
  static const warungNameHint = 'Warung Bu Sri';
  static const ownerName = 'Nama Anda';
  static const timezone = 'Zona waktu';
  static const timezones = ['WIB', 'WITA', 'WIT'];
  static const checkPhone =
      'Periksa sekali lagi. Nomor ini dipakai untuk masuk dan kalau PIN lupa.';

  // Beranda
  static const salesToday = 'Penjualan hari ini';
  static const mySalesToday = 'Penjualan saya hari ini';
  static String salesVsYesterday(int count) => '$count transaksi · kemarin';
  static const cashIn = 'Uang masuk';
  static const newDebt = 'Kasbon baru';
  static const grossProfit = 'Laba kotor';
  static const needsAttention = 'Perlu perhatian';
  static String expiredCount(int count) => '$count lewat tanggal';
  static String expiringCount(int count) => '$count harus segera dijual';
  static String outOrLowCount(int count) => '$count habis atau menipis';
  static String customerCount(int count) => '$count pelanggan';
  static String pendingRecords(int count) => '$count catatan menunggu sinyal';

  // Barang
  /// `1 ons`, tetapi `¼ kg` tanpa angka 1 supaya tidak terbaca 1¼.
  static String _one(String unit) =>
      unit.startsWith(RegExp('[a-zA-Z]')) ? '1 $unit' : unit;
  static const searchProduct = 'Cari barang';
  static const noProductFound = 'Barang tidak ditemukan.';
  static const stockOut = 'Habis';
  static const stockLow = 'Menipis';
  static String daysLeft(int days) => switch (days) {
    < 0 => 'Lewat ${-days} hari',
    0 => 'Hari terakhir',
    _ => 'Sisa $days hari',
  };
  static String receivedAgo(int days) =>
      days == 0 ? 'Masuk hari ini' : 'Masuk $days hari lalu';
  static const currentStock = 'Stok sekarang';
  static const damaged = 'Rusak';
  static const unitsAndPrices = 'Satuan dan harga';
  static String unitEquals(String unit, String factor, String base) =>
      '${_one(unit)} = $factor $base';
  static String profitAbout(String amount) => 'Laba kira-kira $amount';
  static const averageCost = 'Modal rata-rata';
  static const stockHistory = 'Riwayat stok';
  static const archive = 'Arsipkan';
  static const archived = 'Diarsipkan';
  static const archiveConfirm =
      'Barang tidak tampil lagi di daftar. Riwayatnya tetap ada.';
  static const restore = 'Aktifkan lagi';
  static const open = 'Buka';
  static const noProducts = 'Belum ada barang.';
  static const addFirstProduct = 'Tambah barang';
  static const firstProducts =
      'Mulai dengan menambahkan 5 barang yang paling laku';
  static String movementType(String type) => switch (type) {
    'OPENING' => 'Stok awal',
    'PURCHASE' => recordPurchase,
    'SALE' => typeSale,
    'WASTE' => recordWaste,
    _ => 'Penyesuaian',
  };
  static String reversalOf(String type) => 'Batal: $type';
  static String balanceIs(String qty) => 'sisa $qty';
  static const noMovements = 'Belum ada riwayat stok.';
  static String expiresOn(String date) => 'Jual sebelum $date';

  // Form Barang
  static const newProduct = 'Barang baru';
  static const editProduct = 'Ubah barang';
  static const kind = 'Jenis';
  static const kindFresh = 'Segar';
  static const kindPackaged = 'Kemasan';
  static const productName = 'Nama barang';
  static const productNameHint = 'Cabai Rawit';
  static const countedIn = 'Dihitung dalam';
  static const commonUnits = ['kg', 'ikat', 'buah', 'pcs'];
  static String pricePer(String unit) => 'Harga jual per $unit';
  static const stockNow = 'Stok sekarang';
  static const totalCost = 'Total modal';
  static const freshForDays = 'Tahan segar berapa hari?';
  static const moreSettings = 'Pengaturan lain';
  static const moreSettingsHint =
      'Kategori, foto, barcode, satuan lain, batas menipis';
  static const category = 'Kategori';
  static const addPhoto = 'Tambah foto';
  static const barcodeOptional = 'Barcode (boleh kosong)';
  static const sellPrice = 'Harga jual';
  static const cameraFailed =
      'Foto tidak bisa diambil. Periksa izin kamera di pengaturan HP.';
  static const lowStockLimit = 'Beri tahu kalau stok tinggal';
  static const otherUnits = 'Satuan lain';
  static const addUnit = 'Tambah satuan';
  static const editUnit = 'Ubah satuan';
  static const archiveUnit = 'Arsipkan satuan';
  static const unitName = 'Nama satuan';
  static String unitContains(String base) => 'Isi berapa $base?';
  static const otherUnitChip = '+ lain';
  static const changePhoto = 'Ganti foto';
  static const removePhoto = 'Hapus foto';
  static const takePhoto = 'Ambil foto';
  static const pickPhoto = 'Pilih dari galeri';
  static const photoFailed = 'Barang tersimpan, tetapi foto gagal diunggah.';
  static const discardTitle = 'Buang perubahan?';
  static const discardMessage = 'Yang sudah Anda isi belum disimpan.';
  static String unitSentence(
    String unit,
    String factor,
    String base,
    String price,
  ) => '${_one(unit)} isi $factor $base, dijual $price';
  static String belowCost(String cost) =>
      'Harga jual lebih rendah dari modal ($cost). Yakin?';

  // Pemindai
  static const scanBarcode = 'Pindai barcode';
  static const scanDenied =
      'Kamera tidak bisa dipakai. Ketik angka barcode di bawah, '
      'atau izinkan kamera di pengaturan HP.';
  static const unknownBarcode = 'Barang belum terdaftar';
  static const use = 'Pakai';
  static const scanHint = 'Arahkan kamera ke barcode barang.';
  static const typeBarcode = 'Ketik angka barcode';

  // Jual
  static const oftenSold = 'Sering dijual';
  static const cartEmpty = 'Ketuk barang untuk mulai menjual.';
  static String stockIs(String stock) => 'Stok $stock';
  static const byMoney = 'Beli berapa Rp';
  static const byWeight = 'Berat';
  static const byCount = 'Jumlah';
  static const keyDelete = 'Hapus angka';
  static const nominalTooSmall = 'Nominal terlalu kecil untuk harga ini';
  static String priceIs(String price) => 'Harga $price';

  // Lembar Kasbon
  static const searchOrTypeName = 'Cari atau tulis nama';
  static const oftenInDebt = 'Sering kasbon';
  static String addNamed(String name) => 'Tambah $name';
  static const chooseDebtor = 'Pilih siapa yang kasbon';
  static const debtNow = 'Kasbon sekarang';
  static const paidNow = 'Dibayar sekarang';
  static const paidTooMuch = 'Lebih dari total belanja';
  static const becomes = 'Menjadi';
  static String overLimit(String name, String after, String limit) =>
      'Kasbon $name jadi $after, batasnya $limit';
  static const saveDebt = 'Simpan kasbon';
  static String savedDebt(String amount, String name) =>
      'Tersimpan. Kasbon $amount · $name';

  // Barang Masuk
  static const totalPurchase = 'Total belanja';
  static const addItem = 'Tambah barang';
  static const supplierOptional = 'Supplier (boleh kosong)';
  static const supplierHint = 'Pak Hadi Sayur';
  static const totalBuyPrice = 'Total harga beli';
  static String costPer(String cost, String unit) => '= $cost/$unit';
  static String costPerWithPrevious(String cost, String unit, String before) =>
      '= $cost/$unit, modal sebelumnya $before';
  static String sellBefore(String date) => 'Jual sebelum $date';
  static const expiryOptional = 'Tanggal kedaluwarsa (boleh kosong)';

  // Rusak/Susut
  static const chooseProduct = 'Pilih barang';
  static const reasonRotten = 'Busuk/layu';
  static const reasonDamaged = 'Rusak';
  static const reasonExpired = 'Kedaluwarsa';
  static const reasonShrinkage = 'Susut timbangan';
  static const reasonOwnUse = 'Dipakai sendiri';
  static const reasonOther = 'Lainnya';

  // Riwayat
  static const typeSale = 'Penjualan';
  static const noRecords = 'Belum ada catatan.';
  static String andOthers(int count) => ' +$count lainnya';
  static String salesOfDay(String amount) => 'Jual $amount';
  static String debtOf(String amount, String name) => 'Kasbon $amount · $name';
  static const waitingSignal = 'Menunggu sinyal';
  static const voided = 'Dibatalkan';
  static const voidRecord = 'Batalkan catatan';
  static const voidWhy = 'Kenapa dibatalkan?';
  static const voidReasons = ['Salah input', 'Pembeli batal', 'Lainnya'];
  static String returnMoney(String amount) =>
      'Kembalikan uang $amount ke pembeli.';
  static String recordedBy(String when, String name) => '$when · dicatat $name';
  static const items = 'Barang';
  static const customer = 'Pelanggan';
  static const paid = 'Dibayar';
  static const owed = 'Dikasbon';

  // Harga Hari Ini
  static const pricesTitle = 'Harga Hari Ini';
  static String costIs(String cost) => 'Modal $cost';
  static const isBelowCost = 'Di bawah modal';
  static String profitPer(String profit, String unit) => 'Laba $profit/$unit';
  static String previously(String price) => 'Sebelumnya $price';
  static String saveChanges(int count) =>
      count == 0 ? 'Belum ada perubahan' : 'Simpan $count perubahan';

  // Segera Jual
  static const expiringTitle = 'Segera Jual';
  static const groupExpired = 'Lewat tanggal';
  static const groupToday = 'Hari ini';
  static const groupTomorrow = 'Besok';
  static const groupSoon = 'Beberapa hari lagi';
  static String remaining(String stock) => 'sisa $stock';
  static const lowerPrice = 'Turunkan harga';
  static const discard = 'Buang';

  // Daftar Belanja
  static const restockTitle = 'Daftar Belanja';
  static const groupRunsOut = 'Segera habis';
  static String restockInfo(String stock, String daily) =>
      'Sisa $stock · laku $daily/hari';
  static const addOtherItem = 'Tambah barang lain';
  static const sendWhatsapp = 'Kirim ke WhatsApp';
  static const shareOpens = 'Menu bagikan akan terbuka di sini';
  static const shoppingDone = 'Belanja selesai';

  // Stok Opname
  static const opnameTitle = 'Stok Opname';
  static const opnameReminder =
      'Pastikan HP penjaga sudah tersambung internet sebelum menghitung.';
  static const countedQty = 'Jumlah di rak';
  static const countFirst = 'Isi dulu, baru stok tercatat ditampilkan.';
  static String countMatches(String stock) => 'Tercatat $stock · cocok';
  static String countDiffers(String stock, bool isLess, String diff) =>
      'Tercatat $stock · ${isLess ? 'kurang' : 'lebih'} $diff';
  static String itemsDiffer(int count) => '$count barang berselisih';
  static const finishOpname = 'Selesaikan opname?';
  static String opnameConfirm(int count) =>
      'Stok $count barang akan disesuaikan. Tidak bisa dibatalkan.';

  // Laporan
  static const reportsTitle = 'Laporan';
  static const reportRanges = [
    'Hari ini',
    '7 hari',
    '30 hari',
    'Pilih tanggal',
  ];
  static const reportSorts = ['Omzet', 'Laba', 'Terbuang'];
  static const revenue = 'Omzet';
  static const cashDiffers = 'Selisihnya karena ada kasbon.';
  static const salesPerDay = 'Omzet per hari';
  static const losses = 'Kerugian';
  static const opnameDifference = 'Selisih opname';
  static const debtWrittenOff = 'Utang dihapus';
  static const profitAfterLoss = 'Laba setelah kerugian';
  static const notDeducted = 'Belum dikurangi listrik, sewa, dan gaji.';
  static const topProducts = 'Barang teratas';

  // Kasbon
  static const debtsTitle = 'Kasbon';
  static const totalUnpaid = 'Total belum dibayar';
  static String peopleCount(int count) => '$count orang';
  static const searchCustomer = 'Cari pelanggan';
  static const noCustomerFound = 'Pelanggan tidak ditemukan.';
  static const sortOldest = 'Terlama';
  static const sortLargest = 'Terbesar';
  static String sinceDays(int days) => 'sejak $days hari lalu';
  static String lastPaid(String date) => 'terakhir bayar: $date';
  static String pastLimit(String limit) => 'Lewat batas $limit';
  static String deposit(String amount) => 'Titip $amount';
  static const depositLabel = 'Titipan';
  static const settled = 'Lunas';
  static const debtLeft = 'Sisa kasbon';
  static const pay = 'Bayar';
  static const remindWhatsapp = 'Ingatkan WA';
  static String reminder(String name, String warung, String amount) =>
      'Halo $name, sekadar mengingatkan catatan kasbon di $warung $amount. '
      'Terima kasih 🙏';
  static const debtBook = 'Buku kasbon';
  static String lineInfo(String when, String balance) =>
      '$when · sisa $balance';
  static const customerActions = [
    'Ubah data',
    'Atur batas',
    'Tambah utang lama',
    'Hapus utang',
    'Arsipkan',
  ];
  static const newCustomer = 'Pelanggan baru';
  static const customerName = 'Nama pelanggan';
  static const customerNote = 'Ciri (boleh kosong)';
  static const customerNoteHint = 'Rumah cat hijau';
  static const debtLimit = 'Batas kasbon';
  static const debtLimitHint = 'Kosongkan jika tanpa batas';
  static const payAmount = 'Jumlah bayar';
  static String payAll(String amount) => 'Lunas $amount';
  static const left = 'Sisa';
  static String overpaid(String amount) =>
      'Lebih $amount dari sisa kasbon. Kelebihannya disimpan sebagai titipan.';

  // Belum Terkirim
  static const outboxTitle = 'Belum Terkirim';
  static const offlineNote = 'Tanpa sinyal. Catatan tetap disimpan di HP.';
  static const needsCheck = 'Perlu dicek';
  static const sampleFailedTitle = 'Teh Celup · 2 pcs';
  static const sampleFailedAmount = 'Rp16.000';
  static const sampleFailedReason = 'Barang ini sudah diarsipkan pemilik';
  static const fix = 'Perbaiki';

  // Lainnya, karyawan, pengaturan
  static const logoutTitle = 'Keluar dari akun?';
  static const logoutConfirm =
      'Data warung di HP ini dihapus. Yang sudah tersimpan di server tetap aman.';
  static const newCategory = 'Kategori baru';
  static const editCategory = 'Ubah kategori';
  static const categoryName = 'Nama kategori';
  static const deleteCategoryTitle = 'Hapus kategori?';
  static String deleteCategoryMessage(int count) => count == 0
      ? 'Kategori ini tidak dipakai barang apa pun.'
      : '$count barang di dalamnya menjadi tanpa kategori.';
  static const noCategories = 'Belum ada kategori.';
  static const mustChangePin =
      'PIN Anda masih sementara. Buat PIN baru untuk melanjutkan.';
  static const help = 'Bantuan';
  static const staffTitle = 'Karyawan';
  static const addStaff = 'Tambah karyawan';
  static const owner = 'Pemilik';
  static const staffMember = 'Penjaga';
  static const inactive = 'Nonaktif';
  static const resetPin = 'Reset PIN';
  static const deactivate = 'Nonaktifkan';
  static const activate = 'Aktifkan';
  static const settingsTitle = 'Pengaturan';
  static const address = 'Alamat';
  static const staffPermissions = 'Izin penjaga';
  static const staffCanPurchase = 'Penjaga boleh mencatat barang masuk';
  static const staffCanChangePrice =
      'Penjaga boleh mengubah harga saat menjual';
  static const staffCanGiveCredit = 'Penjaga boleh memberi kasbon';
  static const alerts = 'Peringatan';
  static const expiryAlert = 'Ingatkan barang kemasan sebelum kedaluwarsa';
  static const dawnReminder = 'Pengingat belanja subuh';
  static const dawnReminderTime = 'Setiap hari pukul 04.30';
  static const categoriesTitle = 'Kategori';
  static String productCount(int count) => '$count barang';
  static const suppliersTitle = 'Supplier';
}
