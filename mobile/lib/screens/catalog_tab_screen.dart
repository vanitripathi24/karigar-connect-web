import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_client.dart';
import '../services/tts_service.dart';
import '../widgets/product_detail_view.dart';

/// Lists this artisan's catalog (Phase 1 seed data plus anything generated
/// through the onboarding→camera→voice flow). If a product was just
/// generated, opens straight into its detail view and reads it out loud;
/// otherwise it narrates a quick summary of the catalog.
class CatalogTabScreen extends StatefulWidget {
  final Map<String, dynamic>? highlightProduct;
  final Uint8List? highlightPhotoBytes;

  const CatalogTabScreen({super.key, this.highlightProduct, this.highlightPhotoBytes});

  @override
  State<CatalogTabScreen> createState() => _CatalogTabScreenState();
}

class _CatalogTabScreenState extends State<CatalogTabScreen> {
  final _api = ApiClient();
  late Future<List<dynamic>> _productsFuture = _api.fetchArtisanProducts(kDemoArtisanId);
  bool _openedHighlight = false;
  bool _summarySpoken = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_openedHighlight && widget.highlightProduct != null) {
      _openedHighlight = true;
      _summarySpoken = true; // explaining the new product takes the place of the summary
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _speakProductExplanation(widget.highlightProduct!);
        _openDetail(widget.highlightProduct!, widget.highlightPhotoBytes);
      });
    }
  }

  void _speakProductExplanation(Map<String, dynamic> product) {
    final title = product['title_en'] ?? product['title_hi'] ?? 'आपकी नई वस्तु';
    final price = product['final_price'];
    final desc = product['description_en'] as String?;
    final sentence = StringBuffer('आपकी कैटलॉग तैयार है। यह है: $title.');
    if (price != null) sentence.write(' इसकी कीमत $price रुपये है।');
    if (desc != null && desc.isNotEmpty) sentence.write(' $desc');
    TtsService.instance.speak(sentence.toString());
  }

  void _speakCatalogSummary(List<dynamic> products) {
    if (_summarySpoken) return;
    _summarySpoken = true;
    final published = products.where((p) => p['status'] == 'published').length;
    TtsService.instance.speak(
        'आपके कैटलॉग में ${products.length} उत्पाद हैं, जिनमें से $published बिक्री के लिए प्रकाशित हैं।');
  }

  void _openDetail(Map<String, dynamic> product, Uint8List? photoBytes) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: KColors.sand,
          appBar: AppBar(
            backgroundColor: KColors.sand,
            elevation: 0,
            foregroundColor: KColors.charcoal,
            title: const Text('Your New Listing'),
          ),
          body: ProductDetailView(product: product, capturedPhotoBytes: photoBytes),
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    setState(() => _productsFuture = _api.fetchArtisanProducts(kDemoArtisanId));
    await _productsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      appBar: AppBar(
        backgroundColor: KColors.sand,
        elevation: 0,
        foregroundColor: KColors.charcoal,
        title: const Text('My Catalog'),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Could not load catalog.\n${snapshot.error}', textAlign: TextAlign.center));
          }
          final products = snapshot.data ?? [];
          if (products.isEmpty) {
            return const Center(child: Text('No products yet.'));
          }
          WidgetsBinding.instance.addPostFrameCallback((_) => _speakCatalogSummary(products));
          return RefreshIndicator(
            onRefresh: _refresh,
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.75,
              ),
              itemCount: products.length,
              itemBuilder: (context, i) {
                final p = products[i] as Map<String, dynamic>;
                return _productCard(p);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> p) {
    final photoUrl = (p['staged_photo_url'] ?? p['ai_photo_url'] ?? p['raw_photo_url']) as String?;
    final isRealUrl = photoUrl != null && photoUrl.startsWith('http');
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openDetail(p, null),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: isRealUrl
                    ? Image.network(photoUrl, fit: BoxFit.cover, width: double.infinity)
                    : Container(
                        color: KColors.terracotta.withOpacity(0.1),
                        child: Icon(Icons.image_outlined, color: KColors.terracotta.withOpacity(0.4)),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(p['title_en'] ?? 'Untitled', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Text(p['final_price'] != null ? '₹${p['final_price']}' : 'Pricing pending',
                style: TextStyle(color: KColors.terracotta, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
