import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
 
class LeaveReviewScreen extends StatefulWidget {
  final String workerName;
  final String serviceType;
  // The real job or booking doc id this review is about — previously
  // this field on the Firestore `reviews` doc was silently populated
  // with the serviceType description string instead of an actual
  // reference, since nothing was threading a real id through to here.
  final String jobOrBookingId;
  final bool isRatingClient;
 
  const LeaveReviewScreen({
    super.key,
    required this.workerName,
    required this.serviceType,
    required this.jobOrBookingId,
    this.isRatingClient = false,
  });
 
  @override
  State<LeaveReviewScreen> createState() => _LeaveReviewScreenState();
}
 
class _LeaveReviewScreenState extends State<LeaveReviewScreen> {
  int _selectedRating = 0;
  final List<String> _selectedTags = [];
  final TextEditingController _reviewController = TextEditingController();
 
  final List<String> _feedbackTags = [
    'Professional',
    'Punctual',
    'Quality Work',
    'Good Value',
    'Friendly',
    'Clean Work',
  ];

  // Report/complaint state - kept separate from the review's own state
  // since a report can be filed independently of (and without) a review.
  bool _reportExpanded = false;
  String? _selectedReportReason;
  final TextEditingController _reportDetailsController = TextEditingController();
  bool _isSubmittingReport = false;
  bool _reportSubmitted = false;

  final List<String> _reportReasons = [
    'No-show',
    'Unsafe behavior',
    'Harassment',
    'Payment dispute',
    'Other',
  ];

  @override
  void dispose() {
    _reviewController.dispose();
    _reportDetailsController.dispose();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(widget.isRatingClient ? 'Rate the Client' : 'Leave a Review', style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildWorkerProfile(),
            const SizedBox(height: 32),
            _buildRatingSection(),
            const SizedBox(height: 32),
            _buildTagSection(),
            const SizedBox(height: 32),
            _buildReviewTextField(),
            const SizedBox(height: 24),
            _buildReportSection(),
            const SizedBox(height: 40),
            _buildSubmitButton(),
          ],
        ),
      ),
    );
  }
 
  Widget _buildWorkerProfile() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            child: Text(
              widget.workerName[0],
              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.workerName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(widget.serviceType, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
 
  Widget _buildRatingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.isRatingClient ? 'How would you rate this client?' : 'How would you rate this service?', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(5, (index) {
            final starIndex = index + 1;
            return GestureDetector(
              onTap: () => setState(() => _selectedRating = starIndex),
              child: Icon(
                starIndex <= _selectedRating ? Icons.star : Icons.star_border,
                size: 48,
                color: starIndex <= _selectedRating ? AppColors.primary : AppColors.border,
              ),
            );
          }),
        ),
      ],
    );
  }
 
  Widget _buildTagSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('What went well?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _feedbackTags.map((tag) {
            final isSelected = _selectedTags.contains(tag);
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (isSelected) {
                    _selectedTags.remove(tag);
                  } else {
                    _selectedTags.add(tag);
                  }
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    color: isSelected ? AppColors.background : AppColors.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
 
  Widget _buildReviewTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Write your review (optional)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        const SizedBox(height: 16),
        TextField(
          controller: _reviewController,
          maxLines: 4,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Share your experience with this worker...',
            hintStyle: const TextStyle(color: AppColors.textMuted),
            fillColor: AppColors.surface,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
      ],
    );
  }
 
  Widget _buildReportSection() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _reportExpanded ? AppColors.error.withValues(alpha: 0.4) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _reportSubmitted ? null : () => setState(() => _reportExpanded = !_reportExpanded),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _reportSubmitted ? Icons.check_circle : Icons.flag_outlined,
                    size: 20,
                    color: _reportSubmitted ? AppColors.primary : AppColors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _reportSubmitted
                          ? 'Report submitted'
                          : widget.isRatingClient
                              ? 'Report a problem with this client'
                              : 'Report a problem with this worker',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ),
                  if (!_reportSubmitted)
                    Icon(
                      _reportExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      color: AppColors.textSecondary,
                    ),
                ],
              ),
            ),
          ),
          if (_reportExpanded && !_reportSubmitted) _buildReportPanel(),
        ],
      ),
    );
  }

  Widget _buildReportPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.isRatingClient
                      ? "Sent privately to admins only. This client won't see it or know you reported them."
                      : "Sent privately to admins only. This worker won't see it or know you reported them.",
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('What happened?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _reportReasons.map((reason) {
              final isSelected = _selectedReportReason == reason;
              return GestureDetector(
                onTap: () => setState(() => _selectedReportReason = reason),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.error.withValues(alpha: 0.1) : AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isSelected ? AppColors.error : AppColors.border),
                  ),
                  child: Text(
                    reason,
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? AppColors.error : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          TextField(
            controller: _reportDetailsController,
            maxLines: 3,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Describe what happened...',
              hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              fillColor: AppColors.background,
              filled: true,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.error),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _selectedReportReason != null && !_isSubmittingReport ? _submitReport : null,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: AppColors.error),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isSubmittingReport
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error),
                    )
                  : const Text('Submit report', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.error)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitReport() async {
    final reason = _selectedReportReason;
    if (reason == null) return;

    setState(() => _isSubmittingReport = true);
    try {
      await FirestoreService.reportUser(
        jobOrBookingId: widget.jobOrBookingId,
        reason: reason,
        details: _reportDetailsController.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _isSubmittingReport = false;
        _reportSubmitted = true;
        _reportExpanded = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report sent to our team for review.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit report: $e'), backgroundColor: AppColors.error),
      );
      setState(() => _isSubmittingReport = false);
    }
  }

  bool _isSubmitting = false;
 
  Widget _buildSubmitButton() {
    final isButtonEnabled = _selectedRating > 0 && !_isSubmitting;
    return ElevatedButton(
      onPressed: isButtonEnabled ? _submitReview : null,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: _isSubmitting
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.background),
            )
          : const Text('Submit Review', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
 
  Future<void> _submitReview() async {
    setState(() => _isSubmitting = true);
    try {
      await FirestoreService.addReview(
        jobOrBookingId: widget.jobOrBookingId,
        fromUserId: FirestoreService.currentUid,
        toUserName: widget.workerName,
        rating: _selectedRating,
        tags: _selectedTags,
        comment: _reviewController.text.trim(),
        isClientReview: widget.isRatingClient,
      );
 
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your review!')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit review: $e'), backgroundColor: AppColors.error),
      );
      setState(() => _isSubmitting = false);
    }
  }
}