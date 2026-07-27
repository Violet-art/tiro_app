import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';


class SubmitQuoteScreen extends StatefulWidget {
  final String jobTitle;
  final bool isUrgent;
  final String jobId;
  // The client's stated budget range for this job (e.g. "BWP 250–400"),
  // shown on the job summary card so a worker can price competitively
  // instead of quoting blind. Optional since older call sites, or jobs
  // posted without a budget, won't always have one.
  final String? budgetHint;

  const SubmitQuoteScreen({
    super.key,
    required this.jobTitle,
    this.isUrgent = false,
    this.jobId = '',
    this.budgetHint,
  });

  @override
  State<SubmitQuoteScreen> createState() => _SubmitQuoteScreenState();
}

class _SubmitQuoteScreenState extends State<SubmitQuoteScreen> {
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _selectedTime;
  bool _materialsIncluded = false;
  final List<XFile> _workPhotos = [];
  static const int _maxPhotos = 5;

  final List<String> _timeOptions = [
    "1 hour",
    "2–3 hours",
    "Half day",
    "Full day",
    "2 days",
    "Custom",
  ];

  bool get _canSubmit =>
      _priceController.text.trim().isNotEmpty && _selectedTime != null;

  Future<void> _addWorkPhoto() async {
    if (_workPhotos.length >= _maxPhotos) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You can attach up to $_maxPhotos photos'), backgroundColor: AppColors.warning),
      );
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Take Photo', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
              title: const Text('Choose from Gallery', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 75);
    if (picked != null) {
      setState(() => _workPhotos.add(picked));
    }
  }

  void _removeWorkPhoto(int index) {
    setState(() => _workPhotos.removeAt(index));
  }

  @override
  void dispose() {
    _priceController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;
  String? _uploadStatus;

  Future<void> _submitQuote() async {
    if (!_canSubmit || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final workerId = FirestoreService.currentUid;

      // Upload any attached work-sample photos first, then attach their
      // URLs to the quote.
      final List<String> photoUrls = [];
      for (var i = 0; i < _workPhotos.length; i++) {
        setState(() => _uploadStatus = 'Uploading photo ${i + 1} of ${_workPhotos.length}...');
        final url = await FirestoreService.uploadQuotePhoto(
          workerId: workerId,
          file: _workPhotos[i],
          index: i,
        );
        photoUrls.add(url);
      }
      setState(() => _uploadStatus = null);

      await FirestoreService.submitQuote(
        jobId: widget.jobId.isNotEmpty ? widget.jobId : widget.jobTitle,
        workerId: workerId,
        price: double.tryParse(_priceController.text.trim()) ?? 0,
        message: _messageController.text.trim(),
        estimatedTime: _selectedTime,
        materialsIncluded: _materialsIncluded,
        photoUrls: photoUrls,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Quote submitted successfully!")),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to submit quote: $e"), backgroundColor: AppColors.error),
      );
      setState(() { _isSubmitting = false; _uploadStatus = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text("Submit Quote", style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.isUrgent)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.error),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.bolt, color: AppColors.error, size: 18),
                            SizedBox(width: 8),
                            Text(
                              "This client marked the job as URGENT",
                              style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Job Title", style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            widget.jobTitle,
                            style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          if (widget.budgetHint != null &&
                              widget.budgetHint!.trim().isNotEmpty &&
                              widget.budgetHint!.trim().toLowerCase() != 'not specified') ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.account_balance_wallet_outlined, size: 15, color: AppColors.textMuted),
                                const SizedBox(width: 6),
                                Text(
                                  "Client's budget: ${widget.budgetHint}",
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Text("REQUIRED", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted, letterSpacing: 1.0)),
                    const SizedBox(height: 16),
                    const Text("Your Quote (BWP) *", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        hintText: "0.00",
                        hintStyle: TextStyle(color: AppColors.textMuted),
                        prefixText: "BWP ",
                        prefixStyle: const TextStyle(color: AppColors.primary, fontSize: 24, fontWeight: FontWeight.bold),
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
                    const SizedBox(height: 32),
                    const Text("Estimated Completion Time *", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _timeOptions.map((option) {
                        final bool selected = _selectedTime == option;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedTime = option),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            decoration: BoxDecoration(
                              color: selected ? AppColors.primary : AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: selected ? AppColors.primary : AppColors.border),
                            ),
                            child: Text(
                              option,
                              style: TextStyle(
                                color: selected ? AppColors.background : AppColors.textPrimary,
                                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 32),
                    const Text("OPTIONAL · STRENGTHENS YOUR QUOTE", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted, letterSpacing: 0.6)),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: _materialsIncluded,
                      onChanged: (v) => setState(() => _materialsIncluded = v ?? false),
                      title: const Text("Materials included in price", style: TextStyle(color: AppColors.textPrimary)),
                      activeColor: AppColors.primary,
                      checkColor: AppColors.background,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        const Text("Photos of Your Work (optional)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                        const Spacer(),
                        Text("${_workPhotos.length}/$_maxPhotos", style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text("Show the client similar jobs you've completed before.", style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 84,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (int i = 0; i < _workPhotos.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(File(_workPhotos[i].path), width: 84, height: 84, fit: BoxFit.cover),
                                  ),
                                  Positioned(
                                    right: 2,
                                    top: 2,
                                    child: GestureDetector(
                                      onTap: () => _removeWorkPhoto(i),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                        child: const Icon(Icons.close, size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_workPhotos.length < _maxPhotos)
                            GestureDetector(
                              onTap: _addWorkPhoto,
                              child: Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text("Message to Client (optional)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _messageController,
                      maxLines: 4,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: "Describe what's included or your approach...",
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
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_uploadStatus != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_uploadStatus!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: (_canSubmit && !_isSubmitting) ? _submitQuote : null,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                            )
                          : const Text("Submit Quote", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}