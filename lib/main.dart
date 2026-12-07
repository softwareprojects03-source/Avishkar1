import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'firebase_backend.dart';
import 'shared.dart';
import 'patient_app.dart';
import 'staff_website.dart';
import 'diagnostic_center.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseBackend.instance.initialize();
    runApp(const ClinicApp());
  } catch (error, stackTrace) {
    debugPrint('Application startup failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    runApp(_StartupFailureApp(error: error));
  }
}

class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Clinic Platform',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF293A9B),
      scaffoldBackgroundColor: const Color(0xFFEEF0FF),
    ),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 36),
                    const SizedBox(height: 16),
                    const Text(
                      'The app could not connect to Firebase.',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Check the Firebase web configuration and browser '
                      'console, then reload this page.',
                    ),
                    const SizedBox(height: 12),
                    SelectableText('$error'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ClinicApp extends StatelessWidget {
  const ClinicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Clinic Platform',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF293A9B),
      scaffoldBackgroundColor: const Color(0xFFEEF0FF),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    // The website provides patient and staff portals. Android remains the
    // dedicated patient application.
    home: _FirebaseSessionGate(isWeb: kIsWeb),
  );
}

class _FirebaseSessionGate extends StatefulWidget {
  const _FirebaseSessionGate({required this.isWeb});
  final bool isWeb;

  @override
  State<_FirebaseSessionGate> createState() => _FirebaseSessionGateState();
}

class _FirebaseSessionGateState extends State<_FirebaseSessionGate> {
  late final Future<Widget> _destination = _restoreSession();

  Future<Widget> _restoreSession() async {
    final backend = FirebaseBackend.instance;
    final prescriptionId = widget.isWeb
        ? Uri.base.queryParameters['prescription']?.trim()
        : null;
    final clinicId = widget.isWeb ? Uri.base.queryParameters['clinic']?.trim() : null;
    if (prescriptionId != null && prescriptionId.isNotEmpty &&
        clinicId != null && clinicId.isNotEmpty) {
      return PatientPrescriptionLinkPage(
        clinicId: clinicId,
        prescriptionId: prescriptionId,
      );
    }
    if (backend.currentUser == null) return _entry();
    try {
      final profile = await backend.loadUserProfile();
      if (profile == null) {
        await backend.signOut();
        return _entry();
      }
      final store = DemoStore.instance;
      await store.loadFirebaseClinics();
      switch (profile['accountType']) {
        case 'patient':
          store.patientName = '${profile['name'] ?? 'Patient'}';
          store.patientEmail = backend.currentUser?.email;
          store.patientPhone = '${profile['phone'] ?? ''}';
          store.startPatientVisitSync();
          return const PatientDashboard();
        case 'diagnostic_center':
          return const DiagnosticCenterDashboard();
        case 'doctor':
        case 'receptionist':
          final role = profile['accountType'] == 'doctor'
              ? 'Doctor'
              : 'Receptionist';
          var clinicId = profile['clinicId'] as String?;
          if (role == 'Doctor' && clinicId == null) {
            clinicId = store.clinics
                .where(
                  (clinic) =>
                      clinic.email.toLowerCase() ==
                      (backend.currentUser?.email ?? '').toLowerCase(),
                )
                .firstOrNull
                ?.id;
          }
          if (clinicId == null || store.clinicById(clinicId) == null) {
            await backend.signOut();
            return _entry();
          }
          store.staffRole = role;
          store.staffEmail = backend.currentUser?.email;
          store.selectedClinicId = clinicId;
          if (role == 'Doctor') {
            store.clinicById(clinicId)?.inviteCode =
                '${profile['clinicInviteCode'] ?? ''}';
          }
          store.startStaffQueueSync(clinicId);
          return const StaffDashboard();
        default:
          await backend.signOut();
          return _entry();
      }
    } catch (_) {
      await backend.signOut();
      return _entry();
    }
  }

  Widget _entry() => widget.isWeb ? const WebsiteEntry() : const PatientEntry();

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: _destination,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _entry();
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return snapshot.data!;
    },
  );
}
