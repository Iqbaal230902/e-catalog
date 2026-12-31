/// Alamat rute dari prd-frontend.md bagian 3.
abstract final class Routes {
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const changePin = '/change-pin';
  static const update = '/update';

  static const home = '/home';
  static const products = '/products';
  static const history = '/history';
  static const more = '/more';

  static const newProduct = '/products/new';
  static String newProductWith(String barcode) =>
      '$newProduct?barcode=${Uri.encodeQueryComponent(barcode)}';
  static String product(String id) => '/products/$id';
  static String editProduct(String id) => '/products/$id/edit';
  static const scan = '/scan';
  static const prices = '/prices';
  static const sell = '/sell';
  static const purchase = '/purchase';
  static const waste = '/waste';
  static String record(String id) => '/history/$id';
  static const debts = '/debts';
  static const chooseDebtor = '/debts?bayar=ya';
  static const importDebts = '/debts/import';
  static String customer(String id) => '/debts/$id';
  static String payDebt(String id) => '/debts/$id/pay';
  static const restock = '/restock';
  static const expiring = '/expiring';
  static const opname = '/opname';
  static const reports = '/reports';
  static const outbox = '/outbox';
  static const notices = '/notifications';
  static const settings = '/settings';
  static const staff = '/staff';
  static const categories = '/categories';
  static const suppliers = '/suppliers';

  /// Dibuka langsung oleh penjaga → diarahkan ke Beranda.
  static bool isOwnerOnly(String path) =>
      const {
        newProduct,
        importDebts,
        prices,
        opname,
        reports,
        settings,
        staff,
        categories,
        suppliers,
      }.contains(path) ||
      path.endsWith('/edit');
}
