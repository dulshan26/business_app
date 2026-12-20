import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/photo.dart';
import 'package:own/core/photo_upload.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/stock/item_model.dart';
import 'package:own/features/stock/option_editor.dart';
import 'package:own/features/stock/stock_controller.dart';
import 'package:own/features/stock/stock_service.dart';

/// Edits a stock item, or adds a new one when [product] is null.
class StockEditPage extends StatefulWidget {
  final Map<String, dynamic>? product;

  const StockEditPage({super.key, this.product});

  /// Edits [product], or adds a new one without it.
  static void open([Map<String, dynamic>? product]) =>
      Get.to(() => StockEditPage(product: product), routeName: '/stock/edit');

  @override
  State<StockEditPage> createState() => _StockEditPageState();
}

class _StockEditPageState extends State<StockEditPage> with BusyState {
  static const _categories = ['Smart Things', 'Accessories'];

  final _service = Get.find<StockController>().service;
  final _form = GlobalKey<FormState>();
  late final ItemModel? _item = widget.product == null
      ? null
      : ItemModel.fromMap(widget.product!);

  /// Made once, so pressing Save again can never add the item twice.
  late final String _id = _item?.id ?? _service.newId();

  late final _name = TextEditingController(text: _item?.name);
  // Empty for a new item, so it can't be saved without a price by mistake.
  late final _price = TextEditingController(text: _item?.price.toString());
  late final _stock = TextEditingController(text: '${_item?.stock ?? 0}');
  late final _description = TextEditingController(text: _item?.description);
  late String _category = _categories.contains(_item?.category)
      ? _item!.category
      : _categories.first;
  late bool _isActive = _item?.isActive ?? true;
  late String _mainPhoto = widget.product?['main_image']?.toString() ?? '';
  late final List<String> _gallery = [...?_item?.images];
  late final List<String> _descriptionPhotos = [
    for (final url in widget.product?['description_images'] ?? const [])
      url.toString(),
  ];
  late final List<OptionFields> _options = [
    for (final option in _item?.options ?? const <StockOptionModel>[])
      OptionFields.from(option, itemPrice: _item!.price),
  ];

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _stock.dispose();
    _description.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhoto(String folder, ValueChanged<String> onUploaded) async {
    final url = await uploadPhoto(context, folder: folder);
    if (url != null && mounted) setState(() => onUploaded(url));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) {
      showNotice('Check the fields marked in red', kind: NoticeKind.warning);
      return;
    }
    final List<StockOptionModel> options;
    try {
      options = readOptions(_options);
    } on FormatException catch (problem) {
      showNotice(problem.message, kind: NoticeKind.warning);
      return;
    }

    final name = _name.text.trim();
    final form = StockItemForm(
      details: {
        'item_name': name,
        'description': _description.text.trim(),
        'description_images': _descriptionPhotos,
        'category': _category,
        'price': double.parse(_price.text.trim()),
        'main_image': _mainPhoto,
        'images': _gallery,
        'isActive': _isActive,
      },
      balance: int.parse(_stock.text.trim()),
      options: options,
    );
    final opened = widget.product;
    final saved = await runBusy(
      () => opened == null
          ? _service.addItem(_id, form)
          : _service.updateItem(_id, form, opened: opened),
      done: '$name saved',
      failed: '$name not saved',
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  static String? _checkPrice(String? text) {
    final price = double.tryParse(text?.trim() ?? '');
    return price == null || price < 0 ? 'Enter a price' : null;
  }

  static String? _checkStock(String? text) {
    final stock = int.tryParse(text?.trim() ?? '');
    return stock == null ? 'Enter a whole number' : null;
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_item == null ? 'Add stock item' : 'Edit stock item'),
        ),
        body: Form(
          key: _form,
          // A message goes away as soon as its field is right.
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Heading('Main photo'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () => _addPhoto(
                          'products/main',
                          (url) => _mainPhoto = url,
                        ),
                        child: Photo(url: _mainPhoto, width: 140, height: 140),
                      ),
                    ),
                    const _Heading('More photos'),
                    _PhotoRow(
                      urls: _gallery,
                      onAdd: () => _addPhoto('products/gallery', _gallery.add),
                      onRemove: (url) => setState(() => _gallery.remove(url)),
                    ),
                    const _Heading('Details'),
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name'),
                      validator: (text) => (text?.trim() ?? '').isEmpty
                          ? 'Enter the name'
                          : null,
                    ),
                    gap,
                    TextFormField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price',
                        prefixText: 'Rs. ',
                      ),
                      validator: _checkPrice,
                    ),
                    gap,
                    TextFormField(
                      controller: _stock,
                      enabled: _options.isEmpty,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Stock',
                        helperText: _options.isEmpty
                            ? null
                            : 'Counted from the variants below',
                      ),
                      validator: _checkStock,
                    ),
                    gap,
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final category in _categories)
                          DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                      ],
                      onChanged: (category) => _category = category!,
                    ),
                    gap,
                    TextFormField(
                      controller: _description,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const _Heading('Description photos'),
                    _PhotoRow(
                      urls: _descriptionPhotos,
                      onAdd: () => _addPhoto(
                        'products/description',
                        _descriptionPhotos.add,
                      ),
                      onRemove: (url) =>
                          setState(() => _descriptionPhotos.remove(url)),
                    ),
                    gap,
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Show in the online shop'),
                      value: _isActive,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                    gap,
                    OptionEditor(
                      options: _options,
                      defaultPrice: () => _price.text,
                      onChanged: () => setState(() {}),
                    ),
                    const SizedBox(height: 24),
                    BusyButton(
                      label: _item == null ? 'Add item' : 'Save changes',
                      isBusy: isBusy,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Small photos in a row, each with a remove button, and one to add more.
class _PhotoRow extends StatelessWidget {
  final List<String> urls;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  const _PhotoRow({
    required this.urls,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final url in urls)
          Stack(
            alignment: Alignment.topRight,
            children: [
              Photo(url: url, width: 96, height: 96),
              IconButton(
                tooltip: 'Remove photo',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.square(30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.close_rounded, size: 16),
                onPressed: () => onRemove(url),
              ),
            ],
          ),
        GestureDetector(
          onTap: onAdd,
          child: const Photo(url: null, width: 96, height: 96),
        ),
      ],
    );
  }
}
