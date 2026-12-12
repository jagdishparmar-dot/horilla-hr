/// UI hints from the server — not authorization. Endpoints still enforce perms.
class Capabilities {
  const Capabilities({
    required this.role,
    required this.permissions,
    required this.features,
    this.currencySymbol,
    this.serverVersion,
  });

  final String role;
  final Map<String, bool> permissions;
  final Map<String, bool> features;
  final String? currencySymbol;
  final String? serverVersion;

  static const empty = Capabilities(
    role: 'employee',
    permissions: {},
    features: {},
  );

  bool can(String permission) => permissions[permission] ?? false;
  bool has(String feature) => features[feature] ?? false;

  bool get isManager => role == 'manager' || role == 'hrexec';
  bool get isHrExec => role == 'hrexec';

  static Capabilities fromJson(Map<String, dynamic>? json) {
    if (json == null) return empty;
    final currency = json['currency_symbol'];
    final version = json['version'];
    return Capabilities(
      role: json['role'] is String ? json['role'] as String : 'employee',
      permissions: _bools(json['permissions']),
      features: _bools(json['features']),
      currencySymbol: currency is String && currency.isNotEmpty
          ? currency
          : null,
      serverVersion: version is String && version.isNotEmpty ? version : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'role': role,
    'permissions': permissions,
    'features': features,
    if (currencySymbol != null) 'currency_symbol': currencySymbol,
    if (serverVersion != null) 'version': serverVersion,
  };

  static Map<String, bool> _bools(Object? value) {
    if (value is! Map) return const {};
    final result = <String, bool>{};
    value.forEach((key, v) {
      if (key is String && v is bool) result[key] = v;
    });
    return result;
  }
}

class AuthSession {
  const AuthSession({
    required this.employeeId,
    required this.fullName,
    this.avatarUrl,
    this.geoFencing = false,
    this.faceDetectionEnabled = false,
    this.faceDetectionImageUrl,
    this.capabilities = Capabilities.empty,
  });

  final int employeeId;
  final String fullName;
  final String? avatarUrl;
  final bool geoFencing;

  /// Company toggle from login `face_detection` — gates enrolment + punch check.
  final bool faceDetectionEnabled;

  /// Existing reference photo URL when the employee already enrolled (optional UI).
  final String? faceDetectionImageUrl;
  final Capabilities capabilities;

  bool get isManager => capabilities.isManager;

  factory AuthSession.fromLoginJson(Map<String, dynamic> json) {
    final employee = json['employee'] as Map<String, dynamic>? ?? {};
    final capsRaw = json['capabilities'];
    final image = json['face_detection_image'];
    return AuthSession(
      employeeId: employee['id'] as int? ?? 0,
      fullName:
          employee['full_name'] as String? ??
          employee['employee_first_name'] as String? ??
          'Employee',
      avatarUrl:
          employee['employee_profile'] as String? ??
          employee['get_avatar'] as String?,
      geoFencing: json['geo_fencing'] as bool? ?? false,
      faceDetectionEnabled: json['face_detection'] as bool? ?? false,
      faceDetectionImageUrl: image is String && image.isNotEmpty ? image : null,
      capabilities: Capabilities.fromJson(
        capsRaw is Map<String, dynamic> ? capsRaw : null,
      ),
    );
  }

  factory AuthSession.fromStorageJson(Map<String, dynamic> json) {
    final capsRaw = json['capabilities'];
    final image = json['faceDetectionImageUrl'];
    return AuthSession(
      employeeId: json['employeeId'] as int? ?? 0,
      fullName: json['fullName'] as String? ?? 'Employee',
      avatarUrl: json['avatarUrl'] as String?,
      geoFencing: json['geoFencing'] as bool? ?? false,
      faceDetectionEnabled: json['faceDetectionEnabled'] as bool? ?? false,
      faceDetectionImageUrl: image is String && image.isNotEmpty ? image : null,
      capabilities: Capabilities.fromJson(
        capsRaw is Map<String, dynamic> ? capsRaw : null,
      ),
    );
  }

  Map<String, dynamic> toStorageJson() => {
    'employeeId': employeeId,
    'fullName': fullName,
    'avatarUrl': avatarUrl,
    'geoFencing': geoFencing,
    'faceDetectionEnabled': faceDetectionEnabled,
    'faceDetectionImageUrl': faceDetectionImageUrl,
    'capabilities': capabilities.toJson(),
  };

  AuthSession copyWith({
    int? employeeId,
    String? fullName,
    String? avatarUrl,
    bool? geoFencing,
    bool? faceDetectionEnabled,
    String? faceDetectionImageUrl,
    Capabilities? capabilities,
    bool clearFaceImage = false,
  }) {
    return AuthSession(
      employeeId: employeeId ?? this.employeeId,
      fullName: fullName ?? this.fullName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      geoFencing: geoFencing ?? this.geoFencing,
      faceDetectionEnabled: faceDetectionEnabled ?? this.faceDetectionEnabled,
      faceDetectionImageUrl: clearFaceImage
          ? null
          : (faceDetectionImageUrl ?? this.faceDetectionImageUrl),
      capabilities: capabilities ?? this.capabilities,
    );
  }

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? 'there' : parts.first;
  }
}
