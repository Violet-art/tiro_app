class AppConstants {
  // App Information
  static const String appName = 'Tiro App';
  static const String appTagline = 'Connecting Skills to Opportunities';

  // API
  static const String baseUrl = 'https://api.tiroapp.com';

  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'current_user';
  static const String onboardingKey = 'onboarding_complete';

  // Default Values
  static const double defaultPadding = 16.0;
  static const double defaultRadius = 12.0;

  // Animation Durations
  static const Duration shortAnimation = Duration(milliseconds: 300);
  static const Duration mediumAnimation = Duration(milliseconds: 500);

  // User Types
  static const String customer = 'customer';
  static const String worker = 'worker';

  // Booking Statuses
  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';

  // Service Categories
  static const List<String> serviceCategories = [
    'Domestic workers (maids)',
    'Gardeners',
    'Welders',
    'Mechanics',
    'Plumbers',
    'Electricians',
    'Painters',
    'Carpenters',
    'Furniture makers',
    'Bricklayers',
    'Tilers',
    'Appliance repair technicians',
    'Air conditioning technicians',
    'Movers',
    'Security guards',
    'Babysitters',
    'Tutors',
    'Photographers',
    'Event decorators',
    'Beauty & Hair',
    'Swimming Instructor',
  ];
}
