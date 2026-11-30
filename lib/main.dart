import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'patient_app.dart';
import 'staff_website.dart';

void main() => runApp(const ClinicApp());

class ClinicApp extends StatelessWidget {
  const ClinicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Clinic Platform',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF087F8C),
          scaffoldBackgroundColor: const Color(0xFFF5F8FA),
          inputDecorationTheme:
              const InputDecorationTheme(border: OutlineInputBorder()),
        ),
        // Android opens the patient application.
        // Web opens the doctor/receptionist portal.
        home: kIsWeb ? const WebsiteEntry() : const PatientEntry(),
      );
}
