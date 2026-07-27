class ServiceCategory {
  final String id;
  final String name;
  final List<Profession> professions;

  ServiceCategory({
    required this.id,
    required this.name,
    required this.professions,
  });
}

class Profession {
  final String id;
  final String name;
  final List<String> defaultSkills;

  Profession({
    required this.id,
    required this.name,
    required this.defaultSkills,
  });
}
