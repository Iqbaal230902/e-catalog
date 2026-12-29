import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:image_picker/image_picker.dart';

import '../../../shared/ui.dart';
import '../data/products_provider.dart';
import '../data/products_repository.dart';
import '../domain/product.dart';
import '../domain/product_input.dart';
import 'unit_sheet.dart';

class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({this.id, this.barcode, super.key});

  /// Kosong untuk barang baru.
  final String? id;

  /// Hasil pindai yang belum terdaftar.
  final String? barcode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    if (id == null) return _ProductForm(product: null, barcode: barcode);
    final product = ref.watch(productProvider(id));
    if (product == null) {
      return const AppPage(
        title: S.editProduct,
        children: [EmptyState(S.noProductFound)],
      );
    }
    return _ProductForm(product: product);
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({required this.product, this.barcode});

  final Product? product;
  final String? barcode;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  late bool _isFresh;
  late String _unit;
  late int _freshDays;
  late String _name;
  late int? _price;
  late String? _categoryId;
  late String _minStock;
  late final TextEditingController _barcode;
  String _qty = '';
  int? _cost;
  final List<UnitDraft> _units = [];
  String? _photoPath;
  bool _removePhoto = false;

  bool _isBusy = false;
  bool _isDirty = false;
  Map<String, String> _errors = const {};
  ApiException? _failure;

  bool get _isNew => widget.product == null;
  ProductsRepository get _repository => ref.read(productsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _isFresh = product?.isFresh ?? widget.barcode == null;
    _unit = product?.base.name ?? (_isFresh ? 'kg' : 'pcs');
    _freshDays = product?.freshDays ?? 3;
    _name = product?.name ?? '';
    _price = product?.base.price;
    _categoryId = product?.categoryId;
    _minStock = product == null ? '' : editableQty(product.minStock);
    _barcode = TextEditingController(
      text: product?.base.barcode ?? widget.barcode,
    );
  }

  @override
  void dispose() {
    _barcode.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) => setState(() {
    change();
    _isDirty = true;
  });

  void _setKind(bool isFresh) => _edit(() {
    _isFresh = isFresh;
    // Satuan yang sudah dipakai satuan lain tidak diganti diam-diam.
    if (_units.isEmpty) _unit = isFresh ? 'kg' : 'pcs';
  });

  Future<void> _submit() async {
    final name = _name.trim();
    final barcode = _barcode.text.trim();
    final qty = _qty.isEmpty ? null : parseQty(_qty);
    final errors = checkProduct(
      name: name,
      price: _price,
      barcode: barcode,
      openingQty: _qty,
      parsedQty: qty,
      openingCost: _cost,
    );
    setState(() {
      _errors = errors;
      _failure = null;
      _isBusy = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;

    final draft = ProductDraft(
      name: name,
      isFresh: _isFresh,
      freshDays: _isFresh ? _freshDays : null,
      categoryId: _categoryId,
      minStock: parseQty(_minStock) ?? Decimal.zero,
      unitName: _unit,
      price: _price!,
      barcode: barcode.isEmpty ? null : barcode,
      units: _units,
      openingQty: qty,
      openingCost: _cost,
    );
    try {
      final product = widget.product;
      final saved = product == null
          ? await _repository.create(draft)
          : await _repository.update(product, draft);
      final photoSaved = await _savePhoto(saved.id);
      if (!mounted) return;
      showMessage(context, photoSaved ? S.saved : S.photoFailed);
      context.pop();
    } on ApiException catch (error) {
      if (mounted) _showFailure(error);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Barangnya sudah tersimpan, jadi foto yang gagal tidak membatalkannya.
  Future<bool> _savePhoto(String id) async {
    try {
      if (_photoPath case final path?) {
        await _repository.uploadImage(id, path);
      } else if (_removePhoto) {
        await _repository.removeImage(id);
      }
      return true;
    } on ApiException {
      return false;
    }
  }

  void _showFailure(ApiException error) {
    final fields = switch (error.code) {
      'DUPLICATE_PRODUCT' => {'name': errorText(error)},
      'DUPLICATE_BARCODE' => {'barcode': errorText(error)},
      _ => mapServerFields(error.fields),
    };
    setState(() {
      _errors = fields;
      _failure = error;
    });
  }

  /// "Barang ini sudah ada": buka barangnya, atau aktifkan lagi kalau diarsipkan.
  Future<void> _openExisting(ApiException error) async {
    final id = error.details['productId'] as String;
    if (error.details['archived'] == true) {
      setState(() => _isBusy = true);
      try {
        await _repository.restore(id);
      } on ApiException catch (failure) {
        if (mounted) _showFailure(failure);
        return;
      } finally {
        if (mounted) setState(() => _isBusy = false);
      }
    }
    if (mounted) context.pushReplacement(Routes.product(id));
  }

  Future<void> _askUnitName() async {
    var typed = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text(S.countedIn),
        content: LabeledField(
          label: S.unitName,
          maxLength: 20,
          onChanged: (value) => typed = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, typed),
            child: const Text(S.use),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) _edit(() => _unit = name);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final XFile? photo;
    try {
      photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 80,
      );
    } on Exception {
      if (mounted) showMessage(context, S.cameraFailed);
      return;
    }
    if (photo == null || !mounted) return;
    _edit(() {
      _photoPath = photo!.path;
      _removePhoto = false;
    });
  }

  Future<void> _scan() async {
    final code = await context.push<String>(Routes.scan);
    if (code != null && mounted) _edit(() => _barcode.text = code);
  }

  /// Barang baru: satuan dikirim bersama barangnya. Barang lama: langsung disimpan.
  Future<void> _openUnit({UnitDraft? draft, ProductUnit? unit}) {
    final product = widget.product;
    final taken = {
      _unit.toLowerCase(),
      for (final other in _units)
        if (other != draft) other.name.toLowerCase(),
      for (final other in product?.units ?? const <ProductUnit>[])
        if (other.id != unit?.id) other.name.toLowerCase(),
    };
    return showUnitSheet(
      context,
      baseUnit: _unit,
      takenNames: taken,
      initial:
          draft ??
          (unit == null
              ? null
              : UnitDraft(
                  name: unit.name,
                  factor: unit.factor,
                  price: unit.price,
                  barcode: unit.barcode,
                )),
      onSubmit: (result) async {
        if (product == null) {
          _edit(() {
            final index = draft == null ? -1 : _units.indexOf(draft);
            index < 0 ? _units.add(result) : _units[index] = result;
          });
        } else if (unit == null) {
          await _repository.addUnit(product.id, result);
        } else {
          await _repository.updateUnit(product.id, unit, result);
        }
      },
      onRemove: draft == null && unit == null
          ? null
          : () async {
              if (product == null) {
                _edit(() => _units.remove(draft));
              } else {
                await _repository.archiveUnit(product.id, unit!.id);
              }
            },
    );
  }

  Future<void> _confirmLeave() async {
    final leave = await confirm(
      context,
      title: S.discardTitle,
      message: S.discardMessage,
      action: S.discard,
    );
    if (leave && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cost = widget.product?.costRupiah;
    final price = _price;
    final failure = _failure;
    final existing = failure?.details['productId'] == null ? null : failure;
    return PopScope(
      canPop: !_isDirty && !_isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isBusy) _confirmLeave();
      },
      child: AppPage(
        title: _isNew ? S.newProduct : S.editProduct,
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Di dekat tombol, supaya terlihat tanpa menggulir ke atas.
            if (failure != null) ...[
              Notice(text: errorText(failure), tone: Tone.danger),
              if (existing != null)
                TextButton(
                  onPressed: _isBusy ? null : () => _openExisting(existing),
                  child: Text(
                    existing.details['archived'] == true ? S.restore : S.open,
                  ),
                ),
              const SizedBox(height: AppSpace.sm),
            ] else if (_errors.isNotEmpty) ...[
              const Notice(text: S.checkInput, tone: Tone.danger),
              const SizedBox(height: AppSpace.sm),
            ],
            PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _submit),
          ],
        ),
        children: [
          if (_isNew) ...[
            Text(S.kind, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.eco_outlined),
                    label: Text(S.kindFresh),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.inventory_2_outlined),
                    label: Text(S.kindPackaged),
                  ),
                ],
                selected: {_isFresh},
                onSelectionChanged: (value) => _setKind(value.first),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
          LabeledField(
            label: S.productName,
            hint: S.productNameHint,
            maxLength: 100,
            initialValue: _name,
            errorText: _errors['name'],
            onChanged: (value) => _edit(() => _name = value),
          ),
          if (_isNew) ...[
            Text(S.countedIn, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            ChoiceChips(
              options: [
                ...S.commonUnits,
                if (!S.commonUnits.contains(_unit)) _unit,
                S.otherUnitChip,
              ],
              selected: _unit,
              wrap: true,
              onSelected: (value) => value == S.otherUnitChip
                  ? _askUnitName()
                  : _edit(() => _unit = value),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
          LabeledField(
            label: S.pricePer(_unit),
            isMoney: true,
            initialValue: price == null ? null : formatNumber(price),
            errorText: _errors['price'],
            onChanged: (value) => _edit(() => _price = parseRupiah(value)),
          ),
          if (cost != null && price != null && price < cost) ...[
            Notice(text: S.belowCost(formatRupiah(cost))),
            const SizedBox(height: AppSpace.lg),
          ],
          if (_isNew)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.md,
              children: [
                Expanded(
                  child: LabeledField(
                    label: S.stockNow,
                    isQty: true,
                    suffix: _unit,
                    errorText: _errors['qty'],
                    onChanged: (value) => _edit(() => _qty = value),
                  ),
                ),
                Expanded(
                  child: LabeledField(
                    label: S.totalCost,
                    isMoney: true,
                    errorText: _errors['cost'],
                    onChanged: (value) =>
                        _edit(() => _cost = parseRupiah(value)),
                  ),
                ),
              ],
            ),
          if (_isFresh) ...[
            Text(S.freshForDays, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            QtyStepper(
              value: S.days(_freshDays),
              onMinus: _freshDays > 1 ? () => _edit(() => _freshDays--) : null,
              onPlus: _freshDays < 60 ? () => _edit(() => _freshDays++) : null,
            ),
            const SizedBox(height: AppSpace.lg),
          ],
          ExpansionTile(
            title: const Text(S.moreSettings),
            subtitle: const Muted(S.moreSettingsHint),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: AppSpace.sm),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            shape: const Border(),
            initiallyExpanded: widget.barcode != null,
            maintainState: true,
            children: _moreSettings(),
          ),
        ],
      ),
    );
  }

  List<Widget> _moreSettings() {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    return [
      Text(S.category, style: context.text.bodySmall),
      const SizedBox(height: AppSpace.xs),
      Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: [
          for (final category in categories)
            ChoiceChip(
              label: Text(category.name),
              selected: category.id == _categoryId,
              // Ketuk lagi untuk mengosongkan.
              onSelected: (on) =>
                  _edit(() => _categoryId = on ? category.id : null),
            ),
        ],
      ),
      const SizedBox(height: AppSpace.lg),
      _photo(),
      const SizedBox(height: AppSpace.lg),
      LabeledField(
        label: S.barcodeOptional,
        controller: _barcode,
        maxLength: 32,
        errorText: _errors['barcode'],
        onChanged: (_) => _edit(() {}),
        trailing: IconButton(
          tooltip: S.scanBarcode,
          onPressed: _scan,
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ),
      LabeledField(
        label: S.lowStockLimit,
        isQty: true,
        suffix: _unit,
        initialValue: _minStock,
        onChanged: (value) => _edit(() => _minStock = value),
      ),
      Text(S.otherUnits, style: context.text.bodySmall),
      for (final unit in _units)
        _unitTile(
          unit.name,
          unit.factor,
          unit.price,
          () => _openUnit(draft: unit),
        ),
      for (final unit in widget.product?.otherUnits ?? const <ProductUnit>[])
        _unitTile(
          unit.name,
          unit.factor,
          unit.price,
          () => _openUnit(unit: unit),
        ),
      TextButton.icon(
        onPressed: _openUnit,
        icon: const Icon(Icons.add),
        label: const Text(S.addUnit),
      ),
    ];
  }

  Widget _unitTile(
    String name,
    Decimal factor,
    int price,
    VoidCallback onTap,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      S.unitSentence(name, formatQty(factor), _unit, formatRupiah(price)),
    ),
    trailing: const Icon(Icons.edit_outlined),
    onTap: onTap,
  );

  Widget _photo() {
    final path = _photoPath;
    final url = _removePhoto ? null : widget.product?.imageUrl;
    final hasPhoto = path != null || url != null;
    const size = 96.0;
    return Row(
      children: [
        if (hasPhoto) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.button),
            child: path != null
                ? Image.file(
                    File(path),
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                  )
                : Image.network(
                    url!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.square(
                      dimension: size,
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
          ),
          const SizedBox(width: AppSpace.md),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: _choosePhotoSource,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(hasPhoto ? S.changePhoto : S.addPhoto),
              ),
              if (hasPhoto)
                TextButton(
                  onPressed: () => _edit(() {
                    _photoPath = null;
                    _removePhoto = widget.product?.imageUrl != null;
                  }),
                  child: const Text(S.removePhoto),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text(S.takePhoto),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text(S.pickPhoto),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) await _pickPhoto(source);
  }
}
