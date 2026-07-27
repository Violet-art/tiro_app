import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';

class QuotesComparison extends StatefulWidget {
  final String jobId;
  final String? jobTitle;

  const QuotesComparison({super.key, required this.jobId, this.jobTitle});

  @override
  State<QuotesComparison> createState() => _QuotesComparisonState();
}

class _QuotesComparisonState extends State<QuotesComparison> {
  String? _selectedQuoteId;
  bool _isAccepting = false;

  Future<void> _selectWorker(Map<String, dynamic> quote, String quoteId) async {
    setState(() {
      _selectedQuoteId = quoteId;
      _isAccepting = true;
    });

    try {
      await FirestoreService.acceptQuote(
        jobId: widget.jobId,
        quoteId: quoteId,
        workerId: quote['workerId'] as String,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Selected ${quote['workerName'] ?? 'worker'} for your job!'), backgroundColor: AppColors.success),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select worker: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isAccepting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(
          widget.jobTitle != null ? 'Quotes for ${widget.jobTitle}' : 'Compare Quotes',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('quotes')
            .where('jobId', isEqualTo: widget.jobId)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.request_quote_outlined, size: 56, color: AppColors.textMuted),
                    const SizedBox(height: 16),
                    const Text(
                      'No quotes yet',
                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Workers who quote on this job will show up here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(24),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final quote = doc.data();
              final quoteId = doc.id;
              final isSelected = _selectedQuoteId == quoteId;
              final String workerName = quote['workerName'] as String? ?? 'Worker';
              final double price = (quote['price'] as num?)?.toDouble() ?? 0;
              final String estimatedTime = quote['estimatedTime'] as String? ?? '';
              final bool materialsIncluded = quote['materialsIncluded'] as bool? ?? false;
              final double rating = (quote['workerRating'] as num?)?.toDouble() ?? 0;
              final String status = quote['status'] as String? ?? 'pending';
              final bool isDecided = status != 'pending';
              final List<String> photoUrls = (quote['photoUrls'] as List?)?.cast<String>() ?? [];

              return Container(
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.border,
                    width: isSelected ? 2 : 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          )
                        ]
                      : [],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                            child: Text(
                              workerName.isNotEmpty ? workerName[0].toUpperCase() : '?',
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        workerName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (status == 'accepted') ...[
                                      const SizedBox(width: 8),
                                      const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                                    ],
                                  ],
                                ),
                                if (rating > 0) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.star, color: AppColors.warning, size: 16),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating.toStringAsFixed(1),
                                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Text(
                            'BWP ${price.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          _buildInfoItem(Icons.access_time, 'ETA', estimatedTime.isEmpty ? '—' : estimatedTime),
                          const SizedBox(width: 24),
                          _buildInfoItem(
                            Icons.build_outlined,
                            'Materials',
                            materialsIncluded ? 'Included' : 'Not included',
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (photoUrls.isNotEmpty) ...[
                        SizedBox(
                          height: 72,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: photoUrls.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, i) => GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                    backgroundColor: Colors.black,
                                    appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
                                    body: Center(child: InteractiveViewer(child: Image.network(photoUrls[i]))),
                                  ),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(photoUrls[i], width: 72, height: 72, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isDecided || _isAccepting ? null : () => _selectWorker(quote, quoteId),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: status == 'accepted' ? AppColors.success : AppColors.primary,
                            foregroundColor: AppColors.background,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isAccepting && isSelected
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.background),
                                )
                              : Text(
                                  status == 'accepted'
                                      ? 'Selected'
                                      : status == 'declined'
                                          ? 'Not Selected'
                                          : 'Select Worker',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
            Text(value, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
      ],
    );
  }
}