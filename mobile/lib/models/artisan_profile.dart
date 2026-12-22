class ArtisanProfile {
  final String name;
  final String language;
  final String craftType;
  final String location;

  const ArtisanProfile({
    required this.name,
    required this.language,
    required this.craftType,
    required this.location,
  });

  @override
  String toString() =>
      'ArtisanProfile(name: $name, language: $language, craftType: $craftType, location: $location)';
}
