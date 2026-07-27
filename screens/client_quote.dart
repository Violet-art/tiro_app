import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart' hide NotificationAudience;
import 'chat_screen.dart';

/// Shows every quote submitted for one job so the client can compare
/// workers and accept or decline. This is the screen "New Application"
/// notifications should deep-link into — previously that notification
/// was a dead end with nowhere to view, accept, or decline the quote.
class ClientQuotesScreen extends StatelessWidget {
  final String jobId;
  final String? jobTitle;

  const ClientQuotesScreen({super.key, required this.jobId, this.jobTitle});

  Widget _statusBadge(String status) {
    final style = switch (status) {
      'accepted' => (AppColors.success, '✔️ Accepted'),
      'declined' => (AppColors.textMuted, 'Declined'),
      _ => (AppColors.warning, '🟡 Pending'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: style.$1.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(style.$2, style: TextStyle(color: style.$1, fontSize: 11, fontWeight: FontWeight.w900)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(jobTitle != null ? 'Quotes for "$jobTitle"' : 'Quotes'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.watchQuotesForJob(jobId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load quotes: ${snapshot.error}', style: const TextStyle(color: AppColors.error)),
            );
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('No quotes yet. Workers who apply for this job will show up here.', style: TextStyle(color: AppColors.textSecondary), textAlign: TextAlign.center),
            );
          }

          final hasAccepted = docs.any((d) => (d.data()['status'] as String?) == 'accepted');

          return ListView.builder(
            padding: const EdgeInsets.all(24),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final status = data['status'] as String? ?? 'pending';
              final workerName = data['workerName'] as String? ?? 'Worker';
              final workerId = data['workerId'] as String?;
              final price = (data['price'] as num?)?.toStringAsFixed(0) ?? '—';
              final message = data['message'] as String? ?? '';
              final estimatedTime = data['estimatedTime'] as String? ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                          child: Text(workerName.isNotEmpty ? workerName[0] : '?', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(workerName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.textPrimary)),
                        ),
                        Text('BWP $price', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.success, fontSize: 16)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (message.isNotEmpty) Text(message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    if (estimatedTime.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(estimatedTime, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    _statusBadge(status),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: workerId == null
                                ? null
                                : () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(workerId: workerId, workerName: workerName))),
                            child: const Text('Message'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (status == 'pending') ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => FirestoreService.declineQuote(quoteId: doc.id, jobId: jobId),
                              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: hasAccepted || workerId == null
                                  ? null
                                  : () => FirestoreService.acceptQuote(jobId: jobId, quoteId: doc.id, workerId: workerId),
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                              child: const Text('Accept'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}