import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_client.dart';

/// Renders one product's full listing — used both right after the AI
/// cataloging pipeline generates it, and from the Catalog tab's list.
class ProductDetailView extends StatefulWidget {
  final Map<String, dynamic> product;
  final Uint8List? capturedPhotoBytes;

  const ProductDetailView({super.key, required this.product, this.capturedPhotoBytes});

  @override
  State<ProductDetailView> createState() => _ProductDetailViewState();
}

const _kPublishChannels = [
  (channel: 'whatsapp', label: 'WhatsApp Catalog', icon: Icons.chat_bubble_outline),
  (channel: 'storefront', label: 'KalaSetu Storefront', icon: Icons.storefront_outlined),
  (channel: 'ondc', label: 'ONDC (Govt. Network)', icon: Icons.account_balance_outlined),
  (channel: 'indiahandmade', label: 'India Handmade (Govt.)', icon: Icons.flag_outlined),
];

class _ProductDetailViewState extends State<ProductDetailView> {
  final _api = ApiClient();
  bool _publishing = false;
  Map<String, dynamic>? _publishResults;

  Future<void> _publish() async {
    final id = widget.product['id'] as String?;
    if (id == null) return;
    setState(() => _publishing = true);
    try {
      final result = await _api.publishAll(id);
      setState(() => _publishResults = (result['channels'] as Map).cast<String, dynamic>());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not publish: $e')));
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final priceText = product['final_price'] != null
        ? '₹${product['final_price']}'
        : 'Pricing pending';
    final titleEn = product['title_en'] as String? ?? '(untitled — bilingual listing not generated yet)';
    final titleHi = product['title_hi'] as String?;
    final descEn = product['description_en'] as String?;
    final descHi = product['description_hi'] as String?;
    final attrs = (product['attributes'] as Map?)?.cast<String, dynamic>() ?? {};
    final rationale = product['rationale_text'] as String?;
    final capturedPhotoBytes = widget.capturedPhotoBytes;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: capturedPhotoBytes != null
              ? Image.memory(capturedPhotoBytes, height: 240, width: double.infinity, fit: BoxFit.cover)
              : Container(
                  height: 240,
                  width: double.infinity,
                  color: KColors.terracotta.withOpacity(0.12),
                  child: Icon(Icons.image_outlined, size: 56, color: KColors.terracotta.withOpacity(0.5)),
                ),
        ),
        const SizedBox(height: 16),
        Text(titleEn, style: Theme.of(context).textTheme.headlineMedium),
        if (titleHi != null && titleHi.isNotEmpty) Text(titleHi, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        Text(priceText,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: KColors.terracotta, fontWeight: FontWeight.w700)),
        if (rationale != null) ...[
          const SizedBox(height: 4),
          Text(rationale, style: Theme.of(context).textTheme.bodySmall),
        ],
        if (product['market_band_low'] != null || product['fair_floor'] != null) ...[
          const SizedBox(height: 16),
          _fairPricingCard(context, product),
        ],
        const SizedBox(height: 16),
        _makerCard(context, product),
        if (descEn != null && descEn.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('About this product · शिल्प विवरण', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(descEn, style: Theme.of(context).textTheme.bodyMedium),
          if (descHi != null && descHi.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(descHi, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: KColors.charcoal.withOpacity(0.7))),
          ],
        ],
        if (attrs.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: attrs.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                child: Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 12)),
              );
            }).toList(),
          ),
        ],
        if (product['id'] != null) ...[
          const SizedBox(height: 16),
          _publishSection(context),
        ],
      ],
    );
  }

  Widget _fairPricingCard(BuildContext context, Map<String, dynamic> product) {
    final low = product['market_band_low'];
    final high = product['market_band_high'];
    final floor = product['fair_floor'];
    final finalPrice = product['final_price'];
    final isFair = finalPrice != null && floor != null && double.parse('$finalPrice') >= double.parse('$floor');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: KColors.sage.withOpacity(0.12), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_outlined, color: KColors.sage, size: 18),
              const SizedBox(width: 6),
              Text('Fair Pricing', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (isFair) ...[
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: KColors.sage, borderRadius: BorderRadius.circular(20)),
                  child: const Text('Fair Price ✓', style: TextStyle(color: Colors.white, fontSize: 11)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (low != null && high != null) Text('Market range: ₹$low – ₹$high', style: Theme.of(context).textTheme.bodySmall),
          if (floor != null)
            Text('Fair wage + material floor: ₹$floor', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _publishSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Publish', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('Push this listing to every channel — including the government-backed networks.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _kPublishChannels.map((c) {
              final result = _publishResults?[c.channel] as Map?;
              final ok = result?['ok'] == true;
              return Chip(
                avatar: Icon(ok ? Icons.check_circle : c.icon, size: 16, color: ok ? KColors.sage : KColors.charcoal),
                label: Text(c.label, style: const TextStyle(fontSize: 12)),
                backgroundColor: ok ? KColors.sage.withOpacity(0.15) : KColors.sand,
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _publishing ? null : _publish,
              icon: _publishing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.publish_outlined, size: 18),
              label: Text(_publishResults == null ? 'Publish to All Platforms' : 'Republish to All Platforms'),
              style: ElevatedButton.styleFrom(backgroundColor: KColors.terracotta, padding: const EdgeInsets.symmetric(vertical: 12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _makerCard(BuildContext context, Map<String, dynamic> product) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          CircleAvatar(radius: 22, backgroundColor: KColors.ochre.withOpacity(0.3), child: const Icon(Icons.person)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product['artisan_name'] ?? '', style: Theme.of(context).textTheme.titleLarge),
                Text('${product['craft_type'] ?? ''} · ${product['artisan_location'] ?? ''}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
