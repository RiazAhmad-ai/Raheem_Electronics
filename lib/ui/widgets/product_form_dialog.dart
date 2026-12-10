import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/product.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import 'product_image.dart';

class ProductFormResult {
  const ProductFormResult({
    required this.name,
    required this.quantity,
    required this.priceCode,
    required this.sellingPrice,
    this.wholesalePrice = 0.0,
    this.costPrice = 0.0,
    this.category = '',
    this.warranty = '',
    this.serialNumber = '',
    this.newSourceImagePath,
    this.removeImage = false,
    this.saveToInventory = false,
  });

  final String name;
  final int quantity;
  final String priceCode;
  final double sellingPrice;
  final double wholesalePrice;
  final double costPrice;
  final String category;
  final String warranty;
  final String serialNumber;
  final String? newSourceImagePath;
  final bool removeImage;
  final bool saveToInventory;
}

class ProductFormDialog extends StatefulWidget {
  const ProductFormDialog({
    super.key,
    this.existingProduct,
    this.existingImageFilePath,
    this.isCustomCartItemMode = false,
    this.initialName = '',
  });

  final Product? existingProduct;
  final String? existingImageFilePath;
  final bool isCustomCartItemMode;
  final String initialName;

  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _serialController;
  late final TextEditingController _codeController;
  late final TextEditingController _priceController;
  late final TextEditingController _wholesaleController;
  late final TextEditingController _costController;
  late final TextEditingController _categoryController;
  late final TextEditingController _warrantyController;
  late final TextEditingController _qtyController;

  final _nameFocus = FocusNode();
  final _serialFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _wholesaleFocus = FocusNode();
  final _costFocus = FocusNode();
  final _categoryFocus = FocusNode();
  final _warrantyFocus = FocusNode();
  final _qtyFocus = FocusNode();

  String? _pickedImagePath;
  bool _removeExistingImage = false;
  bool _saveToInventory = false;

  bool get _isEditing => widget.existingProduct != null;

  @override
  void initState() {
    super.initState();
    final product = widget.existingProduct;
    _nameController = TextEditingController(
      text: product?.name ?? widget.initialName,
    );
    _serialController = TextEditingController(text: product?.serialNumber ?? '');
    _codeController = TextEditingController(text: product?.priceCode ?? '');
    _priceController = TextEditingController(
      text: product == null
          ? ''
          : (product.sellingPrice == product.sellingPrice.roundToDouble()
                ? product.sellingPrice.toInt().toString()
                : product.sellingPrice.toStringAsFixed(2)),
    );
    _wholesaleController = TextEditingController(
      text: (product == null || product.wholesalePrice <= 0)
          ? ''
          : (product.wholesalePrice == product.wholesalePrice.roundToDouble()
                ? product.wholesalePrice.toInt().toString()
                : product.wholesalePrice.toStringAsFixed(2)),
    );
    _costController = TextEditingController(
      text: (product == null || product.costPrice <= 0)
          ? ''
          : (product.costPrice == product.costPrice.roundToDouble()
                ? product.costPrice.toInt().toString()
                : product.costPrice.toStringAsFixed(2)),
    );
    _categoryController = TextEditingController(text: product?.category ?? '');
    _warrantyController = TextEditingController(text: product?.warranty ?? '');
    _qtyController = TextEditingController(
      text: product?.quantity.toString() ?? '1',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _serialController.dispose();
    _codeController.dispose();
    _priceController.dispose();
    _wholesaleController.dispose();
    _costController.dispose();
    _categoryController.dispose();
    _warrantyController.dispose();
    _qtyController.dispose();
    _nameFocus.dispose();
    _serialFocus.dispose();
    _codeFocus.dispose();
    _priceFocus.dispose();
    _wholesaleFocus.dispose();
    _costFocus.dispose();
    _categoryFocus.dispose();
    _warrantyFocus.dispose();
    _qtyFocus.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'bmp'],
      dialogTitle: 'Select Product Picture',
    );
    if (picked == null) return;
    final path = picked.path;
    if (path == null) return;

    setState(() {
      _pickedImagePath = path;
      _removeExistingImage = false;
    });
  }

  void _clearImage() {
    setState(() {
      _pickedImagePath = null;
      _removeExistingImage = true;
    });
  }

  Future<void> _openSerialGenerator() async {
    final generated = await showDialog<String>(
      context: context,
      builder: (_) => const _SerialGeneratorDialog(),
    );
    if (generated == null || generated.isEmpty) return;
    setState(() {
      _serialController.text = generated;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final serialNumber = _serialController.text.trim();
    final priceCode = _codeController.text.trim().toUpperCase();
    final sellingPrice = double.tryParse(_priceController.text.trim()) ?? 0;
    final wholesalePrice =
        double.tryParse(_wholesaleController.text.trim()) ?? 0;
    final costPrice = double.tryParse(_costController.text.trim()) ?? 0;
    final category = _categoryController.text.trim();
    final warranty = _warrantyController.text.trim();
    final quantity = int.tryParse(_qtyController.text.trim()) ?? 0;

    Navigator.of(context).pop(
      ProductFormResult(
        name: name,
        quantity: widget.isCustomCartItemMode && quantity <= 0 ? 1 : quantity,
        priceCode: priceCode,
        sellingPrice: sellingPrice,
        wholesalePrice: wholesalePrice < 0 ? 0 : wholesalePrice,
        costPrice: costPrice < 0 ? 0 : costPrice,
        category: category,
        warranty: warranty,
        serialNumber: serialNumber,
        newSourceImagePath: _pickedImagePath,
        removeImage: _removeExistingImage,
        saveToInventory: _saveToInventory,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewPath = _pickedImagePath ??
        (_removeExistingImage ? null : widget.existingImageFilePath);
    final hasPreview =
        previewPath != null && previewPath.isNotEmpty && File(previewPath).existsSync();

    return DialogSubmitShortcuts(
      onSubmit: _submit,
      child: Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: AppTheme.borderSubtle),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _isEditing
                            ? Icons.edit_note_rounded
                            : Icons.add_box_rounded,
                        color: AppTheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEditing
                                ? 'Edit Product'
                                : (widget.isCustomCartItemMode
                                      ? 'Add Custom Item to Bill'
                                      : 'Add New Product'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            _isEditing
                                ? 'Update product details, prices & stock'
                                : (widget.isCustomCartItemMode
                                      ? 'Add a product directly to this bill with full details'
                                      : 'Add a new product to inventory'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close (Esc)',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: hasPreview
                                      ? () => showImagePreviewDialog(
                                          context,
                                          filePath: previewPath,
                                          title: _nameController.text.trim(),
                                        )
                                      : _pickImage,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 88,
                                      height: 88,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                          color: AppTheme.borderSubtle,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: hasPreview
                                          ? Image.file(
                                              File(previewPath),
                                              fit: BoxFit.cover,
                                            )
                                          : const Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .add_photo_alternate_outlined,
                                                  size: 30,
                                                  color: AppTheme.primary,
                                                ),
                                                SizedBox(height: 4),
                                                Text(
                                                  'Add Photo',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        AppTheme.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Product Picture',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    const Text(
                                      'Optional • PNG, JPG ya WEBP image',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: _pickImage,
                                          style: OutlinedButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                          icon: const Icon(
                                            Icons.image_search_rounded,
                                            size: 17,
                                          ),
                                          label: Text(
                                            hasPreview
                                                ? 'Change'
                                                : 'Choose Image',
                                          ),
                                        ),
                                        if (hasPreview)
                                          TextButton.icon(
                                            onPressed: _clearImage,
                                            style: TextButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 17,
                                              color: Colors.redAccent,
                                            ),
                                            label: const Text(
                                              'Remove',
                                              style: TextStyle(
                                                color: Colors.redAccent,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        ArrowNavigableField(
                          nextFocus: _serialFocus,
                          child: TextFormField(
                            controller: _nameController,
                            focusNode: _nameFocus,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'Product Name *',
                              hintText: 'e.g. Soldering Iron 60W',
                              prefixIcon: Icon(Icons.label_outline_rounded),
                            ),
                            textInputAction: TextInputAction.next,
                            onFieldSubmitted: (_) =>
                                _serialFocus.requestFocus(),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Please enter product name';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        ArrowNavigableField(
                          previousFocus: _nameFocus,
                          nextFocus: _codeFocus,
                          child: TextFormField(
                            controller: _serialController,
                            focusNode: _serialFocus,
                            decoration: InputDecoration(
                              labelText: 'Serial Number / Barcode (Optional)',
                              hintText: 'Scan barcode or generate a random code',
                              prefixIcon: const Icon(Icons.view_week_rounded),
                              suffixIcon: Tooltip(
                                message:
                                    'Generate Random Serial / Barcode (Prefix, Length, Type)',
                                child: IconButton(
                                  onPressed: _openSerialGenerator,
                                  icon: const Icon(
                                    Icons.qr_code_2_rounded,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                            ),
                            textInputAction: TextInputAction.next,
                            onFieldSubmitted: (_) => _codeFocus.requestFocus(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ArrowNavigableField(
                          previousFocus: _serialFocus,
                          nextFocus: _priceFocus,
                          child: TextFormField(
                            controller: _codeController,
                            focusNode: _codeFocus,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Alphabetical Code Price Tag (Optional)',
                              hintText: 'e.g. ABC or RKM',
                              helperText:
                                  'Card par dikhne wala alphabetical price code',
                              prefixIcon: Icon(Icons.sell_outlined),
                            ),
                            textInputAction: TextInputAction.next,
                            onFieldSubmitted: (_) => _priceFocus.requestFocus(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _codeFocus,
                                nextFocus: _wholesaleFocus,
                                child: TextFormField(
                                  controller: _priceController,
                                  focusNode: _priceFocus,
                                  textInputAction: TextInputAction.next,
                                  onFieldSubmitted: (_) =>
                                      _wholesaleFocus.requestFocus(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Retail Price (Rs.) *',
                                    hintText: 'e.g. 1500',
                                    prefixText: 'Rs. ',
                                  ),
                                  validator: (val) {
                                    final parsed = double.tryParse(
                                      val?.trim() ?? '',
                                    );
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid price';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _priceFocus,
                                nextFocus: _qtyFocus,
                                child: TextFormField(
                                  controller: _wholesaleController,
                                  focusNode: _wholesaleFocus,
                                  textInputAction: TextInputAction.next,
                                  onFieldSubmitted: (_) =>
                                      _qtyFocus.requestFocus(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Wholesale Price (Rs.)',
                                    hintText: 'e.g. 1200',
                                    prefixText: 'Rs. ',
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return null;
                                    }
                                    final parsed = double.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid price';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _wholesaleFocus,
                                nextFocus: _qtyFocus,
                                child: TextFormField(
                                  controller: _costController,
                                  focusNode: _costFocus,
                                  textInputAction: TextInputAction.next,
                                  onFieldSubmitted: (_) =>
                                      _qtyFocus.requestFocus(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Purchase / Cost Price',
                                    hintText: 'Optional (for profit)',
                                    prefixText: 'Rs. ',
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return null;
                                    }
                                    final parsed = double.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid cost';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _costFocus,
                                nextFocus: _categoryFocus,
                                child: TextFormField(
                                  controller: _qtyController,
                                  focusNode: _qtyFocus,
                                  textInputAction: TextInputAction.next,
                                  onFieldSubmitted: (_) =>
                                      _categoryFocus.requestFocus(),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Quantity (Stock)',
                                    hintText: 'e.g. 10',
                                    prefixIcon: Icon(Icons.layers_outlined),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return null;
                                    }
                                    final parsed = int.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid qty';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _qtyFocus,
                                nextFocus: _warrantyFocus,
                                child: TextFormField(
                                  controller: _categoryController,
                                  focusNode: _categoryFocus,
                                  textInputAction: TextInputAction.next,
                                  onFieldSubmitted: (_) =>
                                      _warrantyFocus.requestFocus(),
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Category / Brand',
                                    hintText: 'e.g. LED Bulbs, Fans',
                                    prefixIcon: Icon(Icons.category_outlined),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ArrowNavigableField(
                                previousFocus: _categoryFocus,
                                child: TextFormField(
                                  controller: _warrantyController,
                                  focusNode: _warrantyFocus,
                                  onFieldSubmitted: (_) => _submit(),
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Warranty (Optional)',
                                    hintText: 'e.g. 1 Year, 6 Months',
                                    prefixIcon:
                                        Icon(Icons.verified_user_outlined),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.isCustomCartItemMode) ...[
                          const SizedBox(height: 14),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight
                                  .withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.primary.withValues(alpha: 0.3),
                              ),
                            ),
                            child: CheckboxListTile(
                              value: _saveToInventory,
                              controlAffinity: ListTileControlAffinity.leading,
                              dense: true,
                              title: const Text(
                                'Also save this product to Inventory',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              subtitle: const Text(
                                'Leave unchecked for a one-time bill item.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              onChanged: (v) => setState(
                                () => _saveToInventory = v ?? false,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(
                    top: BorderSide(color: AppTheme.borderSubtle),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 42,
                      child: FilledButton.icon(
                        onPressed: _submit,
                        icon: Icon(
                          widget.isCustomCartItemMode
                              ? Icons.add_shopping_cart_rounded
                              : Icons.save_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _isEditing
                              ? 'Update Product'
                              : (widget.isCustomCartItemMode
                                    ? 'Add to Bill'
                                    : 'Save Product'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _SerialCharMode {
  alphanumeric('Alphanumeric (A-Z, 0-9)'),
  numeric('Numbers Only (0-9)'),
  letters('Letters Only (A-Z)');

  const _SerialCharMode(this.label);
  final String label;
}

class _SerialGeneratorDialog extends StatefulWidget {
  const _SerialGeneratorDialog();

  @override
  State<_SerialGeneratorDialog> createState() => _SerialGeneratorDialogState();
}

class _SerialGeneratorDialogState extends State<_SerialGeneratorDialog> {
  final _prefixCtrl = TextEditingController(text: 'RE-');
  int _length = 8;
  _SerialCharMode _mode = _SerialCharMode.alphanumeric;
  String _preview = '';
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  @override
  void dispose() {
    _prefixCtrl.dispose();
    super.dispose();
  }

  void _regenerate() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const digits = '0123456789';
    final charset = switch (_mode) {
      _SerialCharMode.alphanumeric => '$letters$digits',
      _SerialCharMode.numeric => digits,
      _SerialCharMode.letters => letters,
    };
    final body = List.generate(
      _length,
      (_) => charset[_rng.nextInt(charset.length)],
    ).join();
    setState(() {
      _preview = '${_prefixCtrl.text.trim().toUpperCase()}$body';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.qr_code_2_rounded, color: AppTheme.primary),
          SizedBox(width: 10),
          Text(
            'Generate Serial / Barcode',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _prefixCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Prefix (Optional)',
                hintText: 'e.g. RE- or EL-',
                isDense: true,
              ),
              onChanged: (_) => _regenerate(),
            ),
            const SizedBox(height: 12),
            const Text(
              'Code Length (Characters)',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [6, 8, 10, 12, 16]
                  .map(
                    (len) => ButtonSegment<int>(
                      value: len,
                      label: Text('$len'),
                    ),
                  )
                  .toList(),
              selected: {_length},
              onSelectionChanged: (sel) {
                _length = sel.first;
                _regenerate();
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Character Type',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            SegmentedButton<_SerialCharMode>(
              showSelectedIcon: false,
              segments: _SerialCharMode.values
                  .map(
                    (m) => ButtonSegment<_SerialCharMode>(
                      value: m,
                      label: Text(
                        switch (m) {
                          _SerialCharMode.alphanumeric => 'A-Z & 0-9',
                          _SerialCharMode.numeric => '0-9 Only',
                          _SerialCharMode.letters => 'A-Z Only',
                        },
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
              selected: {_mode},
              onSelectionChanged: (sel) {
                _mode = sel.first;
                _regenerate();
              },
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.view_week_rounded,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      _preview,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Generate New',
                    onPressed: _regenerate,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(_preview),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Use Serial'),
        ),
      ],
    );
  }
}
