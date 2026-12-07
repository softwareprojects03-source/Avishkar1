import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_backend.dart';

const List<String> clinicSpecialityCategories = [
  'General Physician',
  'Cardiologist (Heart Specialist)',
  'Dermatologist (Skin Specialist)',
  "Gynaecologist (Women's Health)",
  'Paediatrician (Child Specialist)',
  'Orthopaedic (Bone & Joint Specialist)',
  'Neurologist (Brain & Nerve Specialist)',
  'ENT Specialist',
  'Ophthalmologist (Eye Specialist)',
  'Dentist',
  'Psychiatrist (Mental Health Specialist)',
  'Urologist',
  'Gastroenterologist (Digestive System)',
  'Pulmonologist (Lung Specialist)',
  'Endocrinologist (Diabetes & Hormone Specialist)',
];

enum VisitStatus { waiting, called, completed, skipped }

class Clinic {
  Clinic({
    required this.id,
    required this.doctorName,
    required this.clinicName,
    required this.speciality,
    this.specialityCategory = '',
    this.qualification = '',
    required this.address,
    required this.phone,
    required this.email,
    required this.profilePhoto,
    required this.clinicPhoto,
    required this.morningStart,
    required this.morningEnd,
    required this.eveningStart,
    required this.eveningEnd,
    required this.inviteCode,
    this.degreePhoto = '',
    this.registrationNumber = '',
    this.signatureImage = '',
    this.offersOnlineConsultation = false,
    this.onlineConsultationFee = 0,
    this.paymentQr = '',
    this.queueEnabled = true,
    this.averageMinutes = 10,
    this.minimumEstimatedFee = 0,
    this.maximumEstimatedFee = 0,
    Map<int, ClinicDaySchedule>? weeklySchedule,
  }) : weeklySchedule =
           weeklySchedule ??
           {
             for (var day = 1; day <= 7; day++)
               day: ClinicDaySchedule(
                 morningStart: morningStart,
                 morningEnd: morningEnd,
                 eveningStart: eveningStart,
                 eveningEnd: eveningEnd,
               ),
           };

  final String id;
  String doctorName;
  final String clinicName;
  final String speciality;
  final String specialityCategory;
  final String qualification;
  final String address;
  String phone;
  final String email;
  final String profilePhoto;
  final String clinicPhoto;
  String morningStart;
  String morningEnd;
  String eveningStart;
  String eveningEnd;
  String inviteCode;
  final String degreePhoto;
  final String registrationNumber;
  final String signatureImage;
  bool offersOnlineConsultation;
  int onlineConsultationFee;
  final String paymentQr;
  bool queueEnabled;
  int averageMinutes;
  int minimumEstimatedFee;
  int maximumEstimatedFee;
  final Map<int, ClinicDaySchedule> weeklySchedule;

  Map<String, Object?> toFirestore() => {
    'doctorName': doctorName,
    'clinicName': clinicName,
    'speciality': speciality,
    'specialityCategory': specialityCategory,
    'qualification': qualification,
    'address': address,
    'phone': phone,
    'email': email.toLowerCase(),
    // Data URLs contain whole image files and exceed Firestore's document
    // size limit. Hosted HTTPS image URLs can safely be stored here.
    'profilePhoto': profilePhoto.startsWith('https://') ? profilePhoto : '',
    'clinicPhoto': clinicPhoto.startsWith('https://') ? clinicPhoto : '',
    'degreePhoto': degreePhoto.startsWith('https://') ? degreePhoto : '',
    'registrationNumber': registrationNumber,
    'signatureImage': signatureImage.startsWith('https://') ? signatureImage : '',
    'offersOnlineConsultation': offersOnlineConsultation,
    'onlineConsultationFee': onlineConsultationFee,
    'paymentQr': paymentQr.startsWith('https://') ? paymentQr : '',
    'morningStart': morningStart,
    'morningEnd': morningEnd,
    'eveningStart': eveningStart,
    'eveningEnd': eveningEnd,
    'queueEnabled': queueEnabled,
    'averageMinutes': averageMinutes,
    'minimumEstimatedFee': minimumEstimatedFee,
    'maximumEstimatedFee': maximumEstimatedFee,
    'inviteCode': inviteCode,
    'weeklySchedule': {
      for (final entry in weeklySchedule.entries)
        '${entry.key}': {
          'morningStart': entry.value.morningStart,
          'morningEnd': entry.value.morningEnd,
          'eveningStart': entry.value.eveningStart,
          'eveningEnd': entry.value.eveningEnd,
        },
    },
  };

  static Clinic fromFirestore(String id, Map<String, dynamic> data) {
    final rawSchedule = data['weeklySchedule'];
    final schedule = <int, ClinicDaySchedule>{};
    if (rawSchedule is Map) {
      for (final entry in rawSchedule.entries) {
        final day = int.tryParse('${entry.key}');
        if (day == null || entry.value is! Map) continue;
        final values = Map<String, dynamic>.from(entry.value as Map);
        schedule[day] = ClinicDaySchedule(
          morningStart: values['morningStart'] as String?,
          morningEnd: values['morningEnd'] as String?,
          eveningStart: values['eveningStart'] as String?,
          eveningEnd: values['eveningEnd'] as String?,
        );
      }
    }
    return Clinic(
      id: id,
      doctorName: '${data['doctorName'] ?? ''}',
      clinicName: '${data['clinicName'] ?? ''}',
      speciality: '${data['speciality'] ?? ''}',
      specialityCategory: '${data['specialityCategory'] ?? ''}',
      qualification: '${data['qualification'] ?? ''}',
      address: '${data['address'] ?? ''}',
      phone: '${data['phone'] ?? ''}',
      email: '${data['email'] ?? ''}',
      profilePhoto: '${data['profilePhoto'] ?? ''}',
      clinicPhoto: '${data['clinicPhoto'] ?? ''}',
      degreePhoto: '${data['degreePhoto'] ?? ''}',
      registrationNumber: '${data['registrationNumber'] ?? ''}',
      signatureImage: '${data['signatureImage'] ?? ''}',
      offersOnlineConsultation: data['offersOnlineConsultation'] as bool? ?? false,
      onlineConsultationFee: (data['onlineConsultationFee'] as num?)?.toInt() ?? 0,
      paymentQr: '${data['paymentQr'] ?? ''}',
      morningStart: '${data['morningStart'] ?? ''}',
      morningEnd: '${data['morningEnd'] ?? ''}',
      eveningStart: '${data['eveningStart'] ?? ''}',
      eveningEnd: '${data['eveningEnd'] ?? ''}',
      inviteCode: '${data['inviteCode'] ?? ''}',
      averageMinutes: (data['averageMinutes'] as num?)?.toInt() ?? 10,
      minimumEstimatedFee: (data['minimumEstimatedFee'] as num?)?.toInt() ?? 0,
      maximumEstimatedFee: (data['maximumEstimatedFee'] as num?)?.toInt() ?? 0,
      queueEnabled: data['queueEnabled'] as bool? ?? true,
      weeklySchedule: schedule.isEmpty ? null : schedule,
    );
  }

  bool get morningClosed =>
      weeklySchedule.values.every((schedule) => schedule.morningStart == null);
  bool get eveningClosed =>
      weeklySchedule.values.every((schedule) => schedule.eveningStart == null);

  String get morningTimings =>
      morningClosed ? 'Closed' : '$morningStart–$morningEnd';
  String get eveningTimings =>
      eveningClosed ? 'Closed' : '$eveningStart–$eveningEnd';
  String get timings => 'Morning: $morningTimings  |  Evening: $eveningTimings';

  bool get isWithinConsultationHours {
    final now = TimeOfDay.now();
    final current = now.hour * 60 + now.minute;
    final schedule = weeklySchedule[DateTime.now().weekday];
    if (schedule == null) return false;
    bool inside(String? start, String? end, {bool overnight = false}) {
      if (start == null || end == null) return false;
      final a = parseClock(start);
      final b = parseClock(end);
      if (a == null || b == null || a == b) return false;
      if (b > a) return current >= a && current <= b;
      return overnight && current >= a;
    }

    if (inside(schedule.morningStart, schedule.morningEnd) ||
        inside(schedule.eveningStart, schedule.eveningEnd, overnight: true)) {
      return true;
    }
    final yesterday =
        weeklySchedule[DateTime.now().weekday == 1
            ? 7
            : DateTime.now().weekday - 1];
    final eveningStart = parseClock(yesterday?.eveningStart ?? '');
    final eveningEnd = parseClock(yesterday?.eveningEnd ?? '');
    return eveningStart != null &&
        eveningEnd != null &&
        eveningEnd < eveningStart &&
        current <= eveningEnd;
  }
}

/// Queue days use the clinic's India time. If the final session crosses
/// midnight, bookings keep the prior service-day counter until that session
/// closes. Otherwise, the counter resets when the final session ends.
String clinicQueueSessionId(Clinic clinic, {DateTime? now}) {
  final indiaNow = (now ?? DateTime.now())
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30));
  var serviceDate = DateTime.utc(indiaNow.year, indiaNow.month, indiaNow.day);
  final minutes = indiaNow.hour * 60 + indiaNow.minute;
  final previousDay = serviceDate.subtract(const Duration(days: 1));
  final previousSchedule = clinic.weeklySchedule[previousDay.weekday];
  final previousStart = parseClock(previousSchedule?.eveningStart ?? '');
  final previousEnd = parseClock(previousSchedule?.eveningEnd ?? '');
  if (previousStart != null &&
      previousEnd != null &&
      previousEnd < previousStart &&
      minutes < previousEnd) {
    serviceDate = previousDay;
  } else {
    final todaySchedule = clinic.weeklySchedule[serviceDate.weekday];
    final ends = <int>[];
    for (final pair in [
      (todaySchedule?.morningStart, todaySchedule?.morningEnd),
      (todaySchedule?.eveningStart, todaySchedule?.eveningEnd),
    ]) {
      final start = parseClock(pair.$1 ?? '');
      final end = parseClock(pair.$2 ?? '');
      if (start == null || end == null || start == end) continue;
      ends.add(end < start ? end + 24 * 60 : end);
    }
    if (ends.isNotEmpty && minutes >= ends.reduce((a, b) => a > b ? a : b)) {
      serviceDate = serviceDate.add(const Duration(days: 1));
    }
  }
  final y = serviceDate.year.toString().padLeft(4, '0');
  final m = serviceDate.month.toString().padLeft(2, '0');
  final d = serviceDate.day.toString().padLeft(2, '0');
  return '$y$m$d';
}

class ClinicDaySchedule {
  ClinicDaySchedule({
    this.morningStart,
    this.morningEnd,
    this.eveningStart,
    this.eveningEnd,
  });
  String? morningStart;
  String? morningEnd;
  String? eveningStart;
  String? eveningEnd;
  bool get isClosed => morningStart == null && eveningStart == null;
  String get label {
    final sessions = <String>[];
    if (morningStart != null && morningEnd != null) {
      final explicitPeriod = morningStart!.contains(
        RegExp(r'\b(?:AM|PM)\b', caseSensitive: false),
      );
      sessions.add('${explicitPeriod ? '' : 'AM '}$morningStart–$morningEnd');
    }
    if (eveningStart != null && eveningEnd != null) {
      final explicitPeriod = eveningStart!.contains(
        RegExp(r'\b(?:AM|PM)\b', caseSensitive: false),
      );
      sessions.add('${explicitPeriod ? '' : 'PM '}$eveningStart–$eveningEnd');
    }
    return sessions.isEmpty ? 'Closed' : sessions.join(', ');
  }
}

int? parseClock(String value) {
  final match = RegExp(
    r'^\s*(\d{1,2}):(\d{2})\s*(AM|PM)?\s*$',
    caseSensitive: false,
  ).firstMatch(value);
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  final period = match.group(3)?.toUpperCase();
  if (hour == null || minute == null || minute > 59) return null;
  if (period != null) {
    if (hour < 1 || hour > 12) return null;
    final normalizedHour = (hour % 12) + (period == 'PM' ? 12 : 0);
    return normalizedHour * 60 + minute;
  }
  if (hour > 23) return null;
  return hour * 60 + minute;
}

ImageProvider? profilePhotoProvider(String value) {
  final source = value.trim();
  if (source.isEmpty) return null;
  if (source.startsWith('data:image/')) {
    final separator = source.indexOf(',');
    if (separator < 0) return null;
    try {
      return MemoryImage(base64Decode(source.substring(separator + 1)));
    } on FormatException {
      return null;
    }
  }
  return NetworkImage(source);
}

class Visit {
  Visit({
    required this.id,
    required this.patientName,
    required this.clinicId,
    required this.sessionId,
    required this.token,
    required this.createdAt,
    this.patientEmail = '',
    this.patientPhone = '',
    this.patientUid,
    this.registeredPatient = false,
    this.status = VisitStatus.waiting,
    this.estimatedTurnAt,
    this.expiresAt,
    this.completedAt,
    this.calledAt,
    this.consultationMode = 'offline',
    this.paymentStatus = 'not_required',
    this.paymentReference = '',
    this.onlineRequestId,
  });

  static Visit fromFirestore(
    String id,
    String clinicId,
    Map<String, dynamic> data,
  ) {
    final sessionId = '${data['sessionId'] ?? ''}';
    DateTime dateValue(Object? value) => value is DateTime
        ? value
        : value is Timestamp
        ? value.toDate()
        : DateTime.now();
    DateTime? nullableDateValue(Object? value) => value is DateTime
        ? value
        : value is Timestamp
        ? value.toDate()
        : null;
    return Visit(
      id: '${data['visitId'] ?? id}',
      patientName: '${data['patientName'] ?? 'Patient'}',
      patientEmail: '${data['patientEmail'] ?? ''}',
      patientPhone: '${data['patientPhone'] ?? ''}',
      patientUid: data['patientUid'] as String?,
      clinicId: clinicId,
      sessionId: sessionId,
      token: (data['token'] as num?)?.toInt() ?? int.tryParse(id) ?? 0,
      createdAt: dateValue(data['createdAt']),
      registeredPatient: data['registeredPatient'] as bool? ?? false,
      status: VisitStatus.values.firstWhere(
        (status) => status.name == data['status'],
        orElse: () => VisitStatus.waiting,
      ),
      estimatedTurnAt: nullableDateValue(data['estimatedTurnAt']),
      expiresAt: nullableDateValue(data['expiresAt']),
      calledAt: nullableDateValue(data['calledAt']),
      completedAt: nullableDateValue(data['completedAt']),
      consultationMode: '${data['consultationMode'] ?? 'offline'}',
      paymentStatus: '${data['paymentStatus'] ?? 'not_required'}',
      paymentReference: '${data['paymentReference'] ?? ''}',
      onlineRequestId: data['onlineRequestId'] as String?,
    );
  }

  final String id;
  final String patientName;
  final String clinicId;
  final String sessionId;
  final int token;
  final DateTime createdAt;
  final String patientEmail;
  final String patientPhone;
  final String? patientUid;
  final bool registeredPatient;
  final DateTime? estimatedTurnAt;
  final DateTime? expiresAt;
  DateTime? completedAt;
  DateTime? calledAt;
  final String consultationMode;
  final String paymentStatus;
  final String paymentReference;
  final String? onlineRequestId;
  VisitStatus status;
}

class PatientNotice {
  PatientNotice(this.message, this.createdAt);
  final String message;
  final DateTime createdAt;
}

class DemoStore extends ChangeNotifier {
  DemoStore._({bool useLocalQueueForTesting = false})
    : _useLocalQueueForTesting = useLocalQueueForTesting;

  static final DemoStore instance = DemoStore._();

  @visibleForTesting
  DemoStore.forTesting() : this._(useLocalQueueForTesting: true);

  final bool _useLocalQueueForTesting;

  final List<Clinic> clinics = [];
  final List<Visit> visits = [];
  final Map<String, int> nextToken = {};
  final Map<String, String> receptionistClinic = {};
  String? patientName;
  String? patientEmail;
  String? patientPhone;
  String? staffEmail;
  String? staffRole;
  String? selectedClinicId;
  Timer? _expiryTimer;
  Timer? _queueRefreshTimer;
  final Map<String, List<PatientNotice>> _patientNotices = {};
  final Map<String, Set<int>> _notifiedArrivalThresholds = {};
  final Map<String, VisitStatus> _knownPatientVisitStatuses = {};
  String? _turnCallMessage;
  StreamSubscription? _clinicSubscription;
  final Map<String, StreamSubscription> _visitSubscriptions = {};
  final Map<String, StreamSubscription> _detailSubscriptions = {};
  StreamSubscription? _patientVisitSubscription;
  final Map<String, Map<String, Visit>> _publicVisits = {};
  final Map<String, Map<String, Visit>> _detailVisits = {};
  final Map<String, String> _activeSessionIds = {};
  final Map<String, List<Visit>> _patientHistory = {};
  Timer? _sessionRefreshTimer;

  Future<void> loadFirebaseClinics() async {
    await _clinicSubscription?.cancel();
    for (final subscription in _visitSubscriptions.values) {
      await subscription.cancel();
    }
    for (final subscription in _detailSubscriptions.values) {
      await subscription.cancel();
    }
    await _patientVisitSubscription?.cancel();
    _sessionRefreshTimer?.cancel();
    _visitSubscriptions.clear();
    _detailSubscriptions.clear();
    _publicVisits.clear();
    _detailVisits.clear();
    _activeSessionIds.clear();
    _patientHistory.clear();
    visits.clear();
    clinics.clear();
    final ready = Completer<void>();
    _clinicSubscription = FirebaseBackend.instance.watchClinics().listen(
      (snapshot) {
        final oldIds = clinics.map((clinic) => clinic.id).toSet();
        final rows = snapshot.docs;
        final previousInviteCodes = {
          for (final clinic in clinics) clinic.id: clinic.inviteCode,
        };
        clinics
          ..clear()
          ..addAll(rows.map((doc) {
            final clinic = Clinic.fromFirestore(doc.id, doc.data());
            if (clinic.inviteCode.isEmpty) {
              clinic.inviteCode = previousInviteCodes[doc.id] ?? '';
            }
            return clinic;
          }));
        final newIds = clinics.map((clinic) => clinic.id).toSet();
        for (final id in oldIds.difference(newIds)) {
          _visitSubscriptions.remove(id)?.cancel();
          _detailSubscriptions.remove(id)?.cancel();
          visits.removeWhere((visit) => visit.clinicId == id);
          _publicVisits.remove(id);
          _detailVisits.remove(id);
        }
        for (final id in newIds.difference(oldIds)) {
          _watchClinicVisits(id);
        }
        for (final id in newIds.intersection(oldIds)) {
          _watchClinicVisits(id);
        }
        if (patientEmail != null) _watchPatientVisits();
        _sessionRefreshTimer ??= Timer.periodic(
          const Duration(seconds: 30),
          (_) => _refreshQueueSessions(),
        );
        notifyListeners();
        if (!ready.isCompleted) ready.complete();
      },
      onError: (Object error) {
        debugPrint('Clinic sync failed: $error');
        if (!ready.isCompleted) ready.completeError(error);
      },
    );
    await ready.future.timeout(const Duration(seconds: 12));
  }

  Future<void> stopFirebaseSync() async {
    await _clinicSubscription?.cancel();
    _sessionRefreshTimer?.cancel();
    _sessionRefreshTimer = null;
    for (final subscription in _visitSubscriptions.values) {
      await subscription.cancel();
    }
    for (final subscription in _detailSubscriptions.values) {
      await subscription.cancel();
    }
    await _patientVisitSubscription?.cancel();
    _clinicSubscription = null;
    _patientVisitSubscription = null;
    _visitSubscriptions.clear();
    _detailSubscriptions.clear();
    _publicVisits.clear();
    _detailVisits.clear();
    _activeSessionIds.clear();
    _patientHistory.clear();
    _knownPatientVisitStatuses.clear();
    _turnCallMessage = null;
    visits.clear();
    notifyListeners();
  }

  void _watchClinicVisits(String clinicId) {
    final clinic = clinicById(clinicId);
    if (clinic == null) return;
    final sessionId = clinicQueueSessionId(clinic);
    if (_activeSessionIds[clinicId] == sessionId &&
        _visitSubscriptions.containsKey(clinicId)) {
      return;
    }
    _visitSubscriptions.remove(clinicId)?.cancel();
    _detailSubscriptions.remove(clinicId)?.cancel();
    _activeSessionIds[clinicId] = sessionId;
    _publicVisits.remove(clinicId);
    _detailVisits.remove(clinicId);
    visits.removeWhere((visit) => visit.clinicId == clinicId);
    if (staffRole != null && selectedClinicId == clinicId) {
      startStaffQueueSync(clinicId);
    }
    _visitSubscriptions[clinicId] = FirebaseBackend.instance
        .watchVisits(clinicId, sessionId)
        .listen(
          (snapshot) {
            _publicVisits[clinicId] = {
              for (final doc in snapshot.docs)
                doc.id: Visit.fromFirestore(doc.id, clinicId, doc.data()),
            };
            _mergeClinicVisits(clinicId);
            nextToken[clinicId] =
                visitsFor(clinicId).fold<int>(
                  0,
                  (max, visit) => visit.token > max ? visit.token : max,
                ) +
                1;
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('Queue sync failed for $clinicId: $error');
          },
        );
  }

  void _mergeClinicVisits(String clinicId) {
    final merged = <String, Visit>{...?_publicVisits[clinicId]};
    merged.addAll(_detailVisits[clinicId] ?? const {});
    visits.removeWhere((visit) => visit.clinicId == clinicId);
    visits.addAll(merged.values);
    visits.sort((a, b) => a.token.compareTo(b.token));
    notifyListeners();
  }

  void startStaffQueueSync(String clinicId) {
    _detailSubscriptions.remove(clinicId)?.cancel();
    _detailSubscriptions[clinicId] = FirebaseBackend.instance
        .watchStaffVisits(
          clinicId,
          _activeSessionIds[clinicId] ??
              clinicQueueSessionId(clinicById(clinicId)!),
        )
        .listen(
          (snapshot) {
            _detailVisits[clinicId] = {
              for (final doc in snapshot.docs)
                '${doc.data()['visitId'] ?? doc.id}': Visit.fromFirestore(
                  doc.id,
                  clinicId,
                  doc.data(),
                ),
            };
            _mergeClinicVisits(clinicId);
          },
          onError: (Object error) {
            debugPrint('Private queue sync failed for $clinicId: $error');
          },
        );
  }

  void _watchPatientVisits() {
    _patientVisitSubscription?.cancel();
    _patientVisitSubscription = FirebaseBackend.instance
        .watchPatientVisits()
        .listen(
          (snapshot) {
            _patientHistory.clear();
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final clinicId = data['clinicId'] as String?;
              if (clinicId == null) continue;
              final details = Visit.fromFirestore(doc.id, clinicId, data);
              final statusKey = '${clinicId}_${details.id}';
              final previousStatus = _knownPatientVisitStatuses[statusKey];
              if ((previousStatus == VisitStatus.waiting ||
                      previousStatus == null) &&
                  details.status == VisitStatus.called) {
                const message = 'It’s your turn. Please go in to see the doctor.';
                _turnCallMessage = message;
                _addNotice(patientEmail ?? '', message);
                unawaited(
                  SystemSound.play(SystemSoundType.alert).catchError(
                    (Object _) {},
                  ),
                );
              }
              _knownPatientVisitStatuses[statusKey] = details.status;
              _patientHistory.putIfAbsent(clinicId, () => []).add(details);
              if (details.sessionId == _activeSessionIds[clinicId]) {
                _detailVisits.putIfAbsent(clinicId, () => {})[details.id] = details;
                _mergeClinicVisits(clinicId);
              }
            }
            notifyListeners();
          },
          onError: (Object error) =>
              debugPrint('Patient visit sync failed: $error'),
        );
  }

  void _refreshQueueSessions() {
    for (final clinic in clinics) {
      _watchClinicVisits(clinic.id);
    }
  }

  void startPatientVisitSync() {
    _watchPatientVisits();
    _ensureQueueRefresh();
  }

  String? takeTurnCallMessage() {
    final message = _turnCallMessage;
    _turnCallMessage = null;
    return message;
  }

  List<PatientNotice> patientNotices() => List.unmodifiable(
    _patientNotices[(patientEmail ?? '').toLowerCase()] ?? const [],
  );

  void _addNotice(String email, String message) {
    final key = email.trim().toLowerCase();
    if (key.isEmpty) return;
    _patientNotices
        .putIfAbsent(key, () => [])
        .insert(0, PatientNotice(message, DateTime.now()));
  }

  Clinic? clinicById(String id) {
    for (final clinic in clinics) {
      if (clinic.id == id) return clinic;
    }
    return null;
  }

  List<Visit> visitsFor(String clinicId) {
    final sessionId = _activeSessionIds[clinicId];
    final list = visits
        .where((v) => v.clinicId == clinicId && v.sessionId == sessionId)
        .toList();
    list.sort((a, b) => a.token.compareTo(b.token));
    return list;
  }

  bool hasPatientBookedClinic({
    required String email,
    required String clinicId,
  }) {
    return activePatientVisitForClinic(email: email, clinicId: clinicId) !=
        null;
  }

  Visit? activePatientVisitForClinic({
    required String email,
    required String clinicId,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) return null;
    for (final visit in visitsFor(clinicId)) {
      if (visit.patientEmail.trim().toLowerCase() == normalizedEmail &&
          (visit.status == VisitStatus.waiting ||
              visit.status == VisitStatus.called)) {
        return visit;
      }
    }
    return null;
  }

  int patientsAhead(String clinicId) => visitsFor(clinicId)
      .where(
        (visit) =>
            visit.status == VisitStatus.waiting ||
            visit.status == VisitStatus.called,
      )
      .length;

  int patientsAheadForVisit(Visit visit) => visitsFor(visit.clinicId)
      .where(
        (other) =>
            other.token < visit.token &&
            (other.status == VisitStatus.waiting ||
                other.status == VisitStatus.called),
      )
      .length;

  int bookingEstimateMinutes(String clinicId) {
    final called = visitsFor(
      clinicId,
    ).where((v) => v.status == VisitStatus.called).toList();
    final active = called.isEmpty ? null : called.first;
    final waitingVisits = visitsFor(clinicId)
        .where((v) => v.status == VisitStatus.waiting)
        .toList();
    final waiting = waitingVisits.length;
    final average = clinicById(clinicId)?.averageMinutes ?? 10;
    if (active == null && waitingVisits.isEmpty) return 10;
    if (active == null) return estimatedWait(waitingVisits.first) + waiting * average;
    return _activeRemaining(active) + waiting * average;
  }

  DateTime estimatedTurnTime(Visit visit) {
    return DateTime.now().add(Duration(minutes: estimatedWait(visit)));
  }

  void _expireOverdueTokens() {
    final now = DateTime.now();
    final before = visits.length;
    visits.removeWhere((visit) {
      final isActive =
          visit.status == VisitStatus.waiting ||
          visit.status == VisitStatus.called;
      if (!isActive) return false;
      final expiry = visit.expiresAt;
      final clinic = clinicById(visit.clinicId);
      final queueSessionExpired =
          clinic == null ||
          visit.sessionId != clinicQueueSessionId(clinic, now: now);
      return queueSessionExpired ||
          (expiry != null && !now.isBefore(expiry));
    });
    if (visits.length != before) notifyListeners();
  }

  void _scheduleNextExpiry() {
    _expiryTimer?.cancel();
    final now = DateTime.now();
    final pendingExpiries =
        visits
            .where(
              (visit) =>
                  visit.expiresAt != null &&
                  (visit.status == VisitStatus.waiting ||
                      visit.status == VisitStatus.called),
            )
            .map((visit) => visit.expiresAt!)
            .toList()
          ..sort();

    if (pendingExpiries.isEmpty) return;
    final delay = pendingExpiries.first.difference(now);
    _expiryTimer = Timer(delay.isNegative ? Duration.zero : delay, () {
      _expireOverdueTokens();
      _scheduleNextExpiry();
    });
  }

  List<Visit> patientVisits() {
    if (patientEmail == null) return [];
    final normalized = patientEmail!.toLowerCase();
    bool isVisiblePatientVisit(Visit visit) {
      if (visit.patientEmail.toLowerCase() != normalized) return false;
      final isActive =
          visit.status == VisitStatus.waiting ||
          visit.status == VisitStatus.called;
      if (!isActive) return true;
      final expiry = visit.expiresAt;
      if (expiry != null && !DateTime.now().isBefore(expiry)) return false;
      final clinic = clinicById(visit.clinicId);
      // Active tokens belong only to the clinic's current queue session.
      // Once that session closes, the token is expired and is no longer shown
      // as a valid booking in patient history.
      return clinic != null &&
          visit.sessionId == clinicQueueSessionId(clinic);
    }

    final list = <Visit>{
      ..._patientHistory.values.expand((items) => items).where(isVisiblePatientVisit),
      ...visits.where(
        (visit) => visit.patientEmail.isNotEmpty && isVisiblePatientVisit(visit),
      ),
    }.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<Visit> patientHistoryForClinic({
    required String email,
    required String clinicId,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) return [];
    final history = <Visit>{
      ...(_patientHistory[clinicId] ?? const <Visit>[]).where(
        (visit) =>
            visit.patientEmail.trim().toLowerCase() == normalizedEmail &&
            visit.status == VisitStatus.completed,
      ),
      ...visits
            .where(
              (visit) =>
                  visit.clinicId == clinicId &&
                  visit.patientEmail.trim().toLowerCase() == normalizedEmail &&
                  visit.status == VisitStatus.completed,
            ),
    }.toList()..sort(
            (a, b) => (b.completedAt ?? b.createdAt).compareTo(
              a.completedAt ?? a.createdAt,
            ),
          );
    return history;
  }

  void completeVisit(Visit visit) {
    final oldWaits = {
      for (final v in visitsFor(
        visit.clinicId,
      ).where((v) => v.status == VisitStatus.waiting))
        v.id: estimatedWait(v),
    };
    visit.status = VisitStatus.completed;
    visit.completedAt = DateTime.now();
    if (!_useLocalQueueForTesting) {
      unawaited(
        FirebaseBackend.instance.updateVisitStatus(
          clinicId: visit.clinicId,
          visitId: visit.id,
          status: 'completed',
        ),
      );
    }
    for (final other in visitsFor(visit.clinicId).where(
      (v) => v.status == VisitStatus.waiting && v.patientEmail.isNotEmpty,
    )) {
      final before = oldWaits[other.id];
      final after = estimatedWait(other);
      if (before != null && before != after) {
        _addNotice(
          other.patientEmail,
          'Queue estimate updated: Token #${other.token} is now about $after minutes away.',
        );
      }
      if (after <= 10 && (before == null || before > 10)) {
        _addNotice(
          other.patientEmail,
          'Your turn is approaching. Please be at the clinic at least 10 minutes before your estimated turn.',
        );
      }
    }
    _scheduleNextExpiry();
    notifyListeners();
  }

  int activeCount(String clinicId) => visitsFor(clinicId)
      .where((v) => v.status == VisitStatus.waiting || v.status == VisitStatus.called)
      .length;

  int estimatedWait(Visit visit) {
    if (visit.status == VisitStatus.completed ||
        visit.status == VisitStatus.skipped) {
      return 0;
    }
    final ordered = visitsFor(visit.clinicId)
        .where(
          (v) =>
              v.status == VisitStatus.waiting || v.status == VisitStatus.called,
        )
        .toList();
    final clinic = clinicById(visit.clinicId);
    final average = clinic?.averageMinutes ?? 10;
    final called = ordered
        .where((v) => v.status == VisitStatus.called)
        .toList();
    final active = called.isEmpty ? null : called.first;
    if (visit.status == VisitStatus.called) return _activeRemaining(visit);
    final waitingAhead = ordered
        .where((v) => v.token < visit.token && v.status == VisitStatus.waiting)
        .length;
    final calledAhead = active != null && active.token < visit.token
        ? _activeRemaining(active)
        : 0;
    // Preserve the initial travel buffer, but anchor later turn estimates to
    // booking and completion times so early finishes move the queue forward.
    if (active == null) {
      final waiting = ordered
          .where((queuedVisit) => queuedVisit.status == VisitStatus.waiting)
          .toList();
      if (waiting.isEmpty) return 0;
      final firstWaiting = waiting.first;
      final lastCompleted = visitsFor(visit.clinicId)
          .where((queuedVisit) => queuedVisit.status == VisitStatus.completed)
          .map((queuedVisit) => queuedVisit.completedAt)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (latest, time) =>
              latest == null || time.isAfter(latest) ? time : latest);
      final queueStart = lastCompleted != null &&
              !lastCompleted.isBefore(firstWaiting.createdAt)
          ? lastCompleted
          : firstWaiting.createdAt.add(const Duration(minutes: 10));
      final scheduled = queueStart.add(Duration(minutes: waitingAhead * average));
      final seconds = scheduled.difference(DateTime.now()).inSeconds;
      return seconds <= 0 ? 0 : (seconds + 59) ~/ 60;
    }
    return calledAhead + waitingAhead * average;
  }

  int _activeRemaining(Visit? visit) {
    if (visit == null) return 0;
    final elapsed = visit.calledAt == null
        ? 0
        : DateTime.now().difference(visit.calledAt!).inMinutes;
    return ((clinicById(visit.clinicId)?.averageMinutes ?? 10) - elapsed)
        .clamp(0, 240)
        .toInt();
  }

  void callVisit(Visit visit) {
    if (visits.any(
      (v) => v.clinicId == visit.clinicId && v.status == VisitStatus.called,
    )) {
      return;
    }
    final waitingInOrder = visitsFor(visit.clinicId)
        .where((queuedVisit) => queuedVisit.status == VisitStatus.waiting)
        .toList();
    if (waitingInOrder.isEmpty || waitingInOrder.first.id != visit.id) return;
    final oldWaits = {
      for (final v in visitsFor(
        visit.clinicId,
      ).where((v) => v.status == VisitStatus.waiting))
        v.id: estimatedWait(v),
    };
    visit.status = VisitStatus.called;
    visit.calledAt = DateTime.now();
    if (!_useLocalQueueForTesting) {
      unawaited(
        FirebaseBackend.instance.updateVisitStatus(
          clinicId: visit.clinicId,
          visitId: visit.id,
          status: 'called',
        ),
      );
    }
    for (final other in visitsFor(visit.clinicId).where(
      (v) => v.status == VisitStatus.waiting && v.patientEmail.isNotEmpty,
    )) {
      final before = oldWaits[other.id];
      final after = estimatedWait(other);
      if (before != null && before != after) {
        _addNotice(
          other.patientEmail,
          'Queue estimate updated: Token #${other.token} is now about $after minutes away.',
        );
      }
    }
    _ensureQueueRefresh();
    notifyListeners();
  }

  void _ensureQueueRefresh() {
    _queueRefreshTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      for (final visit in visits.where(
        (v) =>
            v.patientEmail.isNotEmpty &&
            (v.status == VisitStatus.waiting || v.status == VisitStatus.called),
      )) {
        final wait = estimatedWait(visit);
        final notified = _notifiedArrivalThresholds.putIfAbsent(
          visit.id,
          () => <int>{},
        );
        for (final threshold in const [10, 5, 2]) {
          if (wait <= threshold && notified.add(threshold)) {
            _addNotice(
              visit.patientEmail,
              threshold == 10
                  ? 'Your turn is approaching. Please arrive at least 10 minutes before your estimated turn.'
                  : 'Your turn is about $wait minutes away. Please make your way to the clinic.',
            );
          }
        }
      }
      notifyListeners();
    });
  }

  String createInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  Clinic createClinic({
    required String doctorName,
    required String clinicName,
    required String speciality,
    String specialityCategory = '',
    String qualification = '',
    required String address,
    required String phone,
    required String email,
    required String profilePhoto,
    String degreePhoto = '',
    required String clinicPhoto,
    required String morningStart,
    required String morningEnd,
    required String eveningStart,
    required String eveningEnd,
    int minimumEstimatedFee = 0,
    int maximumEstimatedFee = 0,
    int averageMinutes = 10,
    String registrationNumber = '',
    String signatureImage = '',
    bool offersOnlineConsultation = false,
    int onlineConsultationFee = 0,
    String paymentQr = '',
    Map<int, ClinicDaySchedule>? weeklySchedule,
  }) {
    final clinic = Clinic(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      doctorName: doctorName,
      clinicName: clinicName,
      speciality: speciality,
      specialityCategory: specialityCategory,
      qualification: qualification,
      address: address,
      phone: phone,
      email: email,
      profilePhoto: profilePhoto,
      degreePhoto: degreePhoto,
      clinicPhoto: clinicPhoto,
      morningStart: morningStart,
      morningEnd: morningEnd,
      eveningStart: eveningStart,
      eveningEnd: eveningEnd,
      inviteCode: createInviteCode(),
      minimumEstimatedFee: minimumEstimatedFee,
      maximumEstimatedFee: maximumEstimatedFee,
      averageMinutes: averageMinutes,
      registrationNumber: registrationNumber,
      signatureImage: signatureImage,
      offersOnlineConsultation: offersOnlineConsultation,
      onlineConsultationFee: onlineConsultationFee,
      paymentQr: paymentQr,
      weeklySchedule: weeklySchedule,
    );
    clinics.add(clinic);
    if (_useLocalQueueForTesting) {
      _activeSessionIds[clinic.id] = clinicQueueSessionId(clinic);
    }
    nextToken[clinic.id] = 1;
    selectedClinicId = clinic.id;
    staffEmail = email;
    staffRole = 'Doctor';
    notifyListeners();
    return clinic;
  }

  Future<Visit> book({
    required String name,
    required String clinicId,
    required String email,
    required String phone,
    required bool registered,
    String consultationMode = 'offline',
    String paymentStatus = 'not_required',
    String paymentReference = '',
    String? onlineRequestId,
  }) async {
    if (registered &&
        hasPatientBookedClinic(email: email, clinicId: clinicId)) {
      throw StateError('You have already booked a token for this doctor.');
    }

    final clinic = clinicById(clinicId);
    if (clinic == null) throw StateError('Clinic profile was not found.');
    final sessionId = clinicQueueSessionId(clinic);
    final int token;
    if (_useLocalQueueForTesting) {
      token = nextToken[clinicId] ?? 1;
      nextToken[clinicId] = token + 1;
    } else {
      token = await FirebaseBackend.instance.allocateQueueToken(
        clinicId: clinicId,
        sessionId: sessionId,
        patientName: name,
        patientEmail: email,
        patientPhone: phone,
        registeredPatient: registered,
        consultationMode: consultationMode,
        paymentStatus: paymentStatus,
        paymentReference: paymentReference,
        onlineRequestId: onlineRequestId,
      );
      nextToken[clinicId] = token + 1;
    }

    final createdAt = DateTime.now();
    final estimatedMinutes = bookingEstimateMinutes(clinicId);
    final estimatedTurnAt = createdAt.add(Duration(minutes: estimatedMinutes));
    final expiresAt = null;

    final visit = Visit(
      id: '${sessionId}_$token',
      patientName: name.trim(),
      clinicId: clinicId,
      sessionId: sessionId,
      token: token,
      createdAt: createdAt,
      patientEmail: email,
      patientPhone: phone,
      patientUid: registered ? FirebaseBackend.instance.currentUser?.uid : null,
      registeredPatient: registered,
      estimatedTurnAt: estimatedTurnAt,
      expiresAt: expiresAt,
      consultationMode: consultationMode,
      paymentStatus: paymentStatus,
      paymentReference: paymentReference,
      onlineRequestId: onlineRequestId,
    );
    visits.add(visit);
    _notifiedArrivalThresholds.remove(visit.id);
    _addNotice(
      email,
      'Token #$token booked at ${clinic.clinicName}. Estimated wait: $estimatedMinutes minutes.',
    );
    _scheduleNextExpiry();
    notifyListeners();
    return visit;
  }

  Future<Visit?> addWalkIn(
    String name,
    String clinicId, {
    String phone = '',
  }) async {
    if (name.trim().isEmpty) return null;
    return book(
      name: name,
      clinicId: clinicId,
      email: '',
      phone: phone,
      registered: false,
    );
  }

  void notifyChanged() => notifyListeners();

  void persistClinicSettings(Clinic clinic) {
    if (_useLocalQueueForTesting) return;
    unawaited(
      FirebaseBackend.instance
          .updateClinicSettings(clinic.id, clinic.toFirestore())
          .catchError((Object error) {
            debugPrint('Could not sync clinic settings: $error');
          }),
    );
  }
}

String statusLabel(VisitStatus status) {
  switch (status) {
    case VisitStatus.waiting:
      return 'Waiting';
    case VisitStatus.called:
      return 'Called';
    case VisitStatus.completed:
      return 'Consultation completed';
    case VisitStatus.skipped:
      return 'Skipped';
  }
}

Color statusColour(VisitStatus status) {
  switch (status) {
    case VisitStatus.waiting:
      return Colors.orange.shade800;
    case VisitStatus.called:
      return Colors.indigo.shade700;
    case VisitStatus.completed:
      return Colors.blueGrey;
    case VisitStatus.skipped:
      return Colors.red.shade700;
  }
}

class FormColumn extends StatelessWidget {
  const FormColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: children
            .map(
              (child) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: child,
              ),
            )
            .toList(),
      ),
    ),
  );
}

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.controller,
    required this.label,
    this.type,
    this.validator,
    this.maxLines = 1,
    this.helper,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? type;
  final String? Function(String?)? validator;
  final int maxLines;
  final String? helper;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: type,
    validator: validator,
    maxLines: maxLines,
    decoration: InputDecoration(labelText: label, helperText: helper),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(
      context,
    ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
}

class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineMedium),
            Text(label),
          ],
        ),
      ),
    ),
  );
}

class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({super.key, required this.url, required this.height});
  final String url;
  final double height;

  @override
  Widget build(BuildContext context) {
    final provider = profilePhotoProvider(url);
    return SizedBox(
      width: double.infinity,
      height: height,
      child: provider == null
          ? _fallback(context)
          : Image(
              image: provider,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(context),
            ),
    );
  }

  Widget _fallback(BuildContext context) => Container(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: const Center(child: Icon(Icons.image_not_supported)),
  );
}

class ClinicBannerPhoto extends StatelessWidget {
  const ClinicBannerPhoto({super.key, required this.url});

  final String url;
  static const double aspectRatio = 16 / 5;

  @override
  Widget build(BuildContext context) {
    final provider = profilePhotoProvider(url);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: provider == null
          ? Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Center(child: Icon(Icons.image_not_supported)),
            )
          : Image(
              image: provider,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Center(child: Icon(Icons.image_not_supported)),
              ),
            ),
    );
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
