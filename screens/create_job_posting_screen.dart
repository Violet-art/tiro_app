import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
import '../services/location_service.dart';
import '../utils/category_data.dart';

class CreateJobPosting extends StatefulWidget {
  const CreateJobPosting({super.key});

  @override
  State<CreateJobPosting> createState() => _CreateJobPostingState();
}

class _CreateJobPostingState extends State<CreateJobPosting> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();

  String? selectedCategory;
  DateTime? _selectedDate;
  String? _selectedDuration;
  String? _selectedAgePreference;
  bool _isUrgent = false;

  // Captured silently alongside the free-text location field so the job
  // can be distance-sorted in the worker feed. The text field stays
  // free-text (workers still read "Gaborone Block 9", not raw
  // coordinates) — this is purely additive, and the job posts fine
  // without it if the worker declines the location permission.
  double? _latitude;
  double? _longitude;
  bool _isLocating = false;

  // Rough "high paying" threshold used only for the local badge preview,
  // matching the vocabulary used on the booking screen.
  static const int _highPayingThreshold = 500;

  // Sourced from CategoryData instead of a hand-typed duplicate list —
  // a hardcoded 'Mechanic' here vs 'Mechanics' in CategoryData caused
  // job-category matching to silently fail and fall back to notifying
  // every worker instead of just that category. Also restores the 8
  // categories that were missing here entirely.
  List<String> get categories => CategoryData.categories;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primary,
              onPrimary: AppColors.background,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  bool _isSubmitting = false;

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);
    final Position? position = await LocationService.getCurrentPosition();
    if (!mounted) return;
    setState(() => _isLocating = false);

    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't get your location. Check location permissions and try again, or just type the location below."),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
    });
  }

  bool get _isHighPaying {
    final v = double.tryParse(_budgetController.text.trim());
    return v != null && v >= _highPayingThreshold;
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _descriptionController.clear();
    _locationController.clear();
    _budgetController.clear();
    setState(() {
      selectedCategory = null;
      _selectedDate = null;
      _selectedDuration = null;
      _selectedAgePreference = null;
      _isUrgent = false;
      _isSubmitting = false;
      _latitude = null;
      _longitude = null;
    });
  }

  Future<void> _submitJob() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a preferred date'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await FirestoreService.createJob(
        clientId: FirestoreService.currentUid,
        title: _titleController.text.trim(),
        description: '${_descriptionController.text.trim()}'
            '${_selectedDuration != null ? ' | Duration: $_selectedDuration' : ''}'
            '${_selectedAgePreference != null && _selectedAgePreference != 'Any' ? ' | Age: $_selectedAgePreference' : ''}',
        location: _locationController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
        budget: double.tryParse(_budgetController.text.trim()),
        isUrgent: _isUrgent,
        status: 'Open',
        category: selectedCategory,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Job posted successfully! Workers will be able to quote.'),
          backgroundColor: AppColors.success,
        ),
      );

      // CreateJobPosting is used two ways: pushed as its own screen
      // (dashboard_page.dart), where popping back makes sense, and
      // embedded directly as a bottom-nav tab (home_dashboard.dart),
      // where there's nothing to pop to — calling pop() there was
      // leaving the tab on a blank frame. Only pop if it's actually
      // possible; otherwise just reset the form and stay on the tab.
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        _resetForm();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to post job: $e'), backgroundColor: AppColors.error),
      );
      setState(() => _isSubmitting = false);
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Post a New Job'),
        backgroundColor: AppColors.surface,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          onChanged: () => setState(() {}), // keeps the badge preview live as fields change
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Job Details',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              // Live preview of how this posting will appear to workers once live.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _badge("🟢 Open", AppColors.success),
                  if (_isUrgent) _badge("🔴 Urgent", AppColors.error),
                  if (_isHighPaying) _badge("💰 High Paying", AppColors.warning),
                ],
              ),
              const SizedBox(height: 24),

              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                dropdownColor: AppColors.surface,
                items: categories
                    .map((category) => DropdownMenuItem(
                          value: category,
                          child: Text(category, style: const TextStyle(color: AppColors.textPrimary)),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedCategory = value),
                validator: (value) => value == null ? 'Select a category' : null,
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _titleController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Job Title',
                  prefixIcon: Icon(Icons.work_outline),
                  hintText: 'e.g., Fix leaking kitchen sink',
                ),
                validator: (value) => value == null || value.isEmpty ? 'Enter job title' : null,
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.description_outlined),
                  hintText: 'Describe what needs to be done...',
                ),
                validator: (value) => value == null || value.isEmpty ? 'Enter description' : null,
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _locationController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Location',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  hintText: 'e.g., Gaborone Block 9',
                  suffixIcon: IconButton(
                    icon: _isLocating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                          )
                        : Icon(
                            _latitude != null ? Icons.my_location : Icons.location_searching,
                            color: _latitude != null ? AppColors.success : AppColors.primary,
                          ),
                    onPressed: _isLocating ? null : _useCurrentLocation,
                    tooltip: 'Use my current location',
                  ),
                ),
                validator: (value) => value == null || value.isEmpty ? 'Enter location' : null,
              ),
              if (_latitude != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.check_circle, size: 14, color: AppColors.success),
                    const SizedBox(width: 6),
                    const Text(
                      "Location pinned — this job will show up in nearby search for workers",
                      style: TextStyle(color: AppColors.success, fontSize: 11),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),

              TextFormField(
                controller: _budgetController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Budget (BWP)',
                  prefixIcon: Icon(Icons.payments_outlined),
                  hintText: '350',
                  prefixText: 'BWP ',
                  prefixStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
                validator: (value) => value == null || value.isEmpty ? 'Enter budget' : null,
              ),

              const SizedBox(height: 24),
              const Text(
                'Preferences',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                readOnly: true,
                style: const TextStyle(color: AppColors.textPrimary),
                controller: TextEditingController(
                  text: _selectedDate == null
                      ? ''
                      : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                ),
                decoration: InputDecoration(
                  labelText: 'Preferred Date',
                  prefixIcon: const Icon(Icons.calendar_today_outlined),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.edit_calendar_outlined, color: AppColors.primary),
                    onPressed: () => _selectDate(context),
                  ),
                ),
                validator: (value) => _selectedDate == null ? 'Please select a date' : null,
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _selectedDuration,
                decoration: const InputDecoration(
                  labelText: 'Duration',
                  prefixIcon: Icon(Icons.timer_outlined),
                ),
                dropdownColor: AppColors.surface,
                items: ['Hourly', 'Half Day', 'Full Day', 'Multiple Days']
                    .map((duration) => DropdownMenuItem(
                          value: duration,
                          child: Text(duration, style: const TextStyle(color: AppColors.textPrimary)),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => _selectedDuration = value),
                validator: (value) => value == null ? 'Select duration' : null,
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _selectedAgePreference,
                decoration: const InputDecoration(
                  labelText: 'Age Preference (Optional)',
                  prefixIcon: Icon(Icons.people_outline),
                ),
                dropdownColor: AppColors.surface,
                items: ['Any', '18-25', '26-35', '36-50', '50+']
                    .map((age) => DropdownMenuItem(
                          value: age,
                          child: Text(age, style: const TextStyle(color: AppColors.textPrimary)),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => _selectedAgePreference = value),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isUrgent,
                  onChanged: (v) => setState(() => _isUrgent = v),
                  activeThumbColor: AppColors.error,
                  title: const Text("🔴 Mark as Urgent", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
                  subtitle: const Text("Boosts visibility with nearby workers who take urgent jobs", style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                ),
              ),

              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitJob,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.background))
                      : const Text('Post Job', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}