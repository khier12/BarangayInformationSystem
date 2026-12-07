import '../services/app_version.dart';

class AppVersionInfo {
  const AppVersionInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedVersion,
    required this.downloadUrl,
    required this.releaseNotes,
  });

  final String latestVersion;
  final int latestBuild;
  final String minSupportedVersion;
  final String downloadUrl;
  final String releaseNotes;

  bool get hasUpdate => AppVersionConfig.isUpdateAvailable(
        latestVersion: latestVersion,
        latestBuild: latestBuild,
      );

  bool get isRequired => AppVersionConfig.isUpdateRequired(
        minSupportedVersion: minSupportedVersion,
      );

  bool get hasDownloadUrl => downloadUrl.trim().isNotEmpty;

  factory AppVersionInfo.fromJson(Map<String, dynamic> json) {
    return AppVersionInfo(
      latestVersion:
          (json['latest_version'] as String?)?.trim() ?? AppVersionConfig.currentVersion,
      latestBuild: (json['latest_build'] as num?)?.toInt() ?? AppVersionConfig.currentBuild,
      minSupportedVersion:
          (json['min_supported_version'] as String?)?.trim() ?? AppVersionConfig.currentVersion,
      downloadUrl: (json['download_url'] as String?)?.trim() ?? '',
      releaseNotes: (json['release_notes'] as String?)?.trim() ??
          'Latest improvements and fixes for Kay-Anlog Connect.',
    );
  }
}

class HouseholdModel {
  const HouseholdModel({
    required this.id,
    required this.householdNumber,
    required this.householdHead,
    required this.address,
    this.membersCount,
  });

  final int id;
  final String householdNumber;
  final String householdHead;
  final String address;
  final int? membersCount;

  factory HouseholdModel.fromJson(Map<String, dynamic> json) {
    return HouseholdModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      householdNumber: (json['household_number'] as String?) ?? '',
      householdHead: (json['household_head'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      membersCount: (json['members_count'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_number': householdNumber,
        'household_head': householdHead,
        'address': address,
        'members_count': membersCount,
      };
}

class ResidentModel {
  const ResidentModel({
    required this.id,
    required this.residentCode,
    required this.firstName,
    this.middleName,
    required this.lastName,
    required this.fullName,
    this.birthdate,
    this.age,
    this.gender,
    this.civilStatus,
    required this.address,
    this.contactNumber,
    required this.isVoter,
    this.household,
  });

  final int id;
  final String residentCode;
  final String firstName;
  final String? middleName;
  final String lastName;
  final String fullName;
  final String? birthdate;
  final int? age;
  final String? gender;
  final String? civilStatus;
  final String address;
  final String? contactNumber;
  final bool isVoter;
  final HouseholdModel? household;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'KA';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory ResidentModel.fromJson(Map<String, dynamic> json) {
    return ResidentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      residentCode: (json['resident_code'] as String?) ?? '',
      firstName: (json['first_name'] as String?) ?? '',
      middleName: json['middle_name'] as String?,
      lastName: (json['last_name'] as String?) ?? '',
      fullName: (json['full_name'] as String?) ?? '',
      birthdate: json['birthdate'] as String?,
      age: (json['age'] as num?)?.toInt(),
      gender: json['gender'] as String?,
      civilStatus: json['civil_status'] as String?,
      address: (json['address'] as String?) ?? '',
      contactNumber: json['contact_number'] as String?,
      isVoter: (json['is_voter'] as bool?) ?? false,
      household: json['household'] is Map<String, dynamic>
          ? HouseholdModel.fromJson(json['household'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'resident_code': residentCode,
        'first_name': firstName,
        'middle_name': middleName,
        'last_name': lastName,
        'full_name': fullName,
        'birthdate': birthdate,
        'age': age,
        'gender': gender,
        'civil_status': civilStatus,
        'address': address,
        'contact_number': contactNumber,
        'is_voter': isVoter,
        'household': household?.toJson(),
      };
}

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.residentId,
    required this.isVerifiedResident,
    this.resident,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final int? residentId;
  final bool isVerifiedResident;
  final ResidentModel? resident;

  String get firstName {
    if (resident != null && resident!.firstName.isNotEmpty) {
      return resident!.firstName;
    }
    return name.trim().split(' ').first;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'resident',
      residentId: (json['resident_id'] as num?)?.toInt(),
      isVerifiedResident: (json['is_verified_resident'] as bool?) ?? false,
      resident: json['resident'] is Map<String, dynamic>
          ? ResidentModel.fromJson(json['resident'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'resident_id': residentId,
        'is_verified_resident': isVerifiedResident,
        'resident': resident?.toJson(),
      };
}

class ServiceCatalogItem {
  const ServiceCatalogItem({
    required this.type,
    required this.feeAmount,
    required this.feeLabel,
    required this.category,
    required this.badge,
    required this.subtitle,
    required this.summary,
    required this.turnaround,
    required this.validity,
    required this.requirements,
    required this.steps,
  });

  final String type;
  final double feeAmount;
  final String feeLabel;
  final String category;
  final String badge;
  final String subtitle;
  final String summary;
  final String turnaround;
  final String validity;
  final List<String> requirements;
  final List<String> steps;

  factory ServiceCatalogItem.fromJson(Map<String, dynamic> json) {
    return ServiceCatalogItem(
      type: (json['type'] as String?) ?? '',
      feeAmount: (json['fee_amount'] as num?)?.toDouble() ?? 0,
      feeLabel: (json['fee_label'] as String?) ?? 'Free',
      category: (json['category'] as String?) ?? 'Clearance',
      badge: (json['badge'] as String?) ?? 'Official',
      subtitle: (json['subtitle'] as String?) ?? '',
      summary: (json['summary'] as String?) ?? '',
      turnaround: (json['turnaround'] as String?) ?? 'Same-Day',
      validity: (json['validity'] as String?) ?? '6 Months',
      requirements: (json['requirements'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      steps: (json['steps'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class IncidentCategoryItem {
  const IncidentCategoryItem({
    required this.key,
    required this.label,
    required this.team,
    required this.teamLabel,
  });

  final String key;
  final String label;
  final String team;
  final String teamLabel;

  factory IncidentCategoryItem.fromJson(Map<String, dynamic> json) {
    return IncidentCategoryItem(
      key: (json['key'] as String?) ?? 'other',
      label: (json['label'] as String?) ?? 'Other',
      team: (json['team'] as String?) ?? 'admin',
      teamLabel: (json['team_label'] as String?) ?? 'Barangay Staff',
    );
  }
}

class PaymentModel {
  const PaymentModel({
    required this.publicId,
    required this.provider,
    required this.amount,
    required this.status,
    this.receiptNumber,
    this.checkoutUrl,
    this.paidAt,
    this.expiresAt,
  });

  final String publicId;
  final String provider;
  final double amount;
  final String status;
  final String? receiptNumber;
  final String? checkoutUrl;
  final DateTime? paidAt;
  final DateTime? expiresAt;

  bool get isOnline => provider == 'maya' || provider == 'paypal';

  String get providerLabel {
    return switch (provider) {
      'cash' => 'Cash at Barangay Hall',
      'maya' => 'Maya / QRPh',
      'paypal' => 'PayPal',
      _ => provider,
    };
  }

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      publicId: (json['public_id'] as String?) ?? '',
      provider: (json['provider'] as String?) ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      status: (json['status'] as String?) ?? 'pending',
      receiptNumber: json['receipt_number'] as String?,
      checkoutUrl: json['checkout_url'] as String?,
      paidAt: json['paid_at'] is String ? DateTime.tryParse(json['paid_at'] as String) : null,
      expiresAt: json['expires_at'] is String ? DateTime.tryParse(json['expires_at'] as String) : null,
    );
  }
}

class BlotterUpdateModel {
  const BlotterUpdateModel({
    required this.id,
    required this.status,
    required this.message,
    this.createdAt,
  });

  final int id;
  final String status;
  final String message;
  final DateTime? createdAt;

  String get statusLabel => status == 'Mediation' ? 'Under Mediation' : status;

  factory BlotterUpdateModel.fromJson(Map<String, dynamic> json) {
    return BlotterUpdateModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'Pending',
      message: (json['message'] as String?) ?? '',
      createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
    );
  }
}

class BlotterModel {
  const BlotterModel({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.hearingAt,
    this.updates = const [],
  });

  final int id;
  final String status;
  final String statusLabel;
  final DateTime? hearingAt;
  final List<BlotterUpdateModel> updates;

  bool get isClosed => status == 'Settled' || status == 'Dismissed';
  bool get isActive => !isClosed;

  factory BlotterModel.fromJson(Map<String, dynamic> json) {
    final status = (json['status'] as String?) ?? 'Pending';
    final rawUpdates = json['updates'] as List<dynamic>? ?? const [];
    return BlotterModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: status,
      statusLabel: (json['status_label'] as String?) ??
          (status == 'Mediation' ? 'Under Mediation' : status),
      hearingAt: json['hearing_at'] is String ? DateTime.tryParse(json['hearing_at'] as String) : null,
      updates: rawUpdates
          .whereType<Map<String, dynamic>>()
          .map(BlotterUpdateModel.fromJson)
          .toList(),
    );
  }
}

class ServiceRequestModel {
  const ServiceRequestModel({
    required this.id,
    required this.referenceNumber,
    required this.type,
    required this.title,
    this.certificateType,
    this.purpose,
    required this.feeAmount,
    required this.feeLabel,
    this.respondent,
    this.incident,
    this.incidentDate,
    required this.status,
    required this.progressStep,
    this.responseNote,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
    required this.qrPayload,
    this.certificateId,
    this.certificateControlNumber,
    this.certificateReleased = false,
    this.certificateReleasedAt,
    this.certificateClaimedBy,
    this.blotter,
    this.latestPayment,
  });

  final int id;
  final String referenceNumber;
  final String type;
  final String title;
  final String? certificateType;
  final String? purpose;
  final double feeAmount;
  final String feeLabel;
  final String? respondent;
  final String? incident;
  final String? incidentDate;
  final String status;
  final int progressStep;
  final String? responseNote;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String qrPayload;
  final int? certificateId;
  final String? certificateControlNumber;
  final bool certificateReleased;
  final DateTime? certificateReleasedAt;
  final String? certificateClaimedBy;
  final BlotterModel? blotter;
  final PaymentModel? latestPayment;

  bool get isCertificate => type == 'certificate';
  bool get isBlotter => type == 'blotter';
  bool get isAwaitingPayment => status == 'Awaiting Payment' && isCertificate && feeAmount > 0;
  bool get isForPickup =>
      isCertificate && status == 'Completed' && certificateId != null && !certificateReleased;
  bool get isReleased => isCertificate && status == 'Completed' && certificateReleased;
  bool get hasActiveBlotter => isBlotter && status == 'Completed' && (blotter?.isActive ?? false);
  bool get hasClosedBlotter => isBlotter && status == 'Completed' && (blotter?.isClosed ?? false);

  /// Human-friendly status shown on badges so residents immediately know
  /// whether a certificate is for pickup/released or where a blotter case stands.
  String get displayStatus {
    if (isCertificate && status == 'Completed') {
      if (certificateReleased) return 'Released';
      if (certificateId != null) return 'For Pickup';
    }
    if (isBlotter && status == 'Completed' && blotter != null) {
      return blotter!.statusLabel;
    }
    return status;
  }

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    final certMap = json['certificate'] is Map<String, dynamic>
        ? json['certificate'] as Map<String, dynamic>
        : null;
    final certId = (certMap?['id'] as num?)?.toInt();
    final certControl = (certMap?['control_number'] as String?) ??
        (certId != null ? 'CERT-${certId.toString().padLeft(4, '0')}' : null);
    final blotterMap = json['blotter'] is Map<String, dynamic>
        ? json['blotter'] as Map<String, dynamic>
        : null;

    return ServiceRequestModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      referenceNumber: (json['reference_number'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'certificate',
      title: (json['title'] as String?) ?? 'Service Request',
      certificateType: json['certificate_type'] as String?,
      purpose: json['purpose'] as String?,
      feeAmount: (json['fee_amount'] as num?)?.toDouble() ?? 0,
      feeLabel: (json['fee_label'] as String?) ?? 'Free',
      respondent: json['respondent'] as String?,
      incident: json['incident'] as String?,
      incidentDate: json['incident_date'] as String?,
      status: (json['status'] as String?) ?? 'Pending',
      progressStep: (json['progress_step'] as num?)?.toInt() ?? 1,
      responseNote: json['response_note'] as String?,
      reviewedAt: json['reviewed_at'] is String ? DateTime.tryParse(json['reviewed_at'] as String) : null,
      createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      updatedAt: json['updated_at'] is String ? DateTime.tryParse(json['updated_at'] as String) : null,
      qrPayload: (json['qr_payload'] as String?) ?? '',
      certificateId: certId,
      certificateControlNumber: certControl,
      certificateReleased: (certMap?['is_released'] as bool?) ?? false,
      certificateReleasedAt: certMap?['released_at'] is String
          ? DateTime.tryParse(certMap!['released_at'] as String)
          : null,
      certificateClaimedBy: certMap?['claimed_by'] as String?,
      blotter: blotterMap != null ? BlotterModel.fromJson(blotterMap) : null,
      latestPayment: json['latest_payment'] is Map<String, dynamic>
          ? PaymentModel.fromJson(json['latest_payment'] as Map<String, dynamic>)
          : null,
    );
  }
}

class IncidentUpdateModel {
  const IncidentUpdateModel({
    required this.id,
    required this.status,
    required this.message,
    this.author,
    this.createdAt,
  });

  final int id;
  final String status;
  final String message;
  final String? author;
  final DateTime? createdAt;

  factory IncidentUpdateModel.fromJson(Map<String, dynamic> json) {
    return IncidentUpdateModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      author: json['author'] as String?,
      createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
    );
  }
}

class IncidentReportModel {
  const IncidentReportModel({
    required this.id,
    required this.referenceNumber,
    required this.category,
    required this.categoryLabel,
    required this.description,
    required this.location,
    this.occurredAt,
    required this.keepIdentityConfidential,
    required this.hasEvidence,
    this.evidenceOriginalName,
    required this.status,
    required this.suggestedTeamLabel,
    this.assignedTeamLabel,
    this.createdAt,
    required this.updates,
  });

  final int id;
  final String referenceNumber;
  final String category;
  final String categoryLabel;
  final String description;
  final String location;
  final DateTime? occurredAt;
  final bool keepIdentityConfidential;
  final bool hasEvidence;
  final String? evidenceOriginalName;
  final String status;
  final String suggestedTeamLabel;
  final String? assignedTeamLabel;
  final DateTime? createdAt;
  final List<IncidentUpdateModel> updates;

  factory IncidentReportModel.fromJson(Map<String, dynamic> json) {
    return IncidentReportModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      referenceNumber: (json['reference_number'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'other',
      categoryLabel: (json['category_label'] as String?) ?? 'Incident',
      description: (json['description'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      occurredAt: json['occurred_at'] is String ? DateTime.tryParse(json['occurred_at'] as String) : null,
      keepIdentityConfidential: (json['keep_identity_confidential'] as bool?) ?? false,
      hasEvidence: (json['has_evidence'] as bool?) ?? false,
      evidenceOriginalName: json['evidence_original_name'] as String?,
      status: (json['status'] as String?) ?? 'Submitted',
      suggestedTeamLabel: (json['suggested_team_label'] as String?) ?? 'Barangay Staff',
      assignedTeamLabel: json['assigned_team_label'] as String?,
      createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      updates: (json['updates'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(IncidentUpdateModel.fromJson)
          .toList(),
    );
  }
}

class OfficialSummary {
  const OfficialSummary({
    required this.id,
    required this.name,
    required this.position,
  });

  final int id;
  final String name;
  final String position;

  factory OfficialSummary.fromJson(Map<String, dynamic> json) {
    return OfficialSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      position: (json['position'] as String?) ?? '',
    );
  }
}

class BarangayAdvisoryModel {
  const BarangayAdvisoryModel({
    required this.id,
    required this.title,
    required this.category,
    required this.categoryLabel,
    required this.severity,
    required this.severityLabel,
    required this.message,
    this.affectedScope,
    this.sourceLabel,
    this.sourceUrl,
    this.isAutoSuggested = false,
    this.publishedAt,
    this.expiresAt,
  });

  final int id;
  final String title;
  final String category;
  final String categoryLabel;
  final String severity;
  final String severityLabel;
  final String message;
  final String? affectedScope;
  final String? sourceLabel;
  final String? sourceUrl;
  final bool isAutoSuggested;
  final DateTime? publishedAt;
  final DateTime? expiresAt;

  bool get isUrgent => severity == 'danger';

  factory BarangayAdvisoryModel.fromJson(Map<String, dynamic> json) {
    return BarangayAdvisoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'general',
      categoryLabel: (json['category_label'] as String?) ?? 'Barangay Advisory',
      severity: (json['severity'] as String?) ?? 'info',
      severityLabel: (json['severity_label'] as String?) ?? 'Advisory',
      message: (json['message'] as String?) ?? '',
      affectedScope: json['affected_scope'] as String?,
      sourceLabel: json['source_label'] as String?,
      sourceUrl: json['source_url'] as String?,
      isAutoSuggested: (json['is_auto_suggested'] as bool?) ?? false,
      publishedAt: json['published_at'] is String ? DateTime.tryParse(json['published_at'] as String) : null,
      expiresAt: json['expires_at'] is String ? DateTime.tryParse(json['expires_at'] as String) : null,
    );
  }
}

class EarthquakeAlertModel {
  const EarthquakeAlertModel({
    required this.magnitude,
    required this.place,
    required this.occurredHuman,
    this.distanceKm,
    this.url,
  });

  final double magnitude;
  final String place;
  final String occurredHuman;
  final int? distanceKm;
  final String? url;

  factory EarthquakeAlertModel.fromJson(Map<String, dynamic> json) {
    return EarthquakeAlertModel(
      magnitude: (json['magnitude'] as num?)?.toDouble() ?? 0,
      place: (json['place'] as String?) ?? 'Nearby Luzon',
      occurredHuman: (json['occurred_human'] as String?) ?? 'Recently',
      distanceKm: (json['distance_km'] as num?)?.toInt(),
      url: json['url'] as String?,
    );
  }
}

class SuspensionNewsModel {
  const SuspensionNewsModel({
    required this.title,
    required this.source,
    required this.publishedHuman,
    this.url,
  });

  final String title;
  final String source;
  final String publishedHuman;
  final String? url;

  factory SuspensionNewsModel.fromJson(Map<String, dynamic> json) {
    return SuspensionNewsModel(
      title: (json['title'] as String?) ?? '',
      source: (json['source'] as String?) ?? 'Local News',
      publishedHuman: (json['published_human'] as String?) ?? 'Recent',
      url: json['url'] as String?,
    );
  }
}

class CivicSafetyModel {
  const CivicSafetyModel({
    required this.live,
    required this.location,
    required this.overallLevel,
    required this.overallLabel,
    this.updatedAt,
    this.weatherAvailable = false,
    this.weatherLevel = 'ok',
    this.temperatureC,
    this.heatIndexC,
    this.peakHeatIndexC,
    this.heatCategory = 'Normal',
    this.heatGuidance = '',
    this.conditionLabel = '',
    this.rainProbabilityPct = 0,
    this.rainMm = 0,
    this.windGustsKmh = 0,
    this.airAvailable = false,
    this.airLevel = 'ok',
    this.usAqi,
    this.pm25,
    this.pm10,
    this.so2,
    this.airCategory = 'Good',
    this.airGuidance = '',
    this.quakesAvailable = false,
    this.quakesLevel = 'ok',
    this.earthquakes = const [],
    this.suspensionDetected = false,
    this.suspensionNews = const [],
  });

  final bool live;
  final String location;
  final String overallLevel;
  final String overallLabel;
  final DateTime? updatedAt;
  final bool weatherAvailable;
  final String weatherLevel;
  final double? temperatureC;
  final double? heatIndexC;
  final double? peakHeatIndexC;
  final String heatCategory;
  final String heatGuidance;
  final String conditionLabel;
  final int rainProbabilityPct;
  final double rainMm;
  final double windGustsKmh;
  final bool airAvailable;
  final String airLevel;
  final int? usAqi;
  final double? pm25;
  final double? pm10;
  final double? so2;
  final String airCategory;
  final String airGuidance;
  final bool quakesAvailable;
  final String quakesLevel;
  final List<EarthquakeAlertModel> earthquakes;
  final bool suspensionDetected;
  final List<SuspensionNewsModel> suspensionNews;

  EarthquakeAlertModel? get latestQuake => earthquakes.isNotEmpty ? earthquakes.first : null;

  factory CivicSafetyModel.fromJson(Map<String, dynamic> json) {
    final weather = json['weather'] as Map<String, dynamic>? ?? const {};
    final air = json['air_quality'] as Map<String, dynamic>? ?? const {};
    final quakes = json['earthquakes'] as Map<String, dynamic>? ?? const {};
    final news = json['suspension_news'] as Map<String, dynamic>? ?? const {};

    return CivicSafetyModel(
      live: (json['live'] as bool?) ?? false,
      location: (json['location'] as String?) ?? 'Barangay Kay-Anlog, Calamba City',
      overallLevel: (json['overall_level'] as String?) ?? 'ok',
      overallLabel: (json['overall_label'] as String?) ?? 'Normal Civic Conditions',
      updatedAt: json['updated_at'] is String ? DateTime.tryParse(json['updated_at'] as String) : null,
      weatherAvailable: (weather['available'] as bool?) ?? false,
      weatherLevel: (weather['level'] as String?) ?? 'ok',
      temperatureC: (weather['temperature_c'] as num?)?.toDouble(),
      heatIndexC: (weather['heat_index_c'] as num?)?.toDouble(),
      peakHeatIndexC: (weather['peak_heat_index_c'] as num?)?.toDouble(),
      heatCategory: (weather['heat_category'] as String?) ?? 'Normal',
      heatGuidance: (weather['heat_guidance'] as String?) ?? '',
      conditionLabel: (weather['condition_label'] as String?) ?? '',
      rainProbabilityPct: (weather['rain_probability_pct'] as num?)?.toInt() ?? 0,
      rainMm: (weather['rain_mm'] as num?)?.toDouble() ?? 0,
      windGustsKmh: (weather['wind_gusts_kmh'] as num?)?.toDouble() ?? 0,
      airAvailable: (air['available'] as bool?) ?? false,
      airLevel: (air['level'] as String?) ?? 'ok',
      usAqi: (air['us_aqi'] as num?)?.toInt(),
      pm25: (air['pm2_5'] as num?)?.toDouble(),
      pm10: (air['pm10'] as num?)?.toDouble(),
      so2: (air['so2'] as num?)?.toDouble(),
      airCategory: (air['category'] as String?) ?? 'Good',
      airGuidance: (air['guidance'] as String?) ?? '',
      quakesAvailable: (quakes['available'] as bool?) ?? false,
      quakesLevel: (quakes['level'] as String?) ?? 'ok',
      earthquakes: (quakes['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(EarthquakeAlertModel.fromJson)
          .toList(),
      suspensionDetected: (news['detected'] as bool?) ?? false,
      suspensionNews: (news['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SuspensionNewsModel.fromJson)
          .toList(),
    );
  }
}

class DashboardData {
  const DashboardData({
    required this.user,
    required this.requestCounts,
    required this.incidentCounts,
    this.activeRequest,
    required this.recentRequests,
    required this.recentIncidents,
    required this.services,
    required this.incidentCategories,
    required this.tanodName,
    required this.tanodPhone,
    required this.totalResidents,
    required this.totalHouseholds,
    required this.totalCertificates,
    required this.officials,
    this.mayaPaymentEnabled = true,
    this.paypalPaymentEnabled = true,
    this.advisories = const [],
    this.civicSafety,
  });

  final UserModel user;
  final Map<String, int> requestCounts;
  final Map<String, int> incidentCounts;
  final ServiceRequestModel? activeRequest;
  final List<ServiceRequestModel> recentRequests;
  final List<IncidentReportModel> recentIncidents;
  final List<ServiceCatalogItem> services;
  final List<IncidentCategoryItem> incidentCategories;
  final String tanodName;
  final String tanodPhone;
  final int totalResidents;
  final int totalHouseholds;
  final int totalCertificates;
  final List<OfficialSummary> officials;
  final bool mayaPaymentEnabled;
  final bool paypalPaymentEnabled;
  final List<BarangayAdvisoryModel> advisories;
  final CivicSafetyModel? civicSafety;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final reqCountsRaw = json['request_counts'] as Map<String, dynamic>? ?? const {};
    final incCountsRaw = json['incident_counts'] as Map<String, dynamic>? ?? const {};
    final tanodRaw = json['tanod_hotline'] as Map<String, dynamic>? ?? const {};
    final statsRaw = json['barangay_stats'] as Map<String, dynamic>? ?? const {};
    final providersRaw = json['payment_providers'] as Map<String, dynamic>?;

    return DashboardData(
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
      requestCounts: reqCountsRaw.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      incidentCounts: incCountsRaw.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      activeRequest: json['active_request'] is Map<String, dynamic>
          ? ServiceRequestModel.fromJson(json['active_request'] as Map<String, dynamic>)
          : null,
      recentRequests: (json['recent_requests'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ServiceRequestModel.fromJson)
          .toList(),
      recentIncidents: (json['recent_incidents'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(IncidentReportModel.fromJson)
          .toList(),
      services: (json['services'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ServiceCatalogItem.fromJson)
          .toList(),
      incidentCategories: (json['incident_categories'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(IncidentCategoryItem.fromJson)
          .toList(),
      tanodName: (tanodRaw['contact_name'] as String?) ?? 'Barangay Kay-Anlog Tanod Desk',
      tanodPhone: (tanodRaw['phone'] as String?) ?? '(049) 545-8120',
      totalResidents: (statsRaw['residents'] as num?)?.toInt() ?? 0,
      totalHouseholds: (statsRaw['households'] as num?)?.toInt() ?? 0,
      totalCertificates: (statsRaw['certificates_issued'] as num?)?.toInt() ?? 0,
      officials: (json['officials'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OfficialSummary.fromJson)
          .toList(),
      mayaPaymentEnabled: (providersRaw?['maya'] as bool?) ?? true,
      paypalPaymentEnabled: (providersRaw?['paypal'] as bool?) ?? true,
      advisories: (json['advisories'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BarangayAdvisoryModel.fromJson)
          .toList(),
      civicSafety: json['civic_safety'] is Map<String, dynamic>
          ? CivicSafetyModel.fromJson(json['civic_safety'] as Map<String, dynamic>)
          : null,
    );
  }
}
