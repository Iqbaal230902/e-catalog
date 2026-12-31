/// Semua teks yang dilihat pengguna.
abstract final class S {
  static const appName = 'StokWarung';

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

  static const licenses = 'Lisensi dan sumber foto';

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
  static const welcome = 'Selamat datang!';
  static const loginToContinue = 'Masuk untuk melanjutkan';
  static const noAccount = 'Belum punya akun?';
  static const showPin = 'Tampilkan PIN';
  static const hidePin = 'Sembunyikan PIN';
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
  static String hello(String name) => 'Halo, $name!';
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
  static String stockOf(String qty) => 'Stok $qty';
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
  static String wasteReason(String code) => switch (code) {
    'ROTTEN' => 'Busuk/layu',
    'DAMAGED' => 'Rusak',
    'EXPIRED' => 'Kedaluwarsa',
    'SHRINKAGE' => 'Susut timbangan',
    'OWN_USE' => 'Dipakai sendiri',
    _ => 'Lainnya',
  };
  static String savedWaste(String what) => 'Tersimpan. $what dibuang';
  static const errNote = 'Tulis alasannya di catatan';

  // Riwayat
  static const typeSale = 'Penjualan';
  static const noRecords = 'Belum ada catatan.';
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
  static const shoppingDone = 'Belanja selesai';

  // Stok Opname
  static const opnameTitle = 'Stok Opname';
  static const opnameReminder =
      'Pastikan HP penjaga sudah tersambung internet sebelum menghitung.';
  static String countedQty(String unit) => 'Jumlah di rak ($unit)';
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
  static const seeRecap = 'Lihat rekap laba';
  static const profitRecap = 'Rekap laba kotor';
  static const comparing = 'Membandingkan…';
  static const profitSame = 'Laba sama seperti sebelumnya';
  static String profitUp(String amount) => 'Laba naik $amount';
  static String profitDown(String amount) => 'Laba turun $amount';
  static String previousProfit(int days, String amount) =>
      days == 1 ? 'Sehari sebelumnya $amount' : '$days hari sebelumnya $amount';
  static String nothingToCompare(int days) => days == 1
      ? 'Sehari sebelumnya tidak ada penjualan'
      : 'Belum ada penjualan di $days hari sebelumnya';
  static String profitYesterday(String amount) => 'Laba kemarin $amount';
  static String profitSoFar(String amount) =>
      'Hari ini sampai sekarang $amount';
  static const averageProfit = 'Rata-rata laba per hari jualan';
  static const bestDay = 'Hari paling untung';
  static String profitPerTenThousand(String amount) =>
      'Dari tiap penjualan Rp10.000, labanya sekitar $amount.';
  static String lossPerTenThousand(String amount) =>
      'Dari tiap penjualan Rp10.000, ruginya sekitar $amount.';
  static const chartPerDay = 'Grafik per hari';
  static const chartValues = ['Laba', 'Omzet'];
  static const profitDetails = 'Rincian laba';
  static const noSales = 'Tidak ada penjualan';
  static String revenueOf(String amount) => 'Omzet $amount';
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
  static const newCustomer = 'Pelanggan baru';
  static const customerName = 'Nama pelanggan';
  static const customerNote = 'Ciri (boleh kosong)';
  static const customerNoteHint = 'Rumah cat hijau';
  static const debtLimit = 'Batas kasbon';
  static const debtLimitHint = 'Kosongkan jika tanpa batas';
  static const payAmount = 'Jumlah bayar';
  static String payAll(String amount) => 'Lunas $amount';
  static const left = 'Sisa';
  static String overpaid(String amount) => 'Lebih $amount dari sisa kasbon.';

  // Belum Terkirim
  static const outboxTitle = 'Belum Terkirim';
  static const needsCheck = 'Perlu dicek';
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
  static const dawnReminderHint =
      'Hanya muncul kalau ada yang habis atau harus segera dijual';
  static const reminderClock = 'Jam pengingat';
  static const reminderTitle = 'Cek belanja hari ini';
  static String reminderBody(int low, int selling) => [
    if (low > 0) '$low barang habis atau menipis',
    if (selling > 0) '$selling harus segera dijual',
  ].join(', ');
  static const openingHours = 'Jam buka warung';
  static const opensAt = 'Buka';
  static const closesAt = 'Tutup';
  static const openDays = 'Hari buka';
  static const shortDays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const errHours = 'Jam tutup harus sesudah jam buka';
  static const errOpenDays = 'Pilih minimal satu hari buka';
  static const notifications = 'Notifikasi';
  static String unreadNotices(int count) => '$count notifikasi baru';
  static const noNotices = 'Belum ada notifikasi.';
  static String newNotice(String time) => 'Baru · $time';
  static const onThisPhoneOnly =
      'Jam buka dan notifikasi langsung tersimpan, dan hanya berlaku di HP ini.';
  static const attentionAlert = 'Barang perlu perhatian';
  static const attentionHint =
      'Saat barang menipis, habis, atau hampir lewat tanggal, selama jam buka';
  static const closingSummary = 'Rekap penjualan saat tutup';
  static String closingHint(String time) => 'Sekitar pukul $time di hari buka';
  static const allowOnTime = 'Izinkan tepat waktu';
  static const allowOnTimeHint =
      'Tanpa izin alarm, rekap bisa terlambat sampai satu jam';
  static String attentionTitle(int count) => '$count barang perlu perhatian';
  static const openToCheck = 'Buka aplikasi untuk memeriksanya.';
  static String andMore(int count) => '+$count lainnya';
  static const isOut = 'habis';
  static const isLow = 'menipis';
  static const isExpired = 'lewat tanggal';
  static const isExpiring = 'harus segera dijual';
  static const closingTitle = 'Warung sudah tutup';
  static String closingSales(String amount) => 'Penjualan hari ini $amount';
  static const closingEmpty = 'Belum ada penjualan tercatat hari ini.';
  static const closingUnknown =
      'Buka aplikasi untuk melihat penjualan hari ini.';
  static String asOf(String time) => 'Data pukul $time';
  static const categoriesTitle = 'Kategori';
  static String productCount(int count) => '$count barang';
  static const suppliersTitle = 'Supplier';

  // Menyimpan catatan
  static String savedOnPhone(String message) => '$message · di HP';
  static String dataFrom(String when) => 'Data terakhir: $when.';
  static const stockShort = 'Stok tercatat kurang';
  static String stockShortLine(String name, String available, String wanted) =>
      '$name: tercatat $available, dicatat $wanted';
  static const recordAnyway = 'Tetap catat';
  static const changeQty = 'Ubah jumlah';
  static const overLimitTitle = 'Melewati batas kasbon';
  static const owesAnyway = 'Tetap kasbon';
  static const changePaid = 'Ubah jumlah bayar';
  static const errQty = 'Isi jumlah';
  static const errBuyPrice = 'Isi total harga beli. Tulis 0 jika gratis';
  static const showMore = 'Tampilkan lagi';
  static const later = 'Nanti saja';

  // Penolakan server
  static String productArchived(String name) =>
      '$name sudah diarsipkan pemilik';
  static const customerArchived = 'Pelanggan ini sudah diarsipkan';
  static const customerHasBalance = 'Saldonya harus 0 dulu sebelum diarsipkan.';
  static const creditNotAllowed =
      'Pemilik tidak mengizinkan penjaga memberi kasbon';
  static const priceChanged = 'Harga berubah. Periksa lagi totalnya.';
  static const unitMismatch =
      'Satuan barang ini sudah berubah. Pilih lagi barangnya.';
  static const tooOldRecord = 'Catatan ini lebih dari 30 hari yang lalu';
  static const conflictRecord =
      'Catatan ini berbeda dari yang sudah tersimpan di server';
  static String amountExceedsDebt(String balance) =>
      'Melebihi sisa kasbon ($balance)';
  static const voidStockMoved =
      'Barang dari belanja ini sudah ada yang terjual, jadi tidak bisa '
      'dibatalkan. Hitung ulang stoknya lewat Stok Opname.';
  static const voidTooOld = 'Catatan ini sudah lewat batas waktu pembatalan.';
  static const voidWrongType = 'Catatan jenis ini tidak bisa dibatalkan.';
  static const recordTargetGone =
      'Barang atau pelanggannya tidak ditemukan di server';
  static const lastOwner = 'Harus ada minimal satu pemilik yang aktif.';
  static const opnameActive = 'Masih ada opname yang belum selesai.';
  static const opnameNotDraft = 'Opname ini sudah selesai atau dibatalkan.';
  static const opnameEmpty = 'Hitung minimal satu barang dulu.';

  // Tambahan layar Jual
  static const tooManyLines = 'Maksimal 100 barang per catatan';
  static String addedToCart(String name, String unit) => '$name +1 $unit';
  static const priceThisTime = 'Harga untuk catatan ini';
  static String didYouMean(String name) => 'Maksudnya $name?';

  // Tambahan Barang Masuk dan harga
  static const purchaseHint = 'Tambahkan barang yang baru dibeli.';
  static const costRose = 'Modal naik';
  static String costRoseMessage(int count) =>
      'Modal $count barang naik. Perbarui harga jual?';
  static const updatePrices = 'Perbarui harga';
  static String suggestPrice(String unit, String price) => '$unit jadi $price?';
  static String boughtFrom(String name) => 'Dari $name';

  // Tambahan Beranda dan Riwayat
  static String failedRecords(int count) => '$count catatan perlu dicek';
  static const allSafe = 'Semua stok aman.';
  static const chooseDates = 'Pilih tanggal';
  static const chooseStaff = 'Pilih karyawan';
  static String dateRange(String from, String to) => '$from – $to';
  static const oldDebt = 'Utang lama';

  // Tambahan Belum Terkirim
  static const sendNow = 'Kirim sekarang';
  static const outboxEmpty = 'Semua catatan sudah terkirim.';
  static String newCustomerNamed(String name) => 'Pelanggan baru · $name';
  static const discardRecordTitle = 'Hapus catatan ini?';
  static const discardRecordMessage =
      'Catatan yang dihapus tidak akan dikirim ke server.';
  static const cancelling = 'Sedang dibatalkan';
  static const cartInUse =
      'Selesaikan dulu keranjang yang sedang berjalan di layar Jual.';
  static String unsentOnLogout(int count) =>
      '$count catatan belum terkirim. Kirim dulu sebelum keluar.';
  static const logoutAndDelete = 'Keluar dan hapus';
  static String stillUnsent(int count) => '$count catatan masih belum terkirim';

  // Tambahan Kasbon
  static const errCustomerName = 'Isi nama pelanggan';
  static String savedCustomer(String name) => 'Tersimpan. $name';
  static String savedPayment(String name) => 'Pembayaran $name tersimpan';
  static String similarExists(String names) => 'Sudah ada yang mirip: $names';
  static const editData = 'Ubah data';
  static const editDataAndLimit = 'Ubah data dan batas';
  static const addOldDebt = 'Tambah utang lama';
  static const writeOff = 'Hapus utang';
  static const debtAmount = 'Jumlah utang';
  static const errDebtAmount = 'Isi jumlah utang';
  static const writeOffReason = 'Alasan (wajib diisi)';
  static const errWriteOffReason = 'Isi alasan menghapus utang';
  static String writeOffConfirm(String amount) =>
      'Utang $amount dianggap tidak akan dibayar dan dihitung sebagai kerugian.';
  static const archiveCustomerMessage =
      'Pelanggan tidak tampil lagi di daftar. Bukunya tetap ada.';
  static const needsPhone = 'Nomor HP pelanggan belum diisi pemilik.';
  static const openWhatsapp = 'Buka WhatsApp';
  static const whatsappFailed = 'WhatsApp tidak bisa dibuka di HP ini.';
  static const noDebtLines = 'Belum ada catatan kasbon.';
  static const noDebts =
      'Belum ada kasbon. Kasbon baru muncul di sini saat Anda menjual.';
  static String debtLineTitle(String kind, {required bool isReversal}) {
    final title = switch (kind) {
      'SALE' => typeSale,
      'PAYMENT' => pay,
      'OPENING' => oldDebt,
      _ => debtWrittenOff,
    };
    return isReversal ? reversalOf(title) : title;
  }

  static String settleExactly(String amount) => 'Lunasi pas $amount';
  static const keepAsDeposit = 'Simpan sebagai titipan';
  static const importBook = 'Pindahkan utang dari buku';
  static const importHint =
      'Tulis nama dan sisa utang tiap orang. Perlu sinyal.';
  static const addRow = 'Tambah baris';
  static String importedCustomers(int count) => '$count pelanggan dipindahkan';

  // Tambahan Segera Jual, Belanja, Opname, Laporan
  static const nothingExpiring = 'Tidak ada yang harus segera dijual.';
  static const nothingToBuy = 'Semua stok aman. Belum perlu belanja.';
  static const groupExtra = 'Tambahan';
  static const opnameIntro =
      'Hitung barang di rak, lalu stok di aplikasi disesuaikan.';
  static const startOpname = 'Mulai menghitung';
  static const outboxBeforeOpname =
      'Masih ada catatan yang belum terkirim. Kirim dulu sebelum menghitung.';
  static const opnameHistory = 'Opname sebelumnya';
  static const cancelOpname = 'Batalkan opname';
  static const cancelOpnameMessage =
      'Semua hitungan dibuang dan stok tidak berubah.';
  static const sendingCounts = 'Mengirim hitungan…';
  static const review = 'Periksa';
  static const reviewOpname = 'Periksa selisih';
  static const nothingDiffers = 'Semua cocok dengan catatan.';
  static const opnameDone = 'Opname selesai. Stok sudah disesuaikan.';
  static const noCategory = 'Tanpa kategori';
  static const rangeTooLong = 'Rentang maksimal 92 hari';
  static const noReport = 'Belum ada penjualan di rentang ini.';
  static const noTopProducts = 'Belum ada data.';
  static String salesCount(int count) => '$count transaksi';

  // Tambahan karyawan dan supplier
  static const staffName = 'Nama karyawan';
  static const errStaffName = 'Isi nama karyawan';
  static const temporaryPin = 'PIN sementara';
  static const temporaryPinHint =
      'Karyawan wajib mengganti PIN ini saat pertama masuk.';
  static const temporaryPinSaved =
      'Tersimpan. Beri tahu PIN sementaranya ke karyawan.';
  static const staffPhoneTaken = 'Nomor ini sudah dipakai akun lain';
  static const deactivateMessage =
      'Karyawan langsung keluar dan tidak bisa masuk lagi sampai diaktifkan.';
  static const newSupplier = 'Supplier baru';
  static const editSupplier = 'Ubah supplier';
  static const supplierName = 'Nama supplier';
  static const errSupplierName = 'Isi nama supplier';
  static const noSuppliers = 'Belum ada supplier.';
}
