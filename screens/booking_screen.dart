import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/colors.dart';
import '../screens/leave_review_screen.dart';
import '../services/firestore_services.dart';
import 'worker_list_screen.dart' show WorkerDirectory;

/// Lifecycle status for a booking. Distinct from "Urgent"/"Featured" etc,
/// which are flags layered on top of a status.
enum BookingStatus { open, scheduled, inProgress, completed, closed }

class _StatusStyle {
  final String emoji;
  final String label;
  final Color color;
  const _StatusStyle(this.emoji, this.label, this.color);
}

const Map<BookingStatus, _StatusStyle> _statusStyle = {
  BookingStatus.open: _StatusStyle('🟢', 'Open', AppColors.success),
  BookingStatus.scheduled: _StatusStyle('🟡', 'Scheduled', AppColors.warning),
  BookingStatus.inProgress: _StatusStyle('🔵', 'In Progress', AppColors.primary),
  BookingStatus.completed: _StatusStyle('✔️', 'Completed', AppColors.success),
  BookingStatus.closed: _StatusStyle('⚫', 'Closed', AppColors.textMuted),
};

BookingStatus _statusFromString(String? raw) {
  switch (raw) {
    case 'Scheduled':
      return BookingStatus.scheduled;
    case 'In Progress':
      return BookingStatus.inProgress;
    case 'Completed':
      return BookingStatus.completed;
    case 'Closed':
      return BookingStatus.closed;
    case 'Open':
    case 'Pending': // legacy docs written before this update
    default:
      return BookingStatus.open;
  }
}

class BookingScreen extends StatefulWidget {
  /// Real uid of the worker being booked, when known. Needed so the
  /// worker's own "requests for me" queries and notifications can key off
  /// a real id rather than only a display name.
  final String? workerId;
  final String? workerName;
  final bool showHistoryOnly;

  const BookingScreen({super.key, this.workerId, this.workerName, this.showHistoryOnly = false});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _Booking {
  final String id;
  final String title;
  final String worker;
  final String date;
  final String time;
  final BookingStatus status;
  final String price;
  final bool isUrgent;

  const _Booking({
    required this.id,
    required this.title,
    required this.worker,
    required this.date,
    this.time = '',
    required this.status,
    required this.price,
    this.isUrgent = false,
  });
}

class _BookingScreenState extends State<BookingScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime? selectedDate;
  TimeOfDay? selectedTime;
  bool _isUrgent = false;
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  // XFile (not File) so photo picking/previewing works on both web and
  // native. `dart:io`'s File has no filesystem to back it on web.
  final List<XFile> _attachedPhotos = [];
  static const int _maxPhotos = 5;

  // Tabs: UPCOMING (open + scheduled), ACTIVE (in progress), HISTORY (completed/closed)
  static const List<String> _tabLabels = ["UPCOMING", "ACTIVE", "HISTORY"];

  // Which worker the "New Booking" modal is currently booking. Seeded from
  // widget.workerId/workerName when the screen was opened from a specific
  // worker's profile (e.g. "Book Now" on WorkerProfile). When opened from
  // the Bookings tab directly, both are null and the modal requires the
  // client to pick a real worker before confirming — it no longer silently
  // falls back to a fake placeholder worker.
  String? _selectedWorkerId;
  String? _selectedWorkerName;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabLabels.length, vsync: this);
    if (widget.showHistoryOnly) {
      _tabController.index = _tabLabels.length - 1;
    }
    _selectedWorkerId = widget.workerId;
    _selectedWorkerName = widget.workerName;
  }

  /// Opens a searchable list of real registered workers and lets the
  /// client pick one to book. Used when the booking screen was opened
  /// without a specific worker already chosen (e.g. from the Bookings tab
  /// rather than from a worker's profile page).
  Future<void> _pickWorker() async {
    final searchController = TextEditingController();
    final picked = await showModalBottomSheet<Map<String, String>>(
      context: context,
      backgroundColor: AppColors.surfaceRaised,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => StatefulBuilder(
          builder: (context, setModalState) {
            String query = '';
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Choose a Worker", style: TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: TextField(
                      controller: searchController,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'Search by name or profession...',
                        hintStyle: TextStyle(color: AppColors.textMuted),
                        prefixIcon: Icon(Icons.search, color: AppColors.primary),
                        border: InputBorder.none,
                      ),
                      onChanged: (v) => setModalState(() => query = v.trim().toLowerCase()),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirestoreService.watchWorkers(),
                      builder: (context, snapshot) {
                        List<Map<String, String>> workers = snapshot.data?.docs
                                .map((doc) {
                                  final data = doc.data();
                                  return {
                                    "uid": doc.id,
                                    "name": (data['fullName'] as String?)?.trim().isNotEmpty == true ? data['fullName'] as String : 'Worker',
                                    "role": (data['profession'] as String?)?.trim().isNotEmpty == true ? data['profession'] as String : 'Service Provider',
                                  };
                                })
                                .toList() ??
                            [];

                        // Demo fallback so the picker isn't empty before any
                        // real workers have registered.
                        if (workers.isEmpty) {
                          workers = WorkerDirectory.all
                              .map((w) => {"uid": w["uid"]!, "name": w["name"]!, "role": w["role"]!})
                              .toList();
                        }

                        if (query.isNotEmpty) {
                          workers = workers
                              .where((w) => "${w["name"]} ${w["role"]}".toLowerCase().contains(query))
                              .toList();
                        }

                        if (workers.isEmpty) {
                          return const Center(
                            child: Text("No workers found", style: TextStyle(color: AppColors.textSecondary)),
                          );
                        }

                        return ListView.builder(
                          controller: scrollController,
                          itemCount: workers.length,
                          itemBuilder: (context, index) {
                            final w = workers[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                                child: Text(w["name"]!.isNotEmpty ? w["name"]![0] : "?", style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                              ),
                              title: Text(w["name"]!, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                              subtitle: Text(w["role"]!, style: const TextStyle(color: AppColors.textSecondary)),
                              onTap: () => Navigator.pop(context, w),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    if (picked != null) {
      setState(() {
        _selectedWorkerId = picked["uid"];
        _selectedWorkerName = picked["name"];
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;
  String? _uploadStatus;

  Future<void> _addPhoto() async {
    if (_attachedPhotos.length >= _maxPhotos) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You can attach up to $_maxPhotos photos'), backgroundColor: AppColors.warning),
      );
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surfaceRaised,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 75);
    if (picked != null) {
      // Keep the XFile as-is; do NOT wrap in File() here — that's what
      // broke previewing on Flutter Web (Image.file requires dart:io).
      setState(() => _attachedPhotos.add(picked));
    }
  }

  void _removePhoto(int index) => setState(() => _attachedPhotos.removeAt(index));

  Future<void> _confirmBooking() async {
    if (_selectedWorkerName == null || _selectedWorkerName!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a worker to book'), backgroundColor: AppColors.error),
      );
      return;
    }
    if (selectedDate == null || selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select date and time')));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await FirestoreService.createBooking(
        clientId: FirestoreService.currentUid,
        workerId: _selectedWorkerId,
        workerName: _selectedWorkerName!,
        date: selectedDate!,
        time: selectedTime!.format(context),
        isUrgent: _isUrgent,
        notes: _notesController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking request sent successfully!')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send booking: $e'), backgroundColor: AppColors.error),
      );
      setState(() { _isSubmitting = false; _uploadStatus = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('My Bookings', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textMuted,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          tabs: _tabLabels.map((t) => Tab(text: t)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBookingList(const {BookingStatus.open, BookingStatus.scheduled}),
          _buildBookingList(const {BookingStatus.inProgress}),
          _buildBookingList(const {BookingStatus.completed, BookingStatus.closed}),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNewBookingModal(context),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: AppColors.textPrimary),
        label: const Text("NEW BOOKING", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
      ),
    );
  }

  Widget _buildBookingList(Set<BookingStatus> statuses) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      // Was a raw, ad-hoc Firestore query with no error handling below —
      // if it failed (most likely cause: Firestore needs a composite
      // index for `where(clientId) + orderBy(createdAt)`, which isn't
      // created automatically), snapshot.data stayed null, the list
      // stayed empty, and the screen silently showed "Nothing here yet"
      // for every booking regardless of real status. Now routed through
      // the shared FirestoreService method and errors are surfaced.
      stream: FirestoreService.watchBookingsForClient(FirestoreService.currentUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primary));
        }

        if (snapshot.hasError) {
          // If this shows a "failed-precondition" / "requires an index"
          // message, that confirms the missing composite index above —
          // Firestore's error includes a direct link to create it.
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load bookings: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          );
        }

        List<_Booking> combined = [];

        if (snapshot.hasData) {
          for (final doc in snapshot.data!.docs) {
            final data = doc.data();
            // Query already orders newest-first — append in that order
            // instead of inserting at index 0, which was reversing it
            // back to oldest-first.
            combined.add(
              _Booking(
                id: doc.id,
                title: (data["notes"] as String?)?.isNotEmpty == true ? data["notes"] as String : "Booking",
                worker: data["workerName"] as String? ?? "Worker",
                date: data["date"] != null ? (data["date"] as Timestamp).toDate().toString().split(' ').first : "",
                time: data["time"] as String? ?? "",
                status: _statusFromString(data["status"] as String?),
                price: (data["finalPrice"] as num?) != null ? "BWP ${(data["finalPrice"] as num).toStringAsFixed(0)}" : "—",
                isUrgent: data["isUrgent"] == true,
              ),
            );
          }
        }

        final filtered = combined.where((b) => statuses.contains(b.status)).toList();
        if (filtered.isEmpty) {
          return const Center(child: Text("Nothing here yet", style: TextStyle(color: AppColors.textSecondary)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final booking = filtered[index];
            final style = _statusStyle[booking.status]!;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: booking.isUrgent ? AppColors.error.withValues(alpha: 0.4) : AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: style.color),
                    Expanded(
                      child: InkWell(
                        onTap: booking.status == BookingStatus.completed
                            ? () {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => LeaveReviewScreen(workerName: booking.worker, serviceType: booking.title, jobOrBookingId: booking.id, isRatingClient: false)));
                              }
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      _badge(style.label, style.color),
                                      if (booking.isUrgent) _badge("Urgent", AppColors.error),
                                    ],
                                  ),
                                  Text(booking.price, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: style.color.withValues(alpha: 0.12),
                                    child: Text(booking.worker.isNotEmpty ? booking.worker[0] : "?",
                                        style: TextStyle(color: style.color, fontWeight: FontWeight.bold)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(booking.title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 15)),
                                        const SizedBox(height: 2),
                                        Text(booking.worker, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today, size: 12, color: AppColors.textMuted),
                                  const SizedBox(width: 4),
                                  Text(booking.date, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                  if (booking.time.isNotEmpty && booking.time != "—") ...[
                                    const SizedBox(width: 12),
                                    const Icon(Icons.access_time, size: 12, color: AppColors.textMuted),
                                    const SizedBox(width: 4),
                                    Text(booking.time, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                  ],
                                ],
                              ),
                              if (booking.status == BookingStatus.completed)
                                const Padding(
                                  padding: EdgeInsets.only(top: 10.0),
                                  child: Text("Tap to rate worker", style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w900)),
                                ),
                            ],
                          ),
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
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
    );
  }

  void _showNewBookingModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceRaised,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 24, right: 24, top: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("New Booking", style: TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              // If a specific worker was already chosen (e.g. opened from
              // that worker's profile via "Book Now"), show it as fixed
              // text. Otherwise let the client pick one — this is the
              // "choose the worker I want to book" step that was missing
              // before, so booking no longer silently targets a fake
              // placeholder worker.
              if (widget.workerId != null || widget.workerName != null)
                Text("with $_selectedWorkerName", style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))
              else
                _buildModalPicker(
                  "Worker",
                  _selectedWorkerName ?? "Select a worker",
                  Icons.person_outline,
                  () async {
                    await _pickWorker();
                    setModalState(() {});
                  },
                ),
              const SizedBox(height: 16),
              _buildModalPicker("Date", selectedDate == null ? "Select Date" : "${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}", Icons.calendar_today, () async {
                final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                if (d != null) setModalState(() => selectedDate = d);
              }),
              const SizedBox(height: 16),
              _buildModalPicker("Time", selectedTime == null ? "Select Time" : selectedTime!.format(context), Icons.access_time, () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                if (t != null) setModalState(() => selectedTime = t);
              }),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 3,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: "What needs to be done?",
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  fillColor: AppColors.background,
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              const Text("Photos (optional)", style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 76,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (int i = 0; i < _attachedPhotos.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              // kIsWeb branch: XFile.path on web is a blob:
                              // URL that only Image.network can render.
                              // On native, wrap it in a real File for
                              // Image.file.
                              child: kIsWeb
                                  ? Image.network(
                                      _attachedPhotos[i].path,
                                      width: 76,
                                      height: 76,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.file(
                                      File(_attachedPhotos[i].path),
                                      width: 76,
                                      height: 76,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            Positioned(
                              right: 2,
                              top: 2,
                              child: GestureDetector(
                                onTap: () => setModalState(() => _removePhoto(i)),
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
                    if (_attachedPhotos.length < _maxPhotos)
                      GestureDetector(
                        onTap: () async {
                          await _addPhoto();
                          setModalState(() {});
                        },
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isUrgent,
                  onChanged: (v) => setModalState(() => _isUrgent = v),
                  activeThumbColor: AppColors.error,
                  title: const Text("🔴 Mark as Urgent", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
                  subtitle: const Text("Worker is notified this needs priority attention", style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                ),
              ),
              const SizedBox(height: 12),
              if (_uploadStatus != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_uploadStatus!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : () async {
                    await _confirmBooking();
                    setModalState(() {});
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: AppColors.textPrimary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: _isSubmitting
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textPrimary))
                      : const Text("CONFIRM BOOKING", style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModalPicker(String label, String value, IconData icon, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
            child: Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 20),
                const SizedBox(width: 12),
                Text(value, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}