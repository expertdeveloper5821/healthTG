class ApiGameModel {
  const ApiGameModel({
    required this.id,
    required this.name,
    required this.url,
    this.description,
    this.position,
    this.bodyTrackRequired = false,
    this.active = true,
  });

  final int id;
  final String name;
  final String url;
  final String? description;
  final int? position;
  final bool bodyTrackRequired;
  final bool active;

  factory ApiGameModel.fromJson(Map<String, dynamic> json) {
    return ApiGameModel(
      id: _parseInt(json['id']),
      name: json['name']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      description: json['description']?.toString(),
      position: json['position'] == null ? null : _parseInt(json['position']),
      bodyTrackRequired: _parseBool(json['body_track_required']),
      // Login response uses `is_enable`; the /games API endpoint uses `active`.
      // Prefer `is_enable` (patient-specific toggle) over `active` (global flag).
      active: _parseBool(
        json['is_enable'] ?? json['active'],
        defaultValue: true,
      ),
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _parseBool(dynamic value, {bool defaultValue = false}) {
    if (value is bool) return value;
    if (value == null) return defaultValue;
    final s = value.toString().trim().toLowerCase();
    return s == 'true' || s == '1';
  }

  String get displayName {
    if (name.isEmpty) return 'Game';
    return name[0].toUpperCase() + name.substring(1);
  }
}
