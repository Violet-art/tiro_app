import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';

class WorkerVerificationScreen extends StatefulWidget {
  const WorkerVerificationScreen({super.key});

  @override
  State<WorkerVerificationScreen> createState() => _WorkerVerificationScreenState();
}

/// Holds a picked document as both the original XFile (for upload) and
/// its decoded bytes (for an Image.memory preview) — no dart:io
/// File/Image.file here, since those don't work on Flutter Web.
class _PickedDoc {
  final XFile xfile;
  final Uint8List bytes;
  const _PickedDoc(this.xfile, this.bytes);
}

class _WorkerVerificationScreenState extends State<WorkerVerificationScreen> {
  _PickedDoc? nationalIdDoc;
  _PickedDoc? tradeCertificateDoc;
  _PickedDoc? supportingDocumentDoc;

  final ImagePicker _picker = ImagePicker();

  // Loaded from the worker's own registration data so this screen asks
  // for the right identity document — Omang for Motswana workers,
  // passport for everyone else — instead of assuming Omang for all.
  String? _nationality;
  bool _loadingNationality = true;

  bool get _isMotswana => (_nationality ?? '').trim().toLowerCase() == 'motswana' ||
      (_nationality ?? '').trim().toLowerCase() == 'botswana';

  String get _idDocTitle => _isMotswana ? "National ID (Omang)" : "Passport";
  String get _idDocSubtitle => _isMotswana
      ? "Upload a clear photo of your Omang card"
      : "Upload a clear photo of your passport's photo page";
  String get _idDocType => _isMotswana ? 'nationalId' : 'passport';

  // The only thing that gates submission — everything else is a bonus.
  // Keeping this as a single derived getter means the progress bar, the
  // section copy, and the submit button all read from one source of
  // truth instead of three places that could drift out of sync.
  bool get _requiredStepComplete => nationalIdDoc != null;

  @override
  void initState() {
    super.initState();
    _loadNationality();
  }

  Future<void> _loadNationality() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final nationality = data?['nationality'] as String?;
      if (mounted) setState(() { _nationality = nationality; _loadingNationality = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingNationality = false);
    }
  }

  Future<void> _pickImage(void Function(_PickedDoc) onPicked) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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

    final picked = await _picker.pickImage(source: source, imageQuality: 80);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      onPicked(_PickedDoc(picked, bytes));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text("Worker Verification"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.success, AppColors.success.withValues(alpha: 0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_user, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Get Verified",
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Verified workers get 3x more bookings and higher trust ratings.",
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Progress card — the single most important addition here.
            // It tells the worker, at a glance, whether they can submit
            // right now (required step done) versus what's left to do
            // for a stronger profile (optional docs). Previously nothing
            // on this screen distinguished "blocking" from "bonus".
            _buildProgressCard(),

            const SizedBox(height: 28),

            _sectionLabel("Required"),
            const SizedBox(height: 12),
            if (_loadingNationality)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              _documentTile(
                title: _idDocTitle,
                subtitle: _idDocSubtitle,
                icon: Icons.badge_outlined,
                doc: nationalIdDoc,
                required: true,
                onTap: () => _pickImage((d) => setState(() => nationalIdDoc = d)),
              ),

            const SizedBox(height: 24),

            _sectionLabel("Optional · boosts trust"),
            const SizedBox(height: 12),
            _documentTile(
              title: "Trade Certificate",
              subtitle: "Upload your professional qualification, if you have one",
              icon: Icons.workspace_premium_outlined,
              doc: tradeCertificateDoc,
              required: false,
              onTap: () => _pickImage((d) => setState(() => tradeCertificateDoc = d)),
            ),
            const SizedBox(height: 16),
            _documentTile(
              title: "Supporting Documents",
              subtitle: "Any additional proof of experience",
              icon: Icons.description_outlined,
              doc: supportingDocumentDoc,
              required: false,
              onTap: () => _pickImage((d) => setState(() => supportingDocumentDoc = d)),
            ),

            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: AppColors.warning, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          "Privacy Notice",
                          style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Your documents are encrypted and only used for identity verification. They are never shared with clients.",
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitVerification,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        "Submit for Verification",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Required step",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              Text(
                _requiredStepComplete ? "1 of 1 done" : "0 of 1 done",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: _requiredStepComplete ? AppColors.success : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: _requiredStepComplete ? 1.0 : 0.0,
              minHeight: 6,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.success),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _requiredStepComplete
                ? "You can submit now. Optional documents below boost trust further."
                : "Upload your ${_idDocTitle.toLowerCase()} to unlock submission.",
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: AppColors.textMuted,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _documentTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    required bool required,
    _PickedDoc? doc,
  }) {
    final bool uploaded = doc != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: uploaded ? AppColors.success : AppColors.border),
      ),
      child: Row(
        children: [
          // Uploaded documents get a small checkmark badge on the thumbnail
          // itself — rather than relying solely on the tile's border color
          // to communicate "done", which is easy to miss at a glance.
          Stack(
            clipBehavior: Clip.none,
            children: [
              if (uploaded)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(doc.bytes, width: 48, height: 48, fit: BoxFit.cover),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 24),
                ),
              if (uploaded)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 12, color: Colors.white),
                  ),
                ),
            ],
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
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (required) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          "Required",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  uploaded ? "Uploaded" : subtitle,
                  style: TextStyle(color: uploaded ? AppColors.success : AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onTap,
            icon: Icon(
              uploaded ? Icons.refresh : Icons.add_a_photo_outlined,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  bool _isSubmitting = false;

  Future<void> _submitVerification() async {
    // Only the identity document (Omang or passport, depending on
    // nationality) is required — Trade Certificate is optional since not
    // every category has a formal qualification to show.
    if (!_requiredStepComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Please upload your $_idDocTitle first."),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final uid = FirestoreService.currentUid;

      // Upload the original picked XFile directly rather than
      // reconstructing one from a stored path — on web, XFile.path is a
      // blob: URL, not a real filesystem path, so rebuilding an XFile
      // from it doesn't carry the actual bytes.
      await FirestoreService.uploadDocument(
        uid: uid,
        docType: _idDocType,
        file: nationalIdDoc!.xfile,
      );
      if (tradeCertificateDoc != null) {
        await FirestoreService.uploadDocument(
          uid: uid,
          docType: 'tradeCertificate',
          file: tradeCertificateDoc!.xfile,
        );
      }
      if (supportingDocumentDoc != null) {
        await FirestoreService.uploadDocument(
          uid: uid,
          docType: 'supportingDocument',
          file: supportingDocumentDoc!.xfile,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Verification request submitted successfully!"),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Upload failed: $e"), backgroundColor: AppColors.error),
      );
      setState(() => _isSubmitting = false);
    }
  }
}