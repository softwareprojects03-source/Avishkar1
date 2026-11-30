import 'package:flutter/material.dart';

enum VisitStatus { waiting, called, completed, skipped }

class Clinic {
  Clinic({
    required this.id,
    required this.doctorName,
    required this.clinicName,
    required this.speciality,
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
    this.queueEnabled = true,
    this.averageMinutes = 10,
  });

  final String id;
  final String doctorName;
  final String clinicName;
  final String speciality;
  final String address;
  final String phone;
  final String email;
  final String profilePhoto;
  final String clinicPhoto;
  final String morningStart;
  final String morningEnd;
  final String eveningStart;
  final String eveningEnd;
  final String inviteCode;
  bool queueEnabled;
  int averageMinutes;

  String get timings =>
      'Morning: $morningStart–$morningEnd  |  Evening: $eveningStart–$eveningEnd';

  bool get isWithinConsultationHours {
    final now = TimeOfDay.now();
    final current = now.hour * 60 + now.minute;
    bool inside(String start, String end) {
      final a = parseClock(start);
      final b = parseClock(end);
      return a != null && b != null && current >= a && current <= b;
    }

    return inside(morningStart, morningEnd) ||
        inside(eveningStart, eveningEnd);
  }
}

int? parseClock(String value) {
  final parts = value.split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}

class Visit {
  Visit({
    required this.id,
    required this.patientName,
    required this.clinicId,
    required this.token,
    required this.createdAt,
    this.patientEmail = '',
    this.patientPhone = '',
    this.registeredPatient = false,
    this.status = VisitStatus.waiting,
  });

  final String id;
  final String patientName;
  final String clinicId;
  final int token;
  final DateTime createdAt;
  final String patientEmail;
  final String patientPhone;
  final bool registeredPatient;
  VisitStatus status;
}

class DemoStore extends ChangeNotifier {
  DemoStore._();
  static final DemoStore instance = DemoStore._();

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

  Clinic? clinicById(String id) {
    for (final clinic in clinics) {
      if (clinic.id == id) return clinic;
    }
    return null;
  }

  List<Visit> visitsFor(String clinicId) {
    final list = visits.where((v) => v.clinicId == clinicId).toList();
    list.sort((a, b) => a.token.compareTo(b.token));
    return list;
  }

  List<Visit> patientVisits() {
    if (patientEmail == null) return [];
    final list = visits
        .where((v) =>
            v.patientEmail.toLowerCase() == patientEmail!.toLowerCase() &&
            v.patientEmail.isNotEmpty)
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  int activeCount(String clinicId) => visits
      .where((v) =>
          v.clinicId == clinicId &&
          (v.status == VisitStatus.waiting || v.status == VisitStatus.called))
      .length;

  int estimatedWait(Visit visit) {
    final earlier = visitsFor(visit.clinicId).where((v) =>
        v.token < visit.token &&
        (v.status == VisitStatus.waiting || v.status == VisitStatus.called));
    final clinic = clinicById(visit.clinicId);
    return earlier.length * (clinic?.averageMinutes ?? 10);
  }

  String createInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final now = DateTime.now().microsecondsSinceEpoch;
    return List.generate(6, (i) => chars[(now ~/ (i + 3)) % chars.length])
        .join();
  }

  Clinic createClinic({
    required String doctorName,
    required String clinicName,
    required String speciality,
    required String address,
    required String phone,
    required String email,
    required String profilePhoto,
    required String clinicPhoto,
    required String morningStart,
    required String morningEnd,
    required String eveningStart,
    required String eveningEnd,
  }) {
    final clinic = Clinic(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      doctorName: doctorName,
      clinicName: clinicName,
      speciality: speciality,
      address: address,
      phone: phone,
      email: email,
      profilePhoto: profilePhoto,
      clinicPhoto: clinicPhoto,
      morningStart: morningStart,
      morningEnd: morningEnd,
      eveningStart: eveningStart,
      eveningEnd: eveningEnd,
      inviteCode: createInviteCode(),
    );
    clinics.add(clinic);
    nextToken[clinic.id] = 1;
    selectedClinicId = clinic.id;
    staffEmail = email;
    staffRole = 'Doctor';
    notifyListeners();
    return clinic;
  }

  Visit book({
    required String name,
    required String clinicId,
    required String email,
    required String phone,
    required bool registered,
  }) {
    final token = nextToken[clinicId] ?? 1;
    nextToken[clinicId] = token + 1;
    final visit = Visit(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      patientName: name.trim(),
      clinicId: clinicId,
      token: token,
      createdAt: DateTime.now(),
      patientEmail: email,
      patientPhone: phone,
      registeredPatient: registered,
    );
    visits.add(visit);
    notifyListeners();
    return visit;
  }

  void addWalkIn(String name, String clinicId) {
    if (name.trim().isEmpty) return;
    book(
      name: name,
      clinicId: clinicId,
      email: '',
      phone: '',
      registered: false,
    );
  }

  void notifyChanged() => notifyListeners();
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
      return Colors.green.shade700;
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
                .map((child) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: child,
                    ))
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
        style: Theme.of(context)
            .textTheme
            .headlineSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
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
                Text(value,
                    style: Theme.of(context).textTheme.headlineMedium),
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
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: height,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.image_not_supported)),
          ),
        ),
      );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}
