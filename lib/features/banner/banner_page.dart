import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/photo.dart';
import 'package:own/core/photo_upload.dart';
import 'package:own/core/save.dart';
import 'package:own/core/theme.dart';

/// Edits the big banner at the top of the online shop and the two products
/// below it. Stored in `banners/hero_banner`.
class BannerPage extends StatefulWidget {
  const BannerPage({super.key});

  static void open() => Get.to(() => const BannerPage(), routeName: '/banner');

  @override
  State<BannerPage> createState() => _BannerPageState();
}

class _BannerPageState extends State<BannerPage> with BusyState {
  final _banner = FirebaseFirestore.instance.doc('banners/hero_banner');
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _product1 = TextEditingController();
  final _product2 = TextEditingController();
  String _photo = '';
  String _photo1 = '';
  String _photo2 = '';

  bool _isLoaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _product1.dispose();
    _product2.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      // From the server: saving an empty form over the real banner because it
      // could not be loaded would wipe it.
      final banner = await _banner
          .get(const GetOptions(source: Source.server))
          .timeout(saveTimeout);
      if (!mounted) return;
      String text(String field) => banner.data()?[field]?.toString() ?? '';
      setState(() {
        _title.text = text('banner_title');
        _subtitle.text = text('banner_subtitle');
        _product1.text = text('product1_id');
        _product2.text = text('product2_id');
        _photo = text('banner_image');
        _photo1 = text('product1_image');
        _photo2 = text('product2_image');
        _isLoaded = true;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _upload(ValueChanged<String> onUploaded) async {
    final url = await uploadPhoto(context, folder: 'banners');
    if (url != null && mounted) setState(() => onUploaded(url));
  }

  Future<void> _save() => runBusy(
    () => save((transaction) async {
      transaction.set(_banner, {
        'banner_title': _title.text.trim(),
        'banner_subtitle': _subtitle.text.trim(),
        'banner_image': _photo,
        'product1_id': _product1.text.trim(),
        'product2_id': _product2.text.trim(),
        'product1_image': _photo1,
        'product2_image': _photo2,
      }, SetOptions(merge: true));
    }),
    done: 'Banner saved',
    failed: 'Banner not saved',
  );

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Store banner')),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: error != null
              ? LoadError(message: error, onRetry: _load)
              : _isLoaded
              ? _buildForm()
              : const Loading(),
        ),
      ),
    );
  }

  Widget _buildForm() {
    const gap = SizedBox(height: 14);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              gap,
              TextField(
                controller: _subtitle,
                decoration: const InputDecoration(labelText: 'Subtitle'),
              ),
              gap,
              GestureDetector(
                onTap: () => _upload((url) => _photo = url),
                child: Photo(url: _photo, height: 200),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _ProductSlot(
                      title: 'Product 1',
                      id: _product1,
                      photo: _photo1,
                      onTapPhoto: () => _upload((url) => _photo1 = url),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _ProductSlot(
                      title: 'Product 2',
                      id: _product2,
                      photo: _photo2,
                      onTapPhoto: () => _upload((url) => _photo2 = url),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              BusyButton(
                label: 'Save banner',
                isBusy: isBusy,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductSlot extends StatelessWidget {
  final String title;
  final TextEditingController id;
  final String photo;
  final VoidCallback onTapPhoto;

  const _ProductSlot({
    required this.title,
    required this.id,
    required this.photo,
    required this.onTapPhoto,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: id,
              decoration: const InputDecoration(labelText: 'Product ID'),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onTapPhoto,
              child: Photo(url: photo, height: 120),
            ),
          ],
        ),
      ),
    );
  }
}
