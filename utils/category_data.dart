import 'package:flutter/material.dart';

/// Single source of truth for the category -> profession -> skills
/// hierarchy used across the app:
///   - registration_screen.dart: category picker filters the profession
///     picker, which filters the skills picker.
///   - service_categories.dart: the "All Categories" directory grid.
///   - worker_list_screen.dart: maps a worker's stored `category`/
///     `profession` fields to the filter chips/labels used everywhere.
///
/// Before this, the same category list (and the profession -> category
/// guesswork) was duplicated separately in 3 different files and could
/// drift out of sync. Everything now reads from here instead.
class CategoryData {
  CategoryData._();

  /// Category name -> the professions a worker can pick under it.
  static const Map<String, List<String>> categoryProfessions = {
    'Plumbing': ['Plumber', 'Pipe Fitter', 'Drainage Specialist', 'Water Heater Installer'],
    'Electrical': ['Electrician', 'Solar Installer', 'Appliance Repair Technician'],
    'Painting': ['House Painter', 'Decorator', 'Spray Painter'],
    'Carpentry': ['Carpenter', 'Furniture Maker', 'Cabinet Maker', 'Roofer'],
    'Gardening': ['Gardener', 'Landscaper', 'Tree Feller'],
    'Cleaning': ['House Cleaner', 'Office Cleaner', 'Laundry Service', 'Carpet Cleaner'],
    'Mechanics': ['Auto Mechanic', 'Motorcycle Mechanic', 'Diesel Mechanic', 'Panel Beater'],
    'Beauty & Cosmetics': ['Hairdresser', 'Barber', 'Makeup Artist', 'Nail Technician', 'Massage Therapist'],
    'Tutoring': ['Primary School Tutor', 'High School Tutor', 'Music Teacher', 'Language Tutor'],
    'Welding': ['Welder', 'Fabricator', 'Steel Fixer'],
    'Bricklaying': ['Bricklayer', 'Mason', 'Plasterer'],
    'Tiling': ['Tiler', 'Flooring Installer'],
    'Security': ['Security Guard', 'Bouncer', 'Alarm Installer'],
    'Childcare': ['Babysitter', 'Nanny', 'Au Pair'],
    'Photography': ['Photographer', 'Videographer', 'Photo Editor'],
    'Event Services': ['Event Decorator', 'DJ', 'Caterer', 'MC / Host'],
  };

  /// Profession name -> the skill options offered for it. Falls back to
  /// a small generic set for any profession not explicitly listed.
  static const Map<String, List<String>> professionSkills = {
    'Plumber': ['Pipe Repair', 'Bathroom Fitting', 'Water Heaters', 'Drainage', 'Emergency Services'],
    'Pipe Fitter': ['Pipe Installation', 'Pipe Repair', 'Leak Detection'],
    'Drainage Specialist': ['Drain Unblocking', 'Sewer Repair', 'Stormwater Systems'],
    'Water Heater Installer': ['Geyser Installation', 'Solar Water Heaters', 'Repairs'],
    'Electrician': ['Wiring', 'DB Boards', 'Fault Finding', 'Lighting Installation', 'Emergency Services'],
    'Solar Installer': ['Solar Panels', 'Inverters', 'Battery Systems'],
    'Appliance Repair Technician': ['Fridges', 'Washing Machines', 'Stoves', 'Microwaves'],
    'House Painter': ['Interior Painting', 'Exterior Painting', 'Wall Prep', 'Waterproofing'],
    'Decorator': ['Wallpaper', 'Feature Walls', 'Colour Consulting'],
    'Spray Painter': ['Spray Finishing', 'Vehicle Painting'],
    'Carpenter': ['Furniture Repair', 'Custom Builds', 'Door Fitting', 'Roofing'],
    'Furniture Maker': ['Custom Furniture', 'Wood Finishing'],
    'Cabinet Maker': ['Kitchen Cabinets', 'Built-in Cupboards'],
    'Roofer': ['Roof Repair', 'Roof Installation', 'Gutter Fitting'],
    'Gardener': ['Lawn Mowing', 'Hedge Trimming', 'Garden Design', 'Irrigation'],
    'Landscaper': ['Garden Design', 'Paving', 'Irrigation Systems'],
    'Tree Feller': ['Tree Felling', 'Stump Removal', 'Pruning'],
    'House Cleaner': ['Deep Cleaning', 'Regular Cleaning', 'Move-in/Move-out Cleaning'],
    'Office Cleaner': ['Office Cleaning', 'Window Cleaning', 'Sanitizing'],
    'Laundry Service': ['Washing', 'Ironing', 'Dry Cleaning Pickup'],
    'Carpet Cleaner': ['Carpet Shampooing', 'Upholstery Cleaning'],
    'Auto Mechanic': ['Engine Repair', 'Brakes', 'Servicing', 'Diagnostics'],
    'Motorcycle Mechanic': ['Engine Repair', 'Servicing', 'Tyres'],
    'Diesel Mechanic': ['Diesel Engines', 'Fleet Servicing'],
    'Panel Beater': ['Dent Repair', 'Spray Painting', 'Accident Repair'],
    'Hairdresser': ['Braiding', 'Weaving', 'Haircuts', 'Colouring', 'Relaxing'],
    'Barber': ['Haircuts', 'Beard Grooming', 'Line-ups'],
    'Makeup Artist': ['Bridal Makeup', 'Event Makeup', 'Photoshoot Makeup'],
    'Nail Technician': ['Manicure', 'Pedicure', 'Gel Nails', 'Nail Art'],
    'Massage Therapist': ['Deep Tissue', 'Relaxation Massage', 'Sports Massage'],
    'Primary School Tutor': ['Maths', 'English', 'Setswana', 'Science'],
    'High School Tutor': ['Maths', 'Physical Science', 'Biology', 'Accounting', 'English'],
    'Music Teacher': ['Piano', 'Guitar', 'Voice Coaching'],
    'Language Tutor': ['English', 'Setswana', 'French'],
    'Welder': ['Arc Welding', 'MIG Welding', 'Gate & Fence Fabrication', 'Structural Welding'],
    'Fabricator': ['Steel Fabrication', 'Custom Metalwork'],
    'Steel Fixer': ['Reinforcement Fixing', 'Concrete Structures'],
    'Bricklayer': ['Wall Building', 'Foundations', 'Paving'],
    'Mason': ['Stonework', 'Block Laying'],
    'Plasterer': ['Wall Plastering', 'Ceiling Plastering', 'Rhino Board'],
    'Tiler': ['Floor Tiling', 'Wall Tiling', 'Bathroom Tiling'],
    'Flooring Installer': ['Laminate Flooring', 'Vinyl Flooring', 'Tiling'],
    'Security Guard': ['Access Control', 'Patrols', 'Event Security'],
    'Bouncer': ['Event Security', 'Crowd Control'],
    'Alarm Installer': ['Alarm Systems', 'CCTV Installation'],
    'Babysitter': ['Infant Care', 'Homework Help', 'Meal Prep'],
    'Nanny': ['Full-time Childcare', 'Infant Care', 'Meal Prep'],
    'Au Pair': ['Live-in Childcare', 'Light Housekeeping'],
    'Photographer': ['Weddings', 'Portraits', 'Events', 'Product Photography'],
    'Videographer': ['Weddings', 'Events', 'Promotional Videos'],
    'Photo Editor': ['Retouching', 'Colour Grading'],
    'Event Decorator': ['Weddings', 'Birthdays', 'Corporate Events', 'Balloon Décor'],
    'DJ': ['Weddings', 'Parties', 'Corporate Events'],
    'Caterer': ['Weddings', 'Corporate Catering', 'Private Chef'],
    'MC / Host': ['Weddings', 'Corporate Events', 'Parties'],
  };

  static const List<String> _genericSkills = ['Professional', 'Reliable', 'Punctual', 'Experienced'];

  /// Icon shown for a category in ServiceCategoriesScreen's grid — used
  /// as a fallback wherever categoryImages doesn't have a photo yet.
  static const Map<String, IconData> categoryIcons = {
    'Plumbing': Icons.plumbing_outlined,
    'Electrical': Icons.electrical_services_outlined,
    'Painting': Icons.format_paint_outlined,
    'Carpentry': Icons.handyman_outlined,
    'Gardening': Icons.grass_outlined,
    'Cleaning': Icons.cleaning_services_outlined,
    'Mechanics': Icons.car_repair_outlined,
    'Beauty & Cosmetics': Icons.face_outlined,
    'Tutoring': Icons.school_outlined,
    'Welding': Icons.construction_outlined,
    'Bricklaying': Icons.foundation_outlined,
    'Tiling': Icons.grid_on_outlined,
    'Security': Icons.security_outlined,
    'Childcare': Icons.child_care_outlined,
    'Photography': Icons.camera_alt_outlined,
    'Event Services': Icons.celebration_outlined,
  };

  /// Photo shown on each category's card in ServiceCategoriesScreen,
  /// bundled as an asset (see pubspec.yaml note in the accompanying
  /// message). Any category not yet in this map just falls back to its
  /// icon (iconFor) instead of breaking — so photos can be added one at
  /// a time rather than needing all 16 up front.
  static const Map<String, String> categoryImages = {
    'Plumbing': 'lib/assets/images/categories/plumbing.jpeg',
    'Electrical': 'lib/assets/images/categories/electrical.jpeg',
    'Painting': 'lib/assets/images/categories/painting.jpeg',
    'Carpentry': 'lib/assets/images/categories/carpentry.jpeg',
    'Gardening': 'lib/assets/images/categories/gardening.jpeg',
    'Cleaning': 'lib/assets/images/categories/cleaning.jpeg',
    'Mechanics': 'lib/assets/images/categories/mechanics.jpeg',
    'Beauty & Cosmetics': 'lib/assets/images/categories/beauty_cosmetics.jpeg',
    'Tutoring': 'lib/assets/images/categories/tutoring.jpeg',
    'Welding': 'lib/assets/images/categories/welding.jpeg',
    'Bricklaying': 'lib/assets/images/categories/bricklaying.jpeg',
    'Tiling': 'lib/assets/images/categories/tiling.jpeg',
    'Security': 'lib/assets/images/categories/security.jpeg',
    'Childcare': 'lib/assets/images/categories/childcare.jpeg',
    'Photography': 'lib/assets/images/categories/photography.jpeg',
    'Event Services': 'lib/assets/images/categories/event_services.jpeg',
  };

  /// The plural label used app-wide (dashboard grid, search filters, quick
  /// category chips) for a given category name. Falls back to the
  /// category name itself when no special pluralization is needed.
  static const Map<String, String> _filterLabels = {
    'Plumbing': 'Plumbers',
    'Electrical': 'Electricians',
    'Painting': 'Painters',
    'Carpentry': 'Carpenters',
    'Gardening': 'Gardeners',
    'Cleaning': 'Cleaners',
    'Mechanics': 'Mechanics',
    'Beauty & Cosmetics': 'Beauty & Cosmetics',
    'Tutoring': 'Tutors',
    'Welding': 'Welders',
    'Bricklaying': 'Bricklayers',
    'Tiling': 'Tilers',
    'Security': 'Security Guards',
    'Childcare': 'Babysitters',
    'Photography': 'Photographers',
    'Event Services': 'Event Decorators',
  };

  static List<String> get categories => categoryProfessions.keys.toList();

  static List<String> professionsFor(String? category) =>
      category == null ? const [] : (categoryProfessions[category] ?? const []);

  static List<String> skillsFor(String? profession) =>
      profession == null ? _genericSkills : (professionSkills[profession] ?? _genericSkills);

  static IconData iconFor(String category) => categoryIcons[category] ?? Icons.miscellaneous_services_outlined;

  /// Path to a category's photo, or null if none has been added yet.
  /// Callers should fall back to iconFor(category) when this is null.
  static String? imageFor(String category) => categoryImages[category];

  static String filterLabelFor(String? category) =>
      category == null ? 'Other' : (_filterLabels[category] ?? category);

  /// Best-effort category for workers who registered before the category
  /// field existed and only have a free-text `profession` string saved.
  /// Looks the profession up in [categoryProfessions]; returns null if it
  /// can't find a match (caller should fall back to "Other").
  static String? categoryForLegacyProfession(String? profession) {
    if (profession == null) return null;
    for (final entry in categoryProfessions.entries) {
      if (entry.value.any((p) => p.toLowerCase() == profession.toLowerCase())) {
        return entry.key;
      }
    }
    return null;
  }
}