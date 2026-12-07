import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:printing/printing.dart';
import 'image_crop_dialog.dart';
import 'package:url_launcher/link.dart';
import 'package:url_launcher/url_launcher.dart';

import 'firebase_backend.dart';
import 'medicine_catalog.dart';
import 'patient_app.dart';
import 'pdf_download.dart' as browser_download;
import 'prescription_pdf.dart';
import 'shared.dart';
import 'diagnostic_center.dart';

class AppColors {
  static const Color primary = Color(0xFF293A9B);
  static const Color secondary = Color(0xFF4856C9);
  static const Color lightIndigo = Color(0xFF7986E8);
  static const Color lavender = Color(0xFFC9D0FF);
  static const Color background = Color(0xFFEEF0FF);
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkNavy = Color(0xFF172554);
  static const Color bodyText = Color(0xFF475569);
  static const Color border = Color(0xFFE2E8F0);

  static const Color success = Color(0xFF16A34A);
  static const Color waiting = Color(0xFFF59E0B);
  static const Color consultation = Color(0xFF2563EB);
  static const Color cancelled = Color(0xFFDC2626);
  static const Color information = Color(0xFF0891B2);
}

final RegExp _standardEmailRegex = RegExp(
  r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
);

String? _validateEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Email address is required';
  if (!_standardEmailRegex.hasMatch(text)) {
    return 'Enter a valid email (e.g. doctor@gmail.com)';
  }
  return null;
}

String _staffAuthError(FirebaseAuthException error) => switch (error.code) {
  'email-already-in-use' => 'An account with this email already exists.',
  'invalid-email' => 'Enter a valid email address.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Email or password is incorrect.',
  'weak-password' => 'Choose a stronger password (at least 6 characters).',
  'network-request-failed' => 'Check your internet connection and try again.',
  _ => error.message ?? 'Authentication failed. Please try again.',
};

String? _validatePhone(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Contact number is required';
  if (!RegExp(r'^\d{10}$').hasMatch(text)) {
    return 'Contact number must be exactly 10 digits';
  }
  return null;
}

class _DoctorAvatarPreset {
  const _DoctorAvatarPreset({
    required this.id,
    required this.label,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final String id;
  final String label;
  final Color background;
  final Color foreground;
  final IconData icon;
}

const List<_DoctorAvatarPreset> _doctorAvatarPresets = [
  _DoctorAvatarPreset(
    id: 'indigo_md',
    label: 'Clinical Blue',
    background: Color(0xFFC9D0FF),
    foreground: Color(0xFF293A9B),
    icon: Icons.medical_services_rounded,
  ),
  _DoctorAvatarPreset(
    id: 'navy_doc',
    label: 'Senior Physician',
    background: Color(0xFFDBEAFE),
    foreground: Color(0xFF172554),
    icon: Icons.person_rounded,
  ),
  _DoctorAvatarPreset(
    id: 'teal_care',
    label: 'Specialist',
    background: Color(0xFFCFFAFE),
    foreground: Color(0xFF0891B2),
    icon: Icons.health_and_safety_rounded,
  ),
  _DoctorAvatarPreset(
    id: 'emerald_clinic',
    label: 'Family Care',
    background: Color(0xFFDCFCE7),
    foreground: Color(0xFF16A34A),
    icon: Icons.favorite_rounded,
  ),
];

final Map<String, String> _selectedAvatarPresetByEmail = {};

_DoctorAvatarPreset? _presetById(String? id) {
  if (id == null) return null;
  for (final preset in _doctorAvatarPresets) {
    if (preset.id == id) return preset;
  }
  return null;
}

ThemeData _buildStaffTheme(BuildContext context) {
  final base = Theme.of(context);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: AppColors.white,
      onPrimary: AppColors.white,
      onSecondary: AppColors.white,
      onSurface: AppColors.darkNavy,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.darkNavy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.darkNavy,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        color: AppColors.darkNavy,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.lavender.withValues(alpha: 0.65),
        disabledForegroundColor: AppColors.bodyText,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.secondary),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.secondary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return AppColors.white;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.white;
          }
          return AppColors.darkNavy;
        }),
        side: WidgetStateProperty.all(
          const BorderSide(color: AppColors.border),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      labelStyle: const TextStyle(color: AppColors.bodyText, fontSize: 13.5),
      hintStyle: TextStyle(
        color: AppColors.bodyText.withValues(alpha: 0.68),
        fontSize: 13.5,
      ),
      helperStyle: const TextStyle(color: AppColors.bodyText, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.cancelled),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        color: AppColors.darkNavy,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        color: AppColors.darkNavy,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        color: AppColors.darkNavy,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        color: AppColors.darkNavy,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(color: AppColors.darkNavy),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        color: AppColors.bodyText,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
    ),
  );
}

String _staffStatusLabel(VisitStatus status) {
  switch (status) {
    case VisitStatus.waiting:
      return 'Waiting';
    case VisitStatus.called:
      return 'In Consultation';
    case VisitStatus.completed:
      return 'Completed';
    case VisitStatus.skipped:
      return 'Cancelled';
  }
}

Color _staffStatusColor(VisitStatus status) {
  switch (status) {
    case VisitStatus.waiting:
      return AppColors.waiting;
    case VisitStatus.called:
      return AppColors.consultation;
    case VisitStatus.completed:
      return AppColors.success;
    case VisitStatus.skipped:
      return AppColors.cancelled;
  }
}

class _StaffThemedPage extends StatelessWidget {
  const _StaffThemedPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: _buildStaffTheme(context), child: child);
}

class _ClinicBrandMark extends StatelessWidget {
  const _ClinicBrandMark({this.darkBackground = true});
  final bool darkBackground;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Image.asset(
      'assets/images/swasthnik_logo.png',
      width: 190,
      height: 92,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => const Icon(
        Icons.health_and_safety_rounded,
        color: AppColors.white,
        size: 30,
      ),
    ),
  );
}

class _DoctorProfileAvatar extends StatelessWidget {
  const _DoctorProfileAvatar({
    required this.clinic,
    this.radius = 20,
    this.presetOverride,
    this.urlOverride,
  });

  final Clinic? clinic;
  final double radius;
  final String? presetOverride;
  final String? urlOverride;

  @override
  Widget build(BuildContext context) {
    final photoUrl = (urlOverride ?? clinic?.profilePhoto ?? '').trim();
    final photoProvider = profilePhotoProvider(photoUrl);
    final presetId =
        presetOverride ??
        (clinic != null
            ? _selectedAvatarPresetByEmail[clinic!.email.toLowerCase()]
            : null);
    final preset = _presetById(presetId);

    if (photoProvider != null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.lavender,
        backgroundImage: photoProvider,
        onBackgroundImageError: (_, _) {},
        child: null,
      );
    }

    if (preset != null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: preset.background,
        child: Icon(preset.icon, color: preset.foreground, size: radius * 1.05),
      );
    }

    final initials = _initialsFor(clinic?.doctorName ?? 'DR');
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.lavender.withValues(alpha: 0.55),
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.72,
        ),
      ),
    );
  }

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'DR';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}

class _PortalSurfaceCard extends StatelessWidget {
  const _PortalSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: AppColors.darkNavy.withValues(alpha: 0.045),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Padding(padding: padding, child: child),
  );
}

class _StaffBanner extends StatelessWidget {
  const _StaffBanner({
    required this.text,
    this.icon = Icons.info_outline,
    this.color = AppColors.information,
    this.action,
  });

  final String text;
  final IconData icon;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.darkNavy,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.28)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
        ] else ...[
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class WebsiteEntry extends StatelessWidget {
  const WebsiteEntry({super.key});

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 760;
                  final brand = _ClinicBrandPanel(
                    compact: compact,
                    icon: Icons.health_and_safety_rounded,
                    title: 'SWASTHNIK',
                    subtitle: 'Smarter Clinics.\nBetter Care.',
                    showStethoscope: true,
                  );
                  final chooser = _PortalSurfaceCard(
                    padding: EdgeInsets.all(compact ? 22 : 38),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Choose Account Type',
                          textAlign: compact
                              ? TextAlign.center
                              : TextAlign.left,
                          style: const TextStyle(
                            color: AppColors.darkNavy,
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Select how you want to proceed',
                          textAlign: compact
                              ? TextAlign.center
                              : TextAlign.left,
                          style: const TextStyle(
                            color: AppColors.bodyText,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _AccountTypeButton(
                          icon: Icons.medical_services_rounded,
                          title: 'Doctor',
                          primary: true,
                          onTap: () => _openOptions(context, 'Doctor'),
                        ),
                        const SizedBox(height: 14),
                        _AccountTypeButton(
                          icon: Icons.support_agent_rounded,
                          title: 'Receptionist',
                          onTap: () => _openOptions(context, 'Receptionist'),
                        ),
                        const SizedBox(height: 14),
                        _AccountTypeButton(
                          icon: Icons.biotech_rounded,
                          title: 'Diagnostic Center',
                          onTap: () => _openOptions(context, 'Diagnostic Center'),
                        ),
                        const SizedBox(height: 14),
                        _AccountTypeButton(
                          icon: Icons.person_rounded,
                          title: 'Patient',
                          onTap: () => _openOptions(context, 'Patient'),
                        ),
                      ],
                    ),
                  );

                  if (compact) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: 220, child: brand),
                        const SizedBox(height: 14),
                        chooser,
                      ],
                    );
                  }
                  return SizedBox(
                    height: 610,
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: brand),
                        const SizedBox(width: 14),
                        Expanded(flex: 6, child: chooser),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _openOptions(BuildContext context, String role) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => WebsiteAccountOptionsPage(role: role)),
  );
}

class WebsiteAccountOptionsPage extends StatelessWidget {
  const WebsiteAccountOptionsPage({super.key, required this.role});
  final String role;

  Widget _loginPage() => switch (role) {
    'Doctor' => const StaffLoginPage(initialRole: 'Doctor'),
    'Receptionist' => const StaffLoginPage(initialRole: 'Receptionist'),
    'Diagnostic Center' => const DiagnosticCenterAccessPage(),
    _ => const PatientLoginPage(),
  };

  Widget _createPage() => switch (role) {
    'Doctor' => const DoctorCreateAccountPage(),
    'Receptionist' => const ReceptionistCreateAccountPage(),
    'Diagnostic Center' => const DiagnosticCenterAccessPage(),
    _ => const PatientSignupPage(),
  };

  IconData get _roleIcon => switch (role) {
    'Doctor' => Icons.medical_services_rounded,
    'Receptionist' => Icons.support_agent_rounded,
    'Diagnostic Center' => Icons.biotech_rounded,
    _ => Icons.person_rounded,
  };

  String get _roleDescription => switch (role) {
    'Doctor' => 'Manage your clinic and care for your patients.',
    'Receptionist' => 'Manage appointments and support your clinic team.',
    'Diagnostic Center' => 'Manage diagnostic test requests and reports.',
    _ => 'Find doctors, book tokens and follow your visit.',
  };

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 760;
                  final brand = _ClinicBrandPanel(
                    compact: compact,
                    icon: _roleIcon,
                    title: 'SWASTHNIK',
                    subtitle: _roleDescription,
                    role: role,
                  );
                  final access = _PortalSurfaceCard(
                    padding: EdgeInsets.all(compact ? 22 : 42),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                            tooltip: 'Back to account types',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                            color: AppColors.primary,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.background,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: AppColors.lavender,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: compact
                              ? Alignment.center
                              : Alignment.centerLeft,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: AppColors.lavender.withValues(alpha: .55),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _roleIcon,
                              size: 42,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          '$role Access',
                          textAlign: compact
                              ? TextAlign.center
                              : TextAlign.left,
                          style: const TextStyle(
                            color: AppColors.darkNavy,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose an option to continue.',
                          textAlign: compact
                              ? TextAlign.center
                              : TextAlign.left,
                          style: const TextStyle(
                            color: AppColors.bodyText,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _AccessActionButton(
                          icon: Icons.login_rounded,
                          title: 'Login',
                          primary: true,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => _loginPage()),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _AccessActionButton(
                          icon: Icons.person_add_alt_1_rounded,
                          title: 'Create a New Account',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => _createPage()),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (compact) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: 210, child: brand),
                        const SizedBox(height: 14),
                        access,
                      ],
                    );
                  }
                  return SizedBox(
                    height: 610,
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: brand),
                        const SizedBox(width: 14),
                        Expanded(flex: 6, child: access),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ClinicBrandPanel extends StatelessWidget {
  const _ClinicBrandPanel({
    required this.compact,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.role,
    this.showStethoscope = false,
  });

  final bool compact;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? role;
  final bool showStethoscope;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(compact ? 20 : 34),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF334BB5), AppColors.primary, Color(0xFF172B78)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      image: showStethoscope
          ? DecorationImage(
              image: const AssetImage('assets/images/clinic_background.png'),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              colorFilter: ColorFilter.mode(
                const Color(0x224856C9),
                BlendMode.srcATop,
              ),
            )
          : null,
      borderRadius: BorderRadius.circular(26),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: .18),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          right: -22,
          top: -28,
          child: Icon(
            Icons.add_rounded,
            size: compact ? 90 : 130,
            color: Colors.white.withValues(alpha: .08),
          ),
        ),
        Positioned(
          left: -28,
          bottom: -35,
          child: Icon(
            Icons.medical_services_outlined,
            size: compact ? 110 : 170,
            color: Colors.white.withValues(alpha: .06),
          ),
        ),
        Transform.translate(
          offset: role == null ? Offset(0, compact ? -12 : -22) : Offset.zero,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: role == null
                ? [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 16 : 28,
                        vertical: compact ? 20 : 26,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .94),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.secondary.withValues(alpha: .24),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF172554,
                            ).withValues(alpha: .16),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SWASTHNIK',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color(0xFF172554),
                              fontSize: compact ? 29 : 40,
                              fontWeight: FontWeight.w900,
                              letterSpacing: compact ? 1.2 : 2.0,
                              height: 1.05,
                            ),
                          ),
                          SizedBox(height: compact ? 12 : 16),
                          Container(
                            width: compact ? 42 : 54,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          SizedBox(height: compact ? 12 : 16),
                          Text(
                            'Smarter Clinics. Better Care.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color(0xFF293A9B),
                              fontSize: compact ? 15 : 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .2,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]
                : [
                    Container(
                      width: compact ? 66 : 94,
                      height: compact ? 66 : 94,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .35),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: compact ? 38 : 56,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 18),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 23 : 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .92),
                        fontSize: compact ? 13 : 17,
                        height: 1.45,
                      ),
                    ),
                  ],
          ),
        ),
      ],
    ),
  );
}

class _StethoscopePainter extends CustomPainter {
  const _StethoscopePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 160;
    final scaleY = size.height / 66;
    canvas.save();
    canvas.scale(scaleX, scaleY);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final leftTube = Path()
      ..moveTo(49, 7)
      ..lineTo(49, 22)
      ..cubicTo(49, 38, 59, 47, 74, 47)
      ..cubicTo(89, 47, 99, 38, 99, 22)
      ..lineTo(99, 14);
    canvas.drawPath(leftTube, paint);

    final rightTube = Path()
      ..moveTo(61, 7)
      ..lineTo(61, 19)
      ..cubicTo(61, 28, 66, 33, 74, 33);
    canvas.drawPath(rightTube, paint);

    canvas.drawLine(const Offset(45, 5), const Offset(53, 5), paint);
    canvas.drawLine(const Offset(57, 5), const Offset(65, 5), paint);
    canvas.drawCircle(const Offset(99, 12), 5, paint);
    canvas.drawCircle(const Offset(74, 47), 3.5, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StethoscopePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AccountTypeButton extends StatelessWidget {
  const _AccountTypeButton({
    required this.icon,
    required this.title,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => Material(
    color: primary ? AppColors.primary : AppColors.background,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: primary ? AppColors.primary : AppColors.lavender,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: primary ? Colors.white : AppColors.primary,
              size: 30,
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: primary ? Colors.white : AppColors.darkNavy,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: primary ? Colors.white : AppColors.primary,
              size: 30,
            ),
          ],
        ),
      ),
    ),
  );
}

class _AccessActionButton extends StatelessWidget {
  const _AccessActionButton({
    required this.icon,
    required this.title,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => Material(
    color: primary ? AppColors.primary : AppColors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 78,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: primary ? AppColors.primary : AppColors.secondary,
            width: primary ? 1 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .10),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: primary ? Colors.white : AppColors.primary,
              size: 27,
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: primary ? Colors.white : AppColors.primary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: primary ? Colors.white : AppColors.primary,
              size: 28,
            ),
          ],
        ),
      ),
    ),
  );
}

class StaffCreateChoicePage extends StatelessWidget {
  const StaffCreateChoicePage({super.key});

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _PortalSurfaceCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose account type',
                    style: TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Select whether you are registering as a doctor or joining a clinic as a receptionist.',
                    style: TextStyle(color: AppColors.bodyText, fontSize: 13.5),
                  ),
                  const SizedBox(height: 20),
                  _RoleChoiceTile(
                    icon: Icons.medical_services_outlined,
                    title: 'Doctor – Create clinic profile',
                    subtitle:
                        'Configure clinic timings, upload your profile photo, generate your receptionist code, and manage consultations.',
                    isPrimary: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DoctorCreateAccountPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RoleChoiceTile(
                    icon: Icons.support_agent,
                    title: 'Receptionist – Join a clinic',
                    subtitle:
                        'Enter the doctor-provided clinic code to manage walk-in entries and mark absent patients.',
                    isPrimary: false,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ReceptionistCreateAccountPage(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RoleChoiceTile extends StatelessWidget {
  const _RoleChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isPrimary,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPrimary
            ? AppColors.lavender.withValues(alpha: 0.25)
            : AppColors.background.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPrimary ? AppColors.secondary : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isPrimary ? AppColors.primary : AppColors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isPrimary ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Icon(
              icon,
              color: isPrimary ? AppColors.white : AppColors.secondary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.darkNavy,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.bodyText,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right, color: AppColors.secondary),
        ],
      ),
    ),
  );
}

class DoctorCreateAccountPage extends StatefulWidget {
  const DoctorCreateAccountPage({super.key});
  @override
  State<DoctorCreateAccountPage> createState() =>
      _DoctorCreateAccountPageState();
}

class _DoctorCreateAccountPageState extends State<DoctorCreateAccountPage> {
  final formKey = GlobalKey<FormState>();
  final doctor = TextEditingController();
  final clinic = TextEditingController();
  final otherSpeciality = TextEditingController();
  final qualification = TextEditingController();
  final address = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final doctorPassword = TextEditingController();
  final morningStart = TextEditingController(text: '09:00');
  final morningEnd = TextEditingController(text: '12:00');
  final eveningStart = TextEditingController(text: '05:00');
  final eveningEnd = TextEditingController(text: '08:00');
  final minimumFee = TextEditingController();
  final maximumFee = TextEditingController();
  final averageMinutes = TextEditingController(text: '10');
  final registrationNumber = TextEditingController();
  final onlineFee = TextEditingController();
  String morningStartPeriod = 'AM';
  String morningEndPeriod = 'PM';
  String eveningStartPeriod = 'PM';
  String eveningEndPeriod = 'PM';
  String? _selectedSpeciality;
  String _selectedProfilePhotoData = '';
  String _selectedClinicPhotoData = '';
  String _degreePhotoData = '';
  String _signatureImageData = '';
  String _paymentQrData = '';
  String _selectedAvatarPresetId = '';
  bool _isPickingProfilePhoto = false;
  bool _isPickingClinicPhoto = false;
  bool _offersOnlineConsultation = false;
  bool _isPickingSignature = false;
  bool _isPickingPaymentQr = false;
  bool _showDoctorPassword = false;
  bool _googleSelected = false;
  bool _isCreating = false;

  @override
  void dispose() {
    for (final c in [
      doctor,
      clinic,
      otherSpeciality,
      qualification,
      address,
      phone,
      email,
      doctorPassword,
      morningStart,
      morningEnd,
      eveningStart,
      eveningEnd,
      minimumFee,
      maximumFee,
      averageMinutes,
      registrationNumber,
      onlineFee,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? requiredValue(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  String? _validateTime(String? value, String period) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Required';
    if (parseClock('$text $period') == null) return 'Enter a valid time';
    return null;
  }

  String? _validateDoctorPassword(String? value) {
    if (_googleSelected) return null;
    final text = value ?? '';
    if (text.isEmpty) return 'Password is required';
    if (text.length < 6) return 'Use at least 6 characters';
    if (text.length > 60) return 'Use no more than 60 characters';
    return null;
  }

  Future<void> _selectGoogleAccount() async {
    try {
      final credential = await FirebaseBackend.instance
          .beginGoogleAccountSelection();
      final existing = await FirebaseBackend.instance.loadUserProfile();
      if (existing != null) {
        await FirebaseBackend.instance.signOut();
        if (mounted)
          showMessage(
            context,
            'This Google account already has a profile. Please log in instead.',
          );
        return;
      }
      if (!mounted) return;
      setState(() {
        _googleSelected = true;
        email.text = credential.user?.email ?? '';
        doctor.text = credential.user?.displayName ?? '';
        doctorPassword.clear();
      });
    } on FirebaseAuthException catch (error) {
      if (mounted) showMessage(context, _staffAuthError(error));
    } catch (error) {
      if (mounted)
        showMessage(context, 'Google account selection failed: $error');
    }
  }

  Widget _timePair(_TimeInputField start, _TimeInputField end) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 440) {
        return Column(children: [start, const SizedBox(height: 10), end]);
      }
      return Row(
        children: [
          Expanded(child: start),
          const SizedBox(width: 12),
          Expanded(child: end),
        ],
      );
    },
  );

  Future<void> _browseClinicPhoto() async {
    if (_isPickingClinicPhoto) return;
    setState(() => _isPickingClinicPhoto = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
        dialogTitle: 'Choose clinic exterior or banner photo',
      );
      if (files.isEmpty) return;
      final file = files.first;
      final length = await file.length();
      if (!mounted) return;
      if (length != null && length > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a clinic photo smaller than 5 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a clinic photo smaller than 5 MB.');
        return;
      }
      final cropped = await showImageCropDialog(
        context: context,
        bytes: bytes,
        title: 'Adjust clinic photo',
        aspectRatio: 16 / 5,
        outputWidth: 1600,
      );
      if (cropped != null && mounted) {
        setState(() => _selectedClinicPhotoData = cropped);
      }
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not open the image picker: $error');
      }
    } finally {
      if (mounted) setState(() => _isPickingClinicPhoto = false);
    }
  }

  Future<void> _browseDegreePhoto() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
      dialogTitle: 'Choose degree certificate photo',
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      showMessage(context, 'Choose a degree image smaller than 5 MB.');
      return;
    }
    final extension = (file.extension ?? '').toLowerCase();
    final mimeType = switch (extension) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => null,
    };
    if (mimeType == null) {
      showMessage(context, 'Choose a JPG, PNG, WEBP, or GIF image.');
      return;
    }
    setState(
      () => _degreePhotoData = 'data:$mimeType;base64,${base64Encode(bytes)}',
    );
  }

  Future<void> _browseProfilePhoto() async {
    if (_isPickingProfilePhoto) return;
    setState(() => _isPickingProfilePhoto = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
        dialogTitle: 'Choose doctor profile photo',
      );
      if (files.isEmpty) return;
      final file = files.first;
      if (!mounted) return;
      final fileLength = await file.length();
      if (!mounted) return;
      if (fileLength != null && fileLength > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a profile image smaller than 5 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a profile image smaller than 5 MB.');
        return;
      }

      final cropped = await showImageCropDialog(
        context: context,
        bytes: bytes,
        title: 'Adjust doctor profile photo',
        aspectRatio: 1,
        outputWidth: 900,
      );
      if (cropped != null && mounted) {
        setState(() {
          _selectedProfilePhotoData = cropped;
          _selectedAvatarPresetId = '';
        });
      }
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not open the image picker: $error');
      }
    } finally {
      if (mounted) setState(() => _isPickingProfilePhoto = false);
    }
  }

  Future<void> _browseSignature() async {
    if (_isPickingSignature) return;
    setState(() => _isPickingSignature = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
        dialogTitle: 'Choose doctor signature image',
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a signature image smaller than 5 MB.');
        return;
      }
      final cropped = await showImageCropDialog(
        context: context,
        bytes: bytes,
        title: 'Crop doctor signature',
        aspectRatio: 3.2,
        transparentPng: true,
        outputWidth: 900,
      );
      if (cropped != null && mounted)
        setState(() => _signatureImageData = cropped);
    } catch (error) {
      if (mounted)
        showMessage(context, 'Could not open the signature image: $error');
    } finally {
      if (mounted) setState(() => _isPickingSignature = false);
    }
  }

  Future<void> _browsePaymentQr() async {
    if (_isPickingPaymentQr) return;
    setState(() => _isPickingPaymentQr = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
        dialogTitle: 'Choose clinic payment QR code',
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        showMessage(context, 'Choose a QR image smaller than 5 MB.');
        return;
      }
      final cropped = await showImageCropDialog(
        context: context,
        bytes: bytes,
        title: 'Crop payment QR code',
        aspectRatio: 1,
        outputWidth: 900,
      );
      if (cropped != null && mounted) setState(() => _paymentQrData = cropped);
    } catch (error) {
      if (mounted)
        showMessage(context, 'Could not open the payment QR: $error');
    } finally {
      if (mounted) setState(() => _isPickingPaymentQr = false);
    }
  }

  Future<void> create() async {
    if (_isCreating) return;
    if (!formKey.currentState!.validate()) return;
    if (_selectedProfilePhotoData.isEmpty) {
      showMessage(context, 'Upload the doctor’s profile photo to continue.');
      return;
    }
    if (_selectedClinicPhotoData.isEmpty) {
      showMessage(
        context,
        'Upload a clinic exterior or banner photo to continue.',
      );
      return;
    }
    if (_signatureImageData.isEmpty) {
      showMessage(context, 'Upload the doctor’s signature image to continue.');
      return;
    }
    if (registrationNumber.text.trim().isEmpty) {
      showMessage(context, 'Enter the doctor’s medical registration number.');
      return;
    }
    final onlineFeeValue = int.tryParse(onlineFee.text.trim());
    if (_offersOnlineConsultation &&
        (_paymentQrData.isEmpty ||
            onlineFeeValue == null ||
            onlineFeeValue < 1)) {
      showMessage(
        context,
        'Online consultation needs a payment QR and a valid fee.',
      );
      return;
    }
    if (_selectedSpeciality == null) {
      showMessage(context, 'Choose a doctor category to continue.');
      return;
    }
    if (_selectedSpeciality == 'Other' && otherSpeciality.text.trim().isEmpty) {
      showMessage(context, 'Enter the doctor speciality for Other.');
      return;
    }
    final mStart = parseClock(
      '${morningStart.text.trim()} $morningStartPeriod',
    );
    final mEnd = parseClock('${morningEnd.text.trim()} $morningEndPeriod');
    final eStart = parseClock(
      '${eveningStart.text.trim()} $eveningStartPeriod',
    );
    final eEnd = parseClock('${eveningEnd.text.trim()} $eveningEndPeriod');
    if (mStart == null || mEnd == null || eStart == null || eEnd == null) {
      showMessage(
        context,
        'Enter valid consultation times and choose AM or PM for each field.',
      );
      return;
    }
    if (mEnd <= mStart || eEnd == eStart) {
      showMessage(
        context,
        'Morning end must follow its start; evening times must differ.',
      );
      return;
    }

    final minFee = int.tryParse(minimumFee.text.trim());
    final maxFee = int.tryParse(maximumFee.text.trim());
    if (minFee == null || maxFee == null || minFee < 0 || maxFee < minFee) {
      showMessage(
        context,
        'Enter valid estimated fees; maximum must be at least the minimum.',
      );
      return;
    }
    final averageDuration = int.tryParse(averageMinutes.text.trim());
    if (averageDuration == null ||
        averageDuration < 1 ||
        averageDuration > 240) {
      showMessage(
        context,
        'Enter an average consultation time between 1 and 240 minutes.',
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final normalizedEmail = email.text.trim();
      _selectedAvatarPresetByEmail[normalizedEmail.toLowerCase()] =
          _selectedAvatarPresetId;

      try {
        final backend = FirebaseBackend.instance;
        if (_googleSelected) {
          await backend.saveGoogleProfile(
            role: 'Doctor',
            name: doctor.text,
            phone: phone.text,
          );
        } else if (backend.currentUser?.email?.toLowerCase() !=
                normalizedEmail.toLowerCase() ||
            (await backend.loadUserProfile()) == null) {
          await backend.register(
            name: doctor.text.trim(),
            email: normalizedEmail,
            phone: phone.text.trim(),
            password: doctorPassword.text,
            role: 'Doctor',
          );
        }
        if (_selectedProfilePhotoData.startsWith('data:image/')) {
          _selectedProfilePhotoData = await backend.uploadImageDataUrl(
            dataUrl: _selectedProfilePhotoData,
            imageType: 'doctor_profile',
          );
        }
        if (_selectedClinicPhotoData.startsWith('data:image/')) {
          _selectedClinicPhotoData = await backend.uploadImageDataUrl(
            dataUrl: _selectedClinicPhotoData,
            imageType: 'clinic_banner',
          );
        }
        if (_signatureImageData.startsWith('data:image/')) {
          _signatureImageData = await backend.uploadImageDataUrl(
            dataUrl: _signatureImageData,
            imageType: 'doctor_signature',
          );
        }
        if (_paymentQrData.startsWith('data:image/')) {
          _paymentQrData = await backend.uploadImageDataUrl(
            dataUrl: _paymentQrData,
            imageType: 'clinic_payment_qr',
          );
        }
        if (_degreePhotoData.startsWith('data:image/')) {
          _degreePhotoData = await backend.uploadImageDataUrl(
            dataUrl: _degreePhotoData,
            imageType: 'degree_certificate',
          );
        }
      } on FirebaseAuthException catch (error) {
        showMessage(context, _staffAuthError(error));
        return;
      } catch (error) {
        showMessage(context, 'Could not create the account: $error');
        return;
      }

      final created = DemoStore.instance.createClinic(
        doctorName: doctor.text.trim(),
        clinicName: clinic.text.trim(),
        speciality: _selectedSpeciality == 'Other'
            ? otherSpeciality.text.trim()
            : _selectedSpeciality!,
        specialityCategory: _selectedSpeciality!,
        qualification: qualification.text.trim(),
        address: address.text.trim(),
        phone: phone.text.trim(),
        email: normalizedEmail,
        profilePhoto: _selectedProfilePhotoData,
        degreePhoto: _degreePhotoData,
        clinicPhoto: _selectedClinicPhotoData,
        morningStart: '${morningStart.text.trim()} $morningStartPeriod',
        morningEnd: '${morningEnd.text.trim()} $morningEndPeriod',
        eveningStart: '${eveningStart.text.trim()} $eveningStartPeriod',
        eveningEnd: '${eveningEnd.text.trim()} $eveningEndPeriod',
        minimumEstimatedFee: minFee,
        maximumEstimatedFee: maxFee,
        averageMinutes: averageDuration,
        registrationNumber: registrationNumber.text.trim(),
        signatureImage: _signatureImageData,
        offersOnlineConsultation: _offersOnlineConsultation,
        onlineConsultationFee: _offersOnlineConsultation ? onlineFeeValue! : 0,
        paymentQr: _paymentQrData,
      );
      try {
        await FirebaseBackend.instance.saveClinic(
          created.id,
          created.toFirestore(),
          inviteCode: created.inviteCode,
        );
        await DemoStore.instance.loadFirebaseClinics();
      } catch (error) {
        showMessage(context, 'Clinic profile could not be saved: $error');
        return;
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => DoctorCreatedPage(clinic: created)),
        (_) => false,
      );
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Doctor Registration')),
      body: Form(
        key: formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _PortalSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Create your doctor and clinic profile',
                        style: TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Fields marked mandatory are required to activate your clinic profile and receptionist invite code.',
                        style: TextStyle(color: AppColors.bodyText),
                      ),
                      const SizedBox(height: 20),
                      const _FormSectionHeader(
                        icon: Icons.person_outline,
                        title: 'Doctor details',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _googleSelected
                            ? null
                            : _selectGoogleAccount,
                        icon: const Icon(Icons.g_mobiledata, size: 24),
                        label: Text(
                          _googleSelected
                              ? 'Google account selected'
                              : 'Continue with Google',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            _DoctorProfileAvatar(
                              clinic: null,
                              radius: 28,
                              presetOverride: _selectedAvatarPresetId,
                              urlOverride: _selectedProfilePhotoData,
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Doctor profile photo *',
                                    style: TextStyle(
                                      color: AppColors.darkNavy,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Displayed in the doctor dashboard header and clinic profile.',
                                    style: TextStyle(
                                      color: AppColors.bodyText,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: _isPickingProfilePhoto
                                  ? null
                                  : _browseProfilePhoto,
                              icon: _isPickingProfilePhoto
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.add_a_photo_outlined,
                                      size: 17,
                                    ),
                              label: Text(
                                _isPickingProfilePhoto
                                    ? 'Opening files…'
                                    : 'Browse Photo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      LabeledField(
                        controller: doctor,
                        label: 'Doctor full name *',
                        validator: requiredValue,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: registrationNumber,
                        validator: requiredValue,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Medical registration number *',
                          helperText:
                              'Enter the professional registration number issued to this doctor.',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Prescription signature image *',
                              style: TextStyle(
                                color: AppColors.darkNavy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Crop a clear signature. The same saved image will appear on each prescription.',
                              style: TextStyle(
                                color: AppColors.bodyText,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            AspectRatio(
                              aspectRatio: 3.2,
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: AppColors.border),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: _signatureImageData.isEmpty
                                    ? const Icon(
                                        Icons.draw_outlined,
                                        color: AppColors.secondary,
                                        size: 32,
                                      )
                                    : Image(
                                        image: profilePhotoProvider(
                                          _signatureImageData,
                                        )!,
                                        fit: BoxFit.contain,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _isPickingSignature
                                  ? null
                                  : _browseSignature,
                              icon: _isPickingSignature
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.draw_outlined),
                              label: Text(
                                _signatureImageData.isEmpty
                                    ? 'Upload and crop signature *'
                                    : 'Change signature',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedSpeciality,
                        decoration: const InputDecoration(
                          labelText: 'Doctor category *',
                        ),
                        items: [...clinicSpecialityCategories, 'Other']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _selectedSpeciality = value),
                        validator: (value) =>
                            value == null ? 'Choose a category' : null,
                      ),
                      if (_selectedSpeciality == 'Other') ...[
                        const SizedBox(height: 12),
                        LabeledField(
                          controller: otherSpeciality,
                          label: 'Speciality / type of doctor *',
                          validator: requiredValue,
                        ),
                        const SizedBox(height: 12),
                        LabeledField(
                          controller: qualification,
                          label: 'Qualification *',
                          validator: requiredValue,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: phone,
                              keyboardType: TextInputType.phone,
                              validator: _validatePhone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(10),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Contact number (10 digits) *',
                                hintText: 'e.g. 9876543210',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: email,
                              readOnly: _googleSelected,
                              keyboardType: TextInputType.emailAddress,
                              validator: _validateEmail,
                              decoration: InputDecoration(
                                labelText: 'Email address *',
                                suffixIcon: _googleSelected
                                    ? const Icon(Icons.verified_outlined)
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      const _FormSectionHeader(
                        icon: Icons.local_hospital_outlined,
                        title: 'Clinic details',
                      ),
                      const SizedBox(height: 12),
                      LabeledField(
                        controller: clinic,
                        label: 'Clinic name *',
                        validator: requiredValue,
                      ),
                      const SizedBox(height: 12),
                      LabeledField(
                        controller: address,
                        label: 'Full clinic address *',
                        maxLines: 2,
                        helper:
                            'Enter the complete address patients can use in Maps.',
                        validator: requiredValue,
                      ),
                      const SizedBox(height: 12),
                      if (!_googleSelected)
                        TextFormField(
                          controller: doctorPassword,
                          obscureText: !_showDoctorPassword,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(60),
                          ],
                          validator: _validateDoctorPassword,
                          decoration: InputDecoration(
                            labelText: 'Set password *',
                            helperText: 'Use 6–60 characters.',
                            suffixIcon: IconButton(
                              tooltip: _showDoctorPassword
                                  ? 'Hide password'
                                  : 'Show password',
                              onPressed: () => setState(
                                () =>
                                    _showDoctorPassword = !_showDoctorPassword,
                              ),
                              icon: Icon(
                                _showDoctorPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _browseDegreePhoto,
                        icon: const Icon(Icons.workspace_premium_outlined),
                        label: Text(
                          _degreePhotoData.isEmpty
                              ? 'Upload degree photo (optional)'
                              : 'Degree photo selected',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Clinic exterior / banner photo *',
                              style: TextStyle(
                                color: AppColors.darkNavy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Upload a clear photo of the outside of your clinic. Patients will see it when they open your doctor profile.',
                              style: TextStyle(
                                color: AppColors.bodyText,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_selectedClinicPhotoData.isNotEmpty)
                              AspectRatio(
                                aspectRatio: 16 / 5,
                                child: Image(
                                  image: profilePhotoProvider(
                                    _selectedClinicPhotoData,
                                  )!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              Container(
                                height: 100,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: AppColors.secondary,
                                  size: 32,
                                ),
                              ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _isPickingClinicPhoto
                                  ? null
                                  : _browseClinicPhoto,
                              icon: const Icon(Icons.folder_open_outlined),
                              label: Text(
                                _isPickingClinicPhoto
                                    ? 'Opening files…'
                                    : _selectedClinicPhotoData.isEmpty
                                    ? 'Choose clinic photo *'
                                    : 'Change clinic photo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      const _FormSectionHeader(
                        icon: Icons.schedule_outlined,
                        title: 'Consultation timings *',
                      ),
                      const Text(
                        'Set the clinic’s usual morning and evening hours.',
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Morning session',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      _timePair(
                        _TimeInputField(
                          controller: morningStart,
                          label: 'Start *',
                          period: morningStartPeriod,
                          onPeriodChanged: (value) =>
                              setState(() => morningStartPeriod = value),
                          validator: (value) =>
                              _validateTime(value, morningStartPeriod),
                        ),
                        _TimeInputField(
                          controller: morningEnd,
                          label: 'End *',
                          period: morningEndPeriod,
                          onPeriodChanged: (value) =>
                              setState(() => morningEndPeriod = value),
                          validator: (value) =>
                              _validateTime(value, morningEndPeriod),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Evening session',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      _timePair(
                        _TimeInputField(
                          controller: eveningStart,
                          label: 'Start *',
                          period: eveningStartPeriod,
                          onPeriodChanged: (value) =>
                              setState(() => eveningStartPeriod = value),
                          validator: (value) =>
                              _validateTime(value, eveningStartPeriod),
                        ),
                        _TimeInputField(
                          controller: eveningEnd,
                          label: 'End *',
                          period: eveningEndPeriod,
                          onPeriodChanged: (value) =>
                              setState(() => eveningEndPeriod = value),
                          validator: (value) =>
                              _validateTime(value, eveningEndPeriod),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _FormSectionHeader(
                        icon: Icons.currency_rupee_rounded,
                        title: 'Estimated consultation fees *',
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final minField = TextFormField(
                            controller: minimumFee,
                            keyboardType: TextInputType.number,
                            validator: (value) =>
                                int.tryParse(value?.trim() ?? '') == null
                                ? 'Enter minimum fee'
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Minimum fee (₹) *',
                              hintText: 'e.g. 1000',
                            ),
                          );
                          final maxField = TextFormField(
                            controller: maximumFee,
                            keyboardType: TextInputType.number,
                            validator: (value) =>
                                int.tryParse(value?.trim() ?? '') == null
                                ? 'Enter maximum fee'
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Maximum fee (₹) *',
                              hintText: 'e.g. 1200',
                            ),
                          );
                          if (constraints.maxWidth < 440) {
                            return Column(
                              children: [
                                minField,
                                const SizedBox(height: 10),
                                maxField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: minField),
                              const SizedBox(width: 12),
                              Expanded(child: maxField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _offersOnlineConsultation,
                        onChanged: (value) =>
                            setState(() => _offersOnlineConsultation = value),
                        title: const Text('Offer online consultations'),
                        subtitle: const Text(
                          'Patients can request online visits only when this is enabled.',
                        ),
                      ),
                      if (_offersOnlineConsultation) ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: onlineFee,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) {
                            if (!_offersOnlineConsultation) return null;
                            final amount = int.tryParse(value?.trim() ?? '');
                            return amount == null || amount < 1
                                ? 'Enter the online consultation fee'
                                : null;
                          },
                          decoration: const InputDecoration(
                            labelText: 'Online consultation fee (₹) *',
                            prefixIcon: Icon(Icons.currency_rupee),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_paymentQrData.isNotEmpty)
                          Center(
                            child: Image(
                              image: profilePhotoProvider(_paymentQrData)!,
                              width: 180,
                              height: 180,
                              fit: BoxFit.contain,
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: _isPickingPaymentQr
                              ? null
                              : _browsePaymentQr,
                          icon: _isPickingPaymentQr
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.qr_code_2),
                          label: Text(
                            _paymentQrData.isEmpty
                                ? 'Upload payment QR code *'
                                : 'Change payment QR code',
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'Online requests are added to the queue only after clinic staff verifies the UPI payment and approves the request.',
                            style: TextStyle(
                              color: AppColors.bodyText,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: averageMinutes,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          final minutes = int.tryParse(value?.trim() ?? '');
                          return minutes == null || minutes < 1 || minutes > 240
                              ? 'Enter a value from 1 to 240 minutes'
                              : null;
                        },
                        decoration: const InputDecoration(
                          labelText: 'Average time per patient (minutes) *',
                          hintText: 'e.g. 5',
                          helperText: 'Used to estimate queue turn times.',
                          prefixIcon: Icon(Icons.timer_outlined),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isCreating ? null : create,
                          child: _isCreating
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Text('Creating profile...'),
                                  ],
                                )
                              : const Text('Create doctor account and clinic'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _TimeInputField extends StatelessWidget {
  const _TimeInputField({
    required this.controller,
    required this.label,
    required this.validator,
    required this.period,
    required this.onPeriodChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;
  final String period;
  final ValueChanged<String> onPeriodChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      hintText: 'e.g. 9:00',
      suffixIcon: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: period,
            isDense: true,
            items: const [
              DropdownMenuItem(value: 'AM', child: Text('AM')),
              DropdownMenuItem(value: 'PM', child: Text('PM')),
            ],
            onChanged: (value) {
              if (value != null) onPeriodChanged(value);
            },
          ),
        ),
      ),
    ),
  );
}

class _FormSectionHeader extends StatelessWidget {
  const _FormSectionHeader({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppColors.secondary),
      const SizedBox(width: 8),
      Text(
        title,
        style: const TextStyle(
          color: AppColors.darkNavy,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class DoctorCreatedPage extends StatelessWidget {
  const DoctorCreatedPage({super.key, required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Clinic Profile Created')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _PortalSurfaceCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _DoctorProfileAvatar(clinic: clinic, radius: 28),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Clinic profile created',
                              style: TextStyle(
                                color: AppColors.darkNavy,
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${clinic.doctorName} • ${clinic.speciality}',
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.success,
                        size: 28,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          clinic.clinicName,
                          style: const TextStyle(
                            color: AppColors.darkNavy,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(clinic.address),
                        Text('Contact: ${clinic.phone}'),
                        Text(clinic.timings),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.lavender.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.secondary),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Receptionist invitation code',
                                style: TextStyle(
                                  color: AppColors.darkNavy,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SelectableText(
                                clinic.inviteCode,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: clinic.inviteCode),
                            );
                            showMessage(
                              context,
                              'Invitation code copied: ${clinic.inviteCode}',
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _StaffBanner(
                    text:
                        'Share this code only with your authorised receptionist so they can join your clinic and manage walk-in entries.',
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.dashboard_outlined, size: 18),
                      onPressed: () => Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StaffDashboard(),
                        ),
                        (_) => false,
                      ),
                      label: const Text('Open doctor dashboard'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class StaffLoginPage extends StatefulWidget {
  const StaffLoginPage({super.key, this.initialRole});
  final String? initialRole;

  @override
  State<StaffLoginPage> createState() => _StaffLoginPageState();
}

class _StaffLoginPageState extends State<StaffLoginPage> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  late String role;
  bool showPassword = false;

  @override
  void initState() {
    super.initState();
    role = widget.initialRole ?? 'Doctor';
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (!formKey.currentState!.validate()) return;
    final store = DemoStore.instance;
    try {
      await FirebaseBackend.instance.signIn(
        email: email.text.trim(),
        password: password.text,
      );
      await store.loadFirebaseClinics();
    } on FirebaseAuthException catch (error) {
      showMessage(context, _staffAuthError(error));
      return;
    } catch (error) {
      showMessage(context, 'Could not sign in: $error');
      return;
    }
    if (role == 'Doctor') {
      final match = store.clinics.where(
        (c) => c.email.toLowerCase() == email.text.trim().toLowerCase(),
      );
      if (match.isEmpty) {
        await FirebaseBackend.instance.signOut();
        showMessage(
          context,
          'No doctor profile found for this email in this demo.',
        );
        return;
      }
      if (FirebaseBackend.instance.currentUser?.email?.toLowerCase() !=
          match.first.email.toLowerCase()) {
        await FirebaseBackend.instance.signOut();
        showMessage(context, 'No doctor clinic is linked to this account.');
        return;
      }
      store.staffRole = 'Doctor';
      store.staffEmail = email.text.trim();
      store.selectedClinicId = match.first.id;
      final doctorProfile = await FirebaseBackend.instance.loadUserProfile();
      match.first.inviteCode = '${doctorProfile?['clinicInviteCode'] ?? ''}';
    } else {
      final profile = await FirebaseBackend.instance.loadUserProfile();
      final clinicId = profile?['clinicId'] as String?;
      final clinic = clinicId == null ? null : store.clinicById(clinicId);
      if (clinic == null || profile?['accountType'] != 'receptionist') {
        await FirebaseBackend.instance.signOut();
        showMessage(
          context,
          'No receptionist clinic is linked to this account. Create your receptionist account first.',
        );
        return;
      }
      store.staffRole = 'Receptionist';
      store.staffEmail = email.text.trim();
      store.selectedClinicId = clinic.id;
    }
    store.notifyChanged();
    if (store.selectedClinicId != null) {
      store.startStaffQueueSync(store.selectedClinicId!);
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const StaffDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Staff Login')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: _PortalSurfaceCard(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Login to your clinic portal',
                      style: TextStyle(
                        color: AppColors.darkNavy,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Access the live consultation queue and clinic desk.',
                      style: TextStyle(color: AppColors.bodyText),
                    ),
                    const SizedBox(height: 18),
                    if (widget.initialRole == null) ...[
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Doctor',
                            icon: Icon(
                              Icons.medical_services_outlined,
                              size: 17,
                            ),
                            label: Text('Doctor'),
                          ),
                          ButtonSegment(
                            value: 'Receptionist',
                            icon: Icon(Icons.support_agent, size: 17),
                            label: Text('Receptionist'),
                          ),
                        ],
                        selected: {role},
                        onSelectionChanged: (v) =>
                            setState(() => role = v.first),
                      ),
                      const SizedBox(height: 18),
                    ],
                    LabeledField(
                      controller: email,
                      label: role == 'Doctor'
                          ? 'Doctor email address *'
                          : 'Receptionist email address *',
                      type: TextInputType.emailAddress,
                      validator: _validateEmail,
                    ),
                    if (role == 'Doctor') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        obscureText: !showPassword,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        validator: (value) => value == null || value.isEmpty
                            ? 'Password is required'
                            : null,
                        decoration: InputDecoration(
                          labelText: 'Password *',
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (role == 'Receptionist') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        obscureText: !showPassword,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        validator: (value) => value == null || value.isEmpty
                            ? 'Password is required'
                            : null,
                        decoration: InputDecoration(
                          labelText: 'Password *',
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (role == 'Receptionist')
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'The clinic code is only needed when creating your receptionist account.',
                          style: TextStyle(color: AppColors.bodyText),
                        ),
                      ),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: login, child: const Text('Login')),
                    TextButton(
                      onPressed: () async {
                        final address = email.text.trim();
                        if (address.isEmpty) {
                          showMessage(
                            context,
                            'Enter your email to receive a reset link.',
                          );
                          return;
                        }
                        try {
                          await FirebaseBackend.instance.sendPasswordReset(
                            address,
                          );
                          if (mounted)
                            showMessage(
                              context,
                              'Password reset link sent to your email.',
                            );
                        } on FirebaseAuthException catch (error) {
                          if (mounted)
                            showMessage(context, _staffAuthError(error));
                        }
                      },
                      child: const Text('Forgot password?'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => widget.initialRole == 'Doctor'
                              ? const DoctorCreateAccountPage()
                              : widget.initialRole == 'Receptionist'
                              ? const ReceptionistCreateAccountPage()
                              : const StaffCreateChoicePage(),
                        ),
                      ),
                      child: const Text('Create a new account'),
                    ),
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

class ReceptionistCreateAccountPage extends StatefulWidget {
  const ReceptionistCreateAccountPage({super.key});
  @override
  State<ReceptionistCreateAccountPage> createState() =>
      _ReceptionistCreateAccountPageState();
}

class _ReceptionistCreateAccountPageState
    extends State<ReceptionistCreateAccountPage> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final code = TextEditingController();
  final password = TextEditingController();
  bool showPassword = false;
  bool _googleSelected = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _selectGoogleAccount() async {
    try {
      final credential = await FirebaseBackend.instance
          .beginGoogleAccountSelection();
      final existing = await FirebaseBackend.instance.loadUserProfile();
      if (existing != null) {
        await FirebaseBackend.instance.signOut();
        if (mounted)
          showMessage(
            context,
            'This Google account already has a profile. Please log in instead.',
          );
        return;
      }
      if (!mounted) return;
      setState(() {
        _googleSelected = true;
        email.text = credential.user?.email ?? '';
        name.text = credential.user?.displayName ?? '';
        password.clear();
      });
    } on FirebaseAuthException catch (error) {
      if (mounted) showMessage(context, _staffAuthError(error));
    } catch (error) {
      if (mounted)
        showMessage(context, 'Google account selection failed: $error');
    }
  }

  Future<void> joinClinic() async {
    if (!formKey.currentState!.validate()) return;
    if (!_googleSelected &&
        (password.text.length < 6 || password.text.length > 60)) {
      showMessage(context, 'Password must contain 6 to 60 characters.');
      return;
    }
    final store = DemoStore.instance;
    try {
      if (_googleSelected) {
        await FirebaseBackend.instance.saveGoogleProfile(
          role: 'Receptionist',
          name: name.text,
          phone: '',
        );
      } else {
        await FirebaseBackend.instance.register(
          name: name.text.trim(),
          email: email.text.trim(),
          phone: '',
          password: password.text,
          role: 'Receptionist',
        );
      }
    } on FirebaseAuthException catch (error) {
      showMessage(context, _staffAuthError(error));
      return;
    } catch (error) {
      showMessage(context, 'Could not create the account: $error');
      return;
    }
    final clinicId = await FirebaseBackend.instance.resolveInviteCode(
      code.text,
    );
    if (clinicId == null) {
      await FirebaseBackend.instance.discardPendingAccount();
      showMessage(context, 'That clinic code is not valid.');
      return;
    }
    try {
      final joinedClinicId = await FirebaseBackend.instance.joinClinic(
        inviteCode: code.text,
        name: name.text,
        phone: '',
      );
      final clinicData = await FirebaseBackend.instance.loadClinic(
        joinedClinicId,
      );
      if (clinicData == null) throw StateError('Clinic profile was not found.');
      final clinic = Clinic.fromFirestore(joinedClinicId, clinicData);
      if (!store.clinics.any((item) => item.id == joinedClinicId)) {
        store.clinics.add(clinic);
      }
      await store.loadFirebaseClinics();
    } catch (error) {
      await FirebaseBackend.instance.signOut();
      showMessage(context, 'Could not join the clinic: $error');
      return;
    }
    store.staffRole = 'Receptionist';
    store.staffEmail = email.text.trim();
    store.selectedClinicId = clinicId;
    store.receptionistClinic[email.text.trim().toLowerCase()] = clinicId;
    store.notifyChanged();
    store.startStaffQueueSync(clinicId);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const StaffDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Receptionist Registration')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: _PortalSurfaceCard(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Join a clinic as receptionist',
                      style: TextStyle(
                        color: AppColors.darkNavy,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter your details and the doctor-provided clinic code to share the live queue.',
                      style: TextStyle(color: AppColors.bodyText),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _googleSelected ? null : _selectGoogleAccount,
                      icon: const Icon(Icons.g_mobiledata, size: 24),
                      label: Text(
                        _googleSelected
                            ? 'Google account selected'
                            : 'Continue with Google',
                      ),
                    ),
                    const SizedBox(height: 12),
                    LabeledField(
                      controller: name,
                      label: 'Full name *',
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Full name is required'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: email,
                      readOnly: _googleSelected,
                      keyboardType: TextInputType.emailAddress,
                      validator: _validateEmail,
                      decoration: InputDecoration(
                        labelText: 'Email address *',
                        suffixIcon: _googleSelected
                            ? const Icon(Icons.verified_outlined)
                            : null,
                      ),
                    ),
                    if (!_googleSelected) const SizedBox(height: 12),
                    if (!_googleSelected)
                      TextFormField(
                        controller: password,
                        obscureText: !showPassword,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        validator: (value) => value == null || value.isEmpty
                            ? 'Password is required'
                            : null,
                        decoration: InputDecoration(
                          labelText: 'Set password *',
                          helperText: 'Use 6–60 characters.',
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    LabeledField(
                      controller: code,
                      label: 'Doctor-provided clinic code *',
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Clinic code is required'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    const _StaffBanner(
                      text:
                          'Once linked, you and the doctor share the same live queue. Use Walk-In Entry to allot tokens to walk-in patients.',
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: joinClinic,
                      child: const Text('Create receptionist account'),
                    ),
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

enum _DashboardTab {
  dashboard,
  myClinic,
  tokenQueue,
  walkInEntry,
  prescriptions,
  profile,
}

enum _QueueFilter { all, waiting, called, completed, skipped }

class _ClosingWarningInfo {
  const _ClosingWarningInfo({
    required this.sessionLabel,
    required this.minutesLeft,
    required this.waitingCount,
    required this.estimatedNeededMinutes,
  });

  final String sessionLabel;
  final int minutesLeft;
  final int waitingCount;
  final int estimatedNeededMinutes;
}

class StaffDashboard extends StatefulWidget {
  const StaffDashboard({super.key});
  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard> {
  final store = DemoStore.instance;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _walkInNameController = TextEditingController();
  final TextEditingController _walkInPhoneController = TextEditingController();

  _DashboardTab _activeTab = _DashboardTab.dashboard;
  _QueueFilter _filter = _QueueFilter.all;
  String? _shownWarningKey;
  String? _staffProfilePhone;
  String? _staffProfileName;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    FirebaseBackend.instance.loadUserProfile().then((profile) {
      if (!mounted || profile == null) return;
      setState(() {
        _staffProfileName = '${profile['name'] ?? ''}';
        _staffProfilePhone = '${profile['phone'] ?? ''}';
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _walkInNameController.dispose();
    _walkInPhoneController.dispose();
    super.dispose();
  }

  _ClosingWarningInfo? _computeClosingWarning(Clinic clinic, int waitingCount) {
    if (!clinic.queueEnabled) return null;
    final schedule = clinic.weeklySchedule[DateTime.now().weekday];
    if (schedule == null) return null;
    final now = TimeOfDay.now();
    final currentMinutes = now.hour * 60 + now.minute;

    _ClosingWarningInfo? checkSession(
      String label,
      String startStr,
      String endStr,
    ) {
      final start = parseClock(startStr);
      final end = parseClock(endStr);
      if (start == null || end == null) return null;
      if (start == end) return null;
      final overnight = end < start;
      if (overnight
          ? currentMinutes < start
          : (currentMinutes < start || currentMinutes >= end)) {
        return null;
      }
      final minutesLeft = overnight
          ? 24 * 60 - currentMinutes + end
          : end - currentMinutes;
      final neededMinutes = waitingCount * clinic.averageMinutes;
      if (minutesLeft <= 30 &&
          (waitingCount >= 15 || neededMinutes > minutesLeft)) {
        return _ClosingWarningInfo(
          sessionLabel: label,
          minutesLeft: minutesLeft,
          waitingCount: waitingCount,
          estimatedNeededMinutes: neededMinutes,
        );
      }
      return null;
    }

    final currentDayWarning =
        checkSession(
          'Morning',
          schedule.morningStart ?? '',
          schedule.morningEnd ?? '',
        ) ??
        checkSession(
          'Evening',
          schedule.eveningStart ?? '',
          schedule.eveningEnd ?? '',
        );
    if (currentDayWarning != null) return currentDayWarning;
    final yesterday =
        clinic.weeklySchedule[DateTime.now().weekday == 1
            ? 7
            : DateTime.now().weekday - 1];
    final yesterdayEnd = parseClock(yesterday?.eveningEnd ?? '');
    final yesterdayStart = parseClock(yesterday?.eveningStart ?? '');
    if (yesterdayStart != null &&
        yesterdayEnd != null &&
        yesterdayEnd < yesterdayStart &&
        currentMinutes <= yesterdayEnd) {
      final neededMinutes = waitingCount * clinic.averageMinutes;
      final minutesLeft = yesterdayEnd - currentMinutes;
      if (minutesLeft <= 30 &&
          (waitingCount >= 15 || neededMinutes > minutesLeft)) {
        return _ClosingWarningInfo(
          sessionLabel: 'Evening',
          minutesLeft: minutesLeft,
          waitingCount: waitingCount,
          estimatedNeededMinutes: neededMinutes,
        );
      }
    }
    return null;
  }

  void _maybeShowClosingPopup(
    Clinic clinic,
    bool isDoctor,
    _ClosingWarningInfo? warning,
  ) {
    if (warning == null) return;
    final key = '${clinic.id}_${warning.sessionLabel}';
    if (_shownWarningKey == key) return;
    _shownWarningKey = key;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openClosingWarningDialog(clinic, isDoctor, warning);
    });
  }

  void _openClosingWarningDialog(
    Clinic clinic,
    bool isDoctor,
    _ClosingWarningInfo warning,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _StaffThemedPage(
        child: AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.waiting),
              SizedBox(width: 10),
              Expanded(child: Text('Consultation Session Ending Soon')),
            ],
          ),
          content: Text(
            '${warning.sessionLabel} consultation ends in ${warning.minutesLeft} minutes, and there are currently ${warning.waitingCount} patients waiting (~${warning.estimatedNeededMinutes} min required).\n\n'
            'It is recommended to pause the queue now so no extra tokens are booked before closing.',
            style: const TextStyle(color: AppColors.bodyText, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Keep Running'),
            ),
            if (isDoctor)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.waiting,
                ),
                onPressed: () {
                  clinic.queueEnabled = false;
                  store.persistClinicSettings(clinic);
                  store.notifyChanged();
                  Navigator.pop(ctx);
                  showMessage(
                    context,
                    'Queue paused. New online token bookings are now stopped.',
                  );
                },
                icon: const Icon(Icons.pause_circle_outline, size: 18),
                label: const Text('Pause Queue Now'),
              )
            else
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Understood'),
              ),
          ],
        ),
      ),
    );
  }

  void callNext(String clinicId) {
    final waiting = store
        .visitsFor(clinicId)
        .where((v) => v.status == VisitStatus.waiting)
        .toList();
    if (waiting.isNotEmpty) {
      store.callVisit(waiting.first);
    }
  }

  Future<void> _allotWalkIn(String clinicId) async {
    final name = _walkInNameController.text.trim();
    final phone = _walkInPhoneController.text.replaceAll(RegExp(r'\D'), '');
    if (name.isEmpty) {
      showMessage(context, 'Enter the walk-in patient name.');
      return;
    }
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      showMessage(
        context,
        'Enter the walk-in patient’s 10-digit mobile number.',
      );
      return;
    }
    try {
      final visit = await store.addWalkIn(name, clinicId, phone: phone);
      if (visit == null) return;
      final assignedToken = visit.token;
      _walkInNameController.clear();
      _walkInPhoneController.clear();
      showMessage(
        context,
        'Token #$assignedToken allotted to $name and added to the Live Queue.',
      );
    } catch (error) {
      showMessage(context, 'Could not add walk-in: $error');
    }
  }

  void showClinicProfile(BuildContext context, Clinic clinic) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _StaffThemedPage(
        child: AlertDialog(
          title: Text(clinic.clinicName),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (clinic.clinicPhoto.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ClinicBannerPhoto(url: clinic.clinicPhoto),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    _DoctorProfileAvatar(clinic: clinic, radius: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            clinic.doctorName,
                            style: const TextStyle(
                              color: AppColors.darkNavy,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            clinic.speciality,
                            style: const TextStyle(
                              color: AppColors.secondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(clinic.address),
                Text('Phone: ${clinic.phone}'),
                Text('Email: ${clinic.email}'),
                const SizedBox(height: 6),
                Text(clinic.timings),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    await store.stopFirebaseSync();
    await FirebaseBackend.instance.signOut();
    store.staffRole = null;
    store.staffEmail = null;
    store.selectedClinicId = null;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WebsiteEntry()),
      (_) => false,
    );
  }

  Future<void> _softRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await store.loadFirebaseClinics();
      if (mounted) showMessage(context, 'Clinic and queue data refreshed.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not refresh data: $error');
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => _StaffThemedPage(
    child: AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final role = store.staffRole ?? 'Doctor';
        final isDoctor = role == 'Doctor';
        final assignedId = store.selectedClinicId;
        final clinic = assignedId == null ? null : store.clinicById(assignedId);
        if (clinic == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Staff Portal')),
            body: Center(
              child: _PortalSurfaceCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No clinic is linked to this account.'),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _logout,
                      child: const Text('Back to portal'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final visits = store.visitsFor(clinic.id);
        final waitingVisits = visits
            .where((v) => v.status == VisitStatus.waiting)
            .toList();
        final calledVisits = visits
            .where((v) => v.status == VisitStatus.called)
            .toList();
        final completedVisits = visits
            .where((v) => v.status == VisitStatus.completed)
            .toList();
        final skippedVisits = visits
            .where((v) => v.status == VisitStatus.skipped)
            .toList();
        final nextAvailableToken = store.nextToken[clinic.id] ?? 1;

        // Keep active tab valid for the logged-in role
        if (!isDoctor && _activeTab == _DashboardTab.myClinic) {
          _activeTab = _DashboardTab.dashboard;
        }
        if (isDoctor && _activeTab == _DashboardTab.walkInEntry) {
          _activeTab = _DashboardTab.dashboard;
        }

        final closingWarning = _computeClosingWarning(
          clinic,
          waitingVisits.length,
        );
        _maybeShowClosingPopup(clinic, isDoctor, closingWarning);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            final sidebar = _ExecutiveSidebar(
              clinic: clinic,
              isDoctor: isDoctor,
              activeTab: _activeTab,
              waitingCount: waitingVisits.length,
              onSelectTab: (tab) {
                setState(() => _activeTab = tab);
                if (!isWide) Navigator.of(context).maybePop();
              },
              onLogout: _logout,
            );

            return Scaffold(
              appBar: isWide
                  ? null
                  : AppBar(
                      leading: _activeTab == _DashboardTab.dashboard
                          ? null
                          : IconButton(
                              tooltip: 'Back to dashboard',
                              onPressed: () => setState(
                                () => _activeTab = _DashboardTab.dashboard,
                              ),
                              icon: const Icon(Icons.arrow_back),
                            ),
                      title: Text(_headerTitle(isDoctor)),
                      actions: [
                        IconButton(
                          tooltip: 'Refresh data',
                          onPressed: _isRefreshing ? null : _softRefresh,
                          icon: _isRefreshing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh),
                        ),
                        _NotificationBellButton(
                          hasAlert: closingWarning != null,
                          onPressed: () {
                            if (closingWarning != null) {
                              _openClosingWarningDialog(
                                clinic,
                                isDoctor,
                                closingWarning,
                              );
                            } else {
                              showMessage(
                                context,
                                'No urgent queue warnings right now.',
                              );
                            }
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _DoctorProfileAvatar(
                            clinic: clinic,
                            radius: 16,
                          ),
                        ),
                      ],
                    ),
              drawer: isWide ? null : Drawer(child: sidebar),
              body: Row(
                children: [
                  if (isWide) SizedBox(width: 244, child: sidebar),
                  Expanded(
                    child: Column(
                      children: [
                        if (isWide)
                          _TopWebsiteBar(
                            title: _headerTitle(isDoctor),
                            clinic: clinic,
                            isDoctor: isDoctor,
                            staffEmail: store.staffEmail ?? '',
                            hasAlert: closingWarning != null,
                            showBack: _activeTab != _DashboardTab.dashboard,
                            onBack: () => setState(
                              () => _activeTab = _DashboardTab.dashboard,
                            ),
                            isRefreshing: _isRefreshing,
                            onRefresh: _softRefresh,
                            onBellPressed: () {
                              if (closingWarning != null) {
                                _openClosingWarningDialog(
                                  clinic,
                                  isDoctor,
                                  closingWarning,
                                );
                              } else {
                                showMessage(
                                  context,
                                  'No urgent queue warnings right now.',
                                );
                              }
                            },
                          ),
                        Expanded(
                          child: Container(
                            color: AppColors.background,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1080,
                                ),
                                child: ListView(
                                  padding: EdgeInsets.all(isWide ? 24 : 16),
                                  children: [
                                    if (closingWarning != null) ...[
                                      _StaffBanner(
                                        icon: Icons.warning_amber_rounded,
                                        color: AppColors.waiting,
                                        text:
                                            '${closingWarning.sessionLabel} hours end in ${closingWarning.minutesLeft} min with ${closingWarning.waitingCount} patients waiting (~${closingWarning.estimatedNeededMinutes} min needed). Consider pausing the queue.',
                                        action: isDoctor
                                            ? FilledButton(
                                                style: FilledButton.styleFrom(
                                                  backgroundColor:
                                                      AppColors.waiting,
                                                ),
                                                onPressed: () {
                                                  clinic.queueEnabled = false;
                                                  store.persistClinicSettings(
                                                    clinic,
                                                  );
                                                  store.notifyChanged();
                                                  showMessage(
                                                    context,
                                                    'Queue paused.',
                                                  );
                                                },
                                                child: const Text(
                                                  'Pause Queue',
                                                ),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                    if (_activeTab == _DashboardTab.dashboard)
                                      isDoctor
                                          ? _buildDoctorDashboardHome(
                                              clinic: clinic,
                                              visits: visits,
                                              waitingVisits: waitingVisits,
                                              calledVisits: calledVisits,
                                              completedVisits: completedVisits,
                                            )
                                          : _buildReceptionistDashboardHome(
                                              clinic: clinic,
                                              visits: visits,
                                              waitingVisits: waitingVisits,
                                              calledVisits: calledVisits,
                                              nextAvailableToken:
                                                  nextAvailableToken,
                                            )
                                    else if (_activeTab ==
                                        _DashboardTab.tokenQueue)
                                      _buildLiveQueuePage(
                                        clinic: clinic,
                                        isDoctor: isDoctor,
                                        allVisits: visits,
                                        waitingVisits: waitingVisits,
                                        calledVisits: calledVisits,
                                        completedVisits: completedVisits,
                                        skippedVisits: skippedVisits,
                                      )
                                    else if (_activeTab ==
                                        _DashboardTab.walkInEntry)
                                      _buildWalkInDeskPage(
                                        clinic: clinic,
                                        isDoctor: isDoctor,
                                        visits: visits,
                                        calledVisits: calledVisits,
                                        waitingVisits: waitingVisits,
                                        nextAvailableToken: nextAvailableToken,
                                      )
                                    else if (_activeTab ==
                                        _DashboardTab.myClinic)
                                      _buildMyClinicPage(
                                        context: context,
                                        clinic: clinic,
                                        visits: visits,
                                      )
                                    else if (_activeTab ==
                                        _DashboardTab.prescriptions)
                                      _buildPrescriptionPage(
                                        clinic: clinic,
                                        isDoctor: isDoctor,
                                      )
                                    else
                                      _buildProfilePage(
                                        clinic: clinic,
                                        isDoctor: isDoctor,
                                        staffEmail: store.staffEmail ?? '',
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ),
  );

  String _headerTitle(bool isDoctor) {
    switch (_activeTab) {
      case _DashboardTab.dashboard:
        return isDoctor ? 'Doctor Dashboard' : 'Receptionist Dashboard';
      case _DashboardTab.myClinic:
        return 'My Clinic';
      case _DashboardTab.tokenQueue:
        return isDoctor ? 'Token Queue' : 'Manage Queue';
      case _DashboardTab.walkInEntry:
        return 'Walk-In Entry';
      case _DashboardTab.prescriptions:
        return 'Prescriptions';
      case _DashboardTab.profile:
        return 'Profile';
    }
  }

  Future<void> _showAddPrescriptionDialog(Clinic clinic, {Visit? visit}) async {
    final draft = await Navigator.of(context).push<_PrescriptionDraft>(
      MaterialPageRoute(
        builder: (_) => _PrescriptionComposerPage(clinic: clinic, visit: visit),
      ),
    );
    if (draft == null || !mounted) return;
    try {
      final record = await FirebaseBackend.instance.saveStructuredPrescription(
        clinicId: clinic.id,
        patientName: draft.patientName,
        patientPhone: draft.patientPhone,
        visitDate: visit?.calledAt ?? DateTime.now(),
        medicines: draft.medicines,
        notes: draft.notes,
        patientUid: visit?.patientUid,
      );
      if (!mounted) return;
      if (record['_patientArchiveSaved'] == false) {
        showMessage(
          context,
          'Saved to the clinic. Patient account copy could not be saved.',
        );
      }
      try {
        final pdfBytes = await PrescriptionPdf.build(record);
        if (pdfBytes.length < 5 ||
            String.fromCharCodes(pdfBytes.take(5)) != '%PDF-') {
          throw StateError('Generated bytes are not a valid PDF file.');
        }
        if (!mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                _StaffPrescriptionPdfPage(record: record, pdfBytes: pdfBytes),
          ),
        );
      } catch (error) {
        if (mounted)
          showMessage(
            context,
            'Prescription saved, but PDF generation failed: $error',
          );
      }
    } catch (error) {
      if (mounted) showMessage(context, 'Could not save prescription: $error');
    }
  }

  Future<void> _sharePrescriptionPdf(Map<String, dynamic> record) async {
    try {
      await Printing.sharePdf(
        bytes: await PrescriptionPdf.build(record),
        filename: PrescriptionPdf.filename(record),
      );
    } catch (error) {
      if (mounted)
        showMessage(context, 'Could not share prescription PDF: $error');
    }
  }

  Widget _buildPrescriptionPage({
    required Clinic clinic,
    required bool isDoctor,
  }) {
    if (!isDoctor) {
      return _PortalSurfaceCard(
        child: const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Prescription access is available to the doctor only.'),
        ),
      );
    }
    return _PortalSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: PageTitle('Prescriptions')),
                FilledButton.icon(
                  onPressed: () => _showAddPrescriptionDialog(clinic),
                  icon: const Icon(Icons.add),
                  label: const Text('Add prescription'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Save a patient name with the prescribed medicines and dosage instructions.',
              style: TextStyle(color: AppColors.bodyText),
            ),
            const SizedBox(height: 18),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: FirebaseBackend.instance.watchPrescriptions(clinic.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    'Could not load prescriptions: ${snapshot.error}',
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(18),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final records = snapshot.data!;
                if (records.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text('No prescriptions have been added yet.'),
                  );
                }
                return Column(
                  children: records.map((record) {
                    final timestamp = record['createdAt'];
                    final date = timestamp is Timestamp
                        ? timestamp.toDate()
                        : null;
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline,
                                color: AppColors.secondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${record['patientName'] ?? 'Patient'}',
                                  style: const TextStyle(
                                    color: AppColors.darkNavy,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (date != null)
                                Text(
                                  '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                                  style: const TextStyle(
                                    color: AppColors.bodyText,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if ((record['patientPhone'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Mobile: ${record['patientPhone']}',
                              style: const TextStyle(color: AppColors.bodyText),
                            ),
                          ],
                          const SizedBox(height: 8),
                          SelectableText('${record['prescriptionText'] ?? ''}'),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _sharePrescriptionPdf(record),
                                icon: const Icon(Icons.picture_as_pdf_outlined),
                                label: const Text('Share PDF'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorDashboardHome({
    required Clinic clinic,
    required List<Visit> visits,
    required List<Visit> waitingVisits,
    required List<Visit> calledVisits,
    required List<Visit> completedVisits,
  }) {
    final activeVisit = calledVisits.isNotEmpty
        ? calledVisits.first
        : (waitingVisits.isNotEmpty ? waitingVisits.first : null);
    final canCallNext =
        clinic.queueEnabled &&
        clinic.isWithinConsultationHours &&
        calledVisits.isEmpty &&
        waitingVisits.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DoctorHeroWelcomeBanner(clinic: clinic),
        const SizedBox(height: 18),
        _buildDoctorKpiGrid(
          totalTokens: visits.length,
          inQueueCount: waitingVisits.length,
          completedCount: completedVisits.length,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 740;
            final currentQueueCard = _PortalSurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Current Queue',
                        style: TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _activeTab = _DashboardTab.tokenQueue,
                        ),
                        child: const Text('View Live Queue'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (activeVisit == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'No patients currently waiting or in consultation.',
                        style: TextStyle(color: AppColors.bodyText),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Token #${activeVisit.token}',
                                  style: const TextStyle(
                                    color: AppColors.darkNavy,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Patient: ${activeVisit.patientName}',
                                  style: const TextStyle(
                                    color: AppColors.bodyText,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _StatusPill(
                                label: _staffStatusLabel(activeVisit.status),
                                color: _staffStatusColor(activeVisit.status),
                              ),
                              const SizedBox(height: 10),
                              FilledButton(
                                onPressed: canCallNext
                                    ? () => callNext(clinic.id)
                                    : null,
                                child: const Text('Call Next'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );

            final clinicTimingCard = _PortalSurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Clinic Timing',
                        style: TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      _StatusPill(
                        label: clinic.queueEnabled ? 'Active' : 'Paused',
                        color: clinic.queueEnabled
                            ? AppColors.success
                            : AppColors.waiting,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _TimingRow(label: 'Morning', value: clinic.morningTimings),
                  const SizedBox(height: 8),
                  _TimingRow(label: 'Evening', value: clinic.eveningTimings),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          clinic.queueEnabled
                              ? 'Queue accepting tokens'
                              : 'Queue paused',
                          style: const TextStyle(
                            color: AppColors.darkNavy,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Switch(
                        value: clinic.queueEnabled,
                        activeThumbColor: AppColors.primary,
                        onChanged: (val) {
                          clinic.queueEnabled = val;
                          store.persistClinicSettings(clinic);
                          store.notifyChanged();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );

            if (twoColumns) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: currentQueueCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: clinicTimingCard),
                ],
              );
            }
            return Column(
              children: [
                currentQueueCard,
                const SizedBox(height: 16),
                clinicTimingCard,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildDoctorKpiGrid({
    required int totalTokens,
    required int inQueueCount,
    required int completedCount,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 740
          ? 3
          : constraints.maxWidth >= 440
          ? 2
          : 1;
      const spacing = 12.0;
      final cardWidth =
          (constraints.maxWidth - (spacing * (columns - 1))) / columns;

      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          _DashboardKpiCard(
            width: cardWidth,
            label: "Today's Tokens",
            value: '$totalTokens',
            icon: Icons.people_outline,
            color: AppColors.secondary,
          ),
          _DashboardKpiCard(
            width: cardWidth,
            label: 'In Queue',
            value: '$inQueueCount',
            icon: Icons.hourglass_bottom_rounded,
            color: AppColors.primary,
          ),
          _DashboardKpiCard(
            width: cardWidth,
            label: 'Completed',
            value: '$completedCount',
            icon: Icons.check_circle_outline,
            color: AppColors.success,
          ),
        ],
      );
    },
  );

  Widget _buildReceptionistDashboardHome({
    required Clinic clinic,
    required List<Visit> visits,
    required List<Visit> waitingVisits,
    required List<Visit> calledVisits,
    required int nextAvailableToken,
  }) {
    final previewVisits = [...calledVisits, ...waitingVisits].take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PortalSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Assigned Clinic',
                    style: TextStyle(
                      color: AppColors.bodyText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    clinic.clinicName,
                    style: const TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _StatusPill(
                    label: clinic.queueEnabled
                        ? 'Queue Active'
                        : 'Queue Paused',
                    color: clinic.queueEnabled
                        ? AppColors.success
                        : AppColors.waiting,
                  ),
                  FilledButton.icon(
                    onPressed: () =>
                        setState(() => _activeTab = _DashboardTab.walkInEntry),
                    icon: const Icon(Icons.person_add_alt_1, size: 17),
                    label: Text('Walk-In Entry (#$nextAvailableToken)'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 740;
            final overviewCard = _PortalSurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Clinic Overview',
                    style: TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: clinic.clinicPhoto.isNotEmpty
                            ? SizedBox(
                                width: 110,
                                height: 92,
                                child: NetworkPhoto(
                                  url: clinic.clinicPhoto,
                                  height: 92,
                                ),
                              )
                            : Container(
                                width: 110,
                                height: 92,
                                decoration: BoxDecoration(
                                  color: AppColors.lavender.withValues(
                                    alpha: 0.45,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.local_hospital_rounded,
                                  color: AppColors.primary,
                                  size: 38,
                                ),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              clinic.doctorName,
                              style: const TextStyle(
                                color: AppColors.darkNavy,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              clinic.speciality,
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 15,
                                  color: AppColors.bodyText,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    clinic.address,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.phone_outlined,
                                  size: 15,
                                  color: AppColors.bodyText,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  clinic.phone,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

            final todaysQueueCard = _PortalSurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Today's Queue",
                        style: TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _activeTab = _DashboardTab.tokenQueue,
                        ),
                        child: Text('Manage (${visits.length})'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (previewVisits.isEmpty)
                    const _StaffBanner(
                      text:
                          'No active tokens in queue yet. Walk-ins allotted from Walk-In Entry appear here.',
                    )
                  else
                    ...previewVisits.map(
                      (v) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '#${v.token}',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                v.patientName,
                                style: const TextStyle(
                                  color: AppColors.darkNavy,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            _StatusPill(
                              label: _staffStatusLabel(v.status),
                              color: _staffStatusColor(v.status),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );

            if (twoColumns) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: overviewCard),
                  const SizedBox(width: 16),
                  Expanded(child: todaysQueueCard),
                ],
              );
            }
            return Column(
              children: [
                overviewCard,
                const SizedBox(height: 16),
                todaysQueueCard,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildLiveQueuePage({
    required Clinic clinic,
    required bool isDoctor,
    required List<Visit> allVisits,
    required List<Visit> waitingVisits,
    required List<Visit> calledVisits,
    required List<Visit> completedVisits,
    required List<Visit> skippedVisits,
  }) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = allVisits.where((v) {
      final matchesFilter = switch (_filter) {
        _QueueFilter.all => true,
        _QueueFilter.waiting => v.status == VisitStatus.waiting,
        _QueueFilter.called => v.status == VisitStatus.called,
        _QueueFilter.completed => v.status == VisitStatus.completed,
        _QueueFilter.skipped => v.status == VisitStatus.skipped,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return v.patientName.toLowerCase().contains(query) ||
          v.token.toString().contains(query);
    }).toList();

    final canCallNext =
        clinic.queueEnabled &&
        clinic.isWithinConsultationHours &&
        calledVisits.isEmpty &&
        waitingVisits.isNotEmpty;

    return _PortalSurfaceCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isDoctor ? 'Live Token Queue' : 'Manage Live Queue',
                    style: const TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isDoctor
                        ? 'Incoming online bookings and walk-in tokens allotted by the receptionist.'
                        : 'Live incoming queue. Cancel a patient if they will not attend.',
                    style: const TextStyle(
                      color: AppColors.bodyText,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search token # or name',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        isDense: true,
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear, size: 17),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                  ),
                  if (isDoctor)
                    FilledButton.icon(
                      onPressed: canCallNext ? () => callNext(clinic.id) : null,
                      icon: const Icon(Icons.campaign_outlined, size: 18),
                      label: const Text('Call Next'),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _OnlinePaymentRequestsPanel(clinicId: clinic.id),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterChipButton(
                label: 'All (${allVisits.length})',
                selected: _filter == _QueueFilter.all,
                onTap: () => setState(() => _filter = _QueueFilter.all),
              ),
              _FilterChipButton(
                label: 'Waiting (${waitingVisits.length})',
                selected: _filter == _QueueFilter.waiting,
                onTap: () => setState(() => _filter = _QueueFilter.waiting),
              ),
              _FilterChipButton(
                label: 'In Consultation (${calledVisits.length})',
                selected: _filter == _QueueFilter.called,
                onTap: () => setState(() => _filter = _QueueFilter.called),
              ),
              _FilterChipButton(
                label: 'Completed (${completedVisits.length})',
                selected: _filter == _QueueFilter.completed,
                onTap: () => setState(() => _filter = _QueueFilter.completed),
              ),
              _FilterChipButton(
                label: 'Cancelled (${skippedVisits.length})',
                selected: _filter == _QueueFilter.skipped,
                onTap: () => setState(() => _filter = _QueueFilter.skipped),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            _StaffBanner(
              text: allVisits.isEmpty
                  ? 'No incoming tokens yet. Patient portal bookings and receptionist walk-ins will appear here.'
                  : 'No tokens match the selected filter.',
            )
          else
            Column(
              children: filtered
                  .map(
                    (visit) => StaffVisitCard(
                      visit: visit,
                      isDoctor: isDoctor,
                      clinic: clinic,
                      onPrescribe:
                          isDoctor && visit.status == VisitStatus.called
                          ? () =>
                                _showAddPrescriptionDialog(clinic, visit: visit)
                          : null,
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildWalkInDeskPage({
    required Clinic clinic,
    required bool isDoctor,
    required List<Visit> visits,
    required List<Visit> calledVisits,
    required List<Visit> waitingVisits,
    required int nextAvailableToken,
  }) {
    final walkIns = visits.where((v) => !v.registeredPatient).toList();
    final nowServing = calledVisits.isNotEmpty
        ? '#${calledVisits.first.token}'
        : 'None';
    final nextOnline = waitingVisits
        .where((v) => v.registeredPatient)
        .map((v) => '#${v.token}')
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PortalSurfaceCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Walk-In Token Desk',
                style: TextStyle(
                  color: AppColors.darkNavy,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Allot a sequential token number to a walk-in patient. Every token allotted here is added immediately to the Live Queue.',
                style: TextStyle(color: AppColors.bodyText, fontSize: 13.5),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _StatusPill(
                    icon: Icons.spatial_audio_off_outlined,
                    label: 'Now Serving: $nowServing',
                    color: AppColors.consultation,
                  ),
                  _StatusPill(
                    icon: Icons.phone_android_outlined,
                    label: 'Upcoming Online: ${nextOnline ?? 'None waiting'}',
                    color: AppColors.waiting,
                  ),
                  _StatusPill(
                    icon: Icons.confirmation_number_outlined,
                    label: 'Walk-In Allots: #$nextAvailableToken',
                    color: AppColors.primary,
                  ),
                  _StatusPill(
                    icon: Icons.public_outlined,
                    label: 'Next Online Booking: #${nextAvailableToken + 1}',
                    color: AppColors.information,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 560;
                  final input = Column(
                    children: [
                      TextField(
                        controller: _walkInNameController,
                        decoration: const InputDecoration(
                          labelText: 'Walk-in patient full name',
                          prefixIcon: Icon(Icons.person_add_alt_1_outlined),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _walkInPhoneController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _allotWalkIn(clinic.id),
                        decoration: const InputDecoration(
                          labelText: 'Patient mobile number',
                          hintText: '10-digit number for prescription link',
                          prefixIcon: Icon(Icons.phone_android_outlined),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: () => _allotWalkIn(clinic.id),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text('Allot Token #$nextAvailableToken'),
                  );

                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [input, const SizedBox(height: 10), button],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: input),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _PortalSurfaceCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Walk-In Entries Today (${walkIns.length})',
                    style: const TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _activeTab = _DashboardTab.tokenQueue),
                    child: const Text('Open Manage Queue'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (walkIns.isEmpty)
                const _StaffBanner(
                  text:
                      'No walk-in tokens allotted yet. Enter a patient name above to add them to the live queue.',
                )
              else
                ...walkIns.map(
                  (visit) => StaffVisitCard(
                    visit: visit,
                    isDoctor: isDoctor,
                    clinic: clinic,
                    onPrescribe: isDoctor && visit.status == VisitStatus.called
                        ? () => _showAddPrescriptionDialog(clinic, visit: visit)
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editAverageDuration(
    BuildContext context,
    Clinic clinic,
    DemoStore store,
  ) async {
    final controller = TextEditingController(text: '${clinic.averageMinutes}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Average consultation time'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minutes per patient'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final minutes = int.tryParse(controller.text.trim());
    controller.dispose();
    if (saved != true || minutes == null || minutes < 1 || minutes > 240) {
      return;
    }
    clinic.averageMinutes = minutes;
    store.persistClinicSettings(clinic);
    store.notifyChanged();
  }

  Future<void> _editConsultationTimings(
    BuildContext context,
    Clinic clinic,
    DemoStore store,
  ) async {
    String periodOf(String value, String fallback) {
      final explicit = RegExp(
        r'\b(AM|PM)\b',
        caseSensitive: false,
      ).firstMatch(value)?.group(1);
      if (explicit != null) return explicit.toUpperCase();
      final minutes = parseClock(value);
      return minutes == null
          ? fallback
          : minutes < 12 * 60
          ? 'AM'
          : 'PM';
    }

    String timeOf(String value) {
      final cleaned = value
          .replaceFirst(RegExp(r'\s*(AM|PM)\s*$', caseSensitive: false), '')
          .trim();
      // Normalise legacy 24-hour values accidentally stored with AM/PM.
      final minutes = parseClock(value) ?? parseClock(cleaned);
      if (minutes == null) return cleaned;
      final rawHour = (minutes ~/ 60) % 12;
      final hour = rawHour == 0 ? 12 : rawHour;
      return '$hour:${(minutes % 60).toString().padLeft(2, '0')}';
    }

    final morningStart = TextEditingController(
      text: timeOf(clinic.morningStart),
    );
    final morningEnd = TextEditingController(text: timeOf(clinic.morningEnd));
    final eveningStart = TextEditingController(
      text: timeOf(clinic.eveningStart),
    );
    final eveningEnd = TextEditingController(text: timeOf(clinic.eveningEnd));
    var morningStartPeriod = periodOf(clinic.morningStart, 'AM');
    var morningEndPeriod = periodOf(clinic.morningEnd, 'PM');
    var eveningStartPeriod = periodOf(clinic.eveningStart, 'PM');
    var eveningEndPeriod = periodOf(clinic.eveningEnd, 'PM');
    String? validateEditTime(String? value, String period) =>
        parseClock('${value?.trim() ?? ''} $period') == null
        ? 'Enter a valid time'
        : null;
    var morningClosed = clinic.weeklySchedule.values.every(
      (s) => s.morningStart == null,
    );
    var eveningClosed = clinic.weeklySchedule.values.every(
      (s) => s.eveningStart == null,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Edit consultation timings'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Morning session closed'),
                  value: morningClosed,
                  onChanged: (v) => setDialogState(() => morningClosed = v),
                ),
                if (!morningClosed)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 190,
                        child: _TimeInputField(
                          controller: morningStart,
                          label: 'Morning start',
                          period: morningStartPeriod,
                          onPeriodChanged: (value) =>
                              setDialogState(() => morningStartPeriod = value),
                          validator: (value) =>
                              validateEditTime(value, morningStartPeriod),
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: _TimeInputField(
                          controller: morningEnd,
                          label: 'Morning end',
                          period: morningEndPeriod,
                          onPeriodChanged: (value) =>
                              setDialogState(() => morningEndPeriod = value),
                          validator: (value) =>
                              validateEditTime(value, morningEndPeriod),
                        ),
                      ),
                    ],
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Evening session closed'),
                  value: eveningClosed,
                  onChanged: (v) => setDialogState(() => eveningClosed = v),
                ),
                if (!eveningClosed)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 190,
                        child: _TimeInputField(
                          controller: eveningStart,
                          label: 'Evening start',
                          period: eveningStartPeriod,
                          onPeriodChanged: (value) =>
                              setDialogState(() => eveningStartPeriod = value),
                          validator: (value) =>
                              validateEditTime(value, eveningStartPeriod),
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: _TimeInputField(
                          controller: eveningEnd,
                          label: 'Evening end',
                          period: eveningEndPeriod,
                          onPeriodChanged: (value) =>
                              setDialogState(() => eveningEndPeriod = value),
                          validator: (value) =>
                              validateEditTime(value, eveningEndPeriod),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && context.mounted) {
      final ms = parseClock('${morningStart.text.trim()} $morningStartPeriod'),
          me = parseClock('${morningEnd.text.trim()} $morningEndPeriod');
      final es = parseClock('${eveningStart.text.trim()} $eveningStartPeriod'),
          ee = parseClock('${eveningEnd.text.trim()} $eveningEndPeriod');
      if ((!morningClosed && (ms == null || me == null || me <= ms)) ||
          (!eveningClosed && (es == null || ee == null || ee == es))) {
        showMessage(
          context,
          'Enter valid times and make each session start and end different.',
        );
      } else {
        if (!morningClosed) {
          clinic.morningStart =
              '${morningStart.text.trim()} $morningStartPeriod';
          clinic.morningEnd = '${morningEnd.text.trim()} $morningEndPeriod';
        }
        if (!eveningClosed) {
          clinic.eveningStart =
              '${eveningStart.text.trim()} $eveningStartPeriod';
          clinic.eveningEnd = '${eveningEnd.text.trim()} $eveningEndPeriod';
        }
        clinic.weeklySchedule
          ..clear()
          ..addAll({
            for (var day = 1; day <= 7; day++)
              day: ClinicDaySchedule(
                morningStart: morningClosed ? null : clinic.morningStart,
                morningEnd: morningClosed ? null : clinic.morningEnd,
                eveningStart: eveningClosed ? null : clinic.eveningStart,
                eveningEnd: eveningClosed ? null : clinic.eveningEnd,
              ),
          });
        store.persistClinicSettings(clinic);
        store.notifyChanged();
      }
    }
    morningStart.dispose();
    morningEnd.dispose();
    eveningStart.dispose();
    eveningEnd.dispose();
  }

  Widget _buildMyClinicPage({
    required BuildContext context,
    required Clinic clinic,
    required List<Visit> visits,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _PortalSurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _DoctorProfileAvatar(clinic: clinic, radius: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clinic.clinicName,
                        style: const TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${clinic.doctorName} • ${clinic.speciality}',
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => showClinicProfile(context, clinic),
                  icon: const Icon(Icons.storefront_outlined, size: 17),
                  label: const Text('Clinic Preview'),
                ),
              ],
            ),
            const Divider(height: 26),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _DetailItem(label: 'Address', value: clinic.address),
                _DetailItem(label: 'Contact Number', value: clinic.phone),
                if (clinic.registrationNumber.trim().isNotEmpty)
                  _DetailItem(
                    label: 'Medical registration number',
                    value: clinic.registrationNumber,
                  ),
                _DetailItem(label: 'Email', value: clinic.email),
                _DetailItem(label: 'Timings', value: clinic.timings),
                _DetailItem(
                  label: 'Average consultation',
                  value: '${clinic.averageMinutes} min per patient',
                ),
                _DetailItem(
                  label: 'Estimated fees',
                  value:
                      clinic.minimumEstimatedFee > 0 ||
                          clinic.maximumEstimatedFee > 0
                      ? '₹${clinic.minimumEstimatedFee} – ₹${clinic.maximumEstimatedFee}'
                      : 'Not set',
                ),
                _DetailItem(
                  label: 'Total Visits Today',
                  value: '${visits.length}',
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _PortalSurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Receptionist Link & Queue Control',
              style: TextStyle(
                color: AppColors.darkNavy,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.lavender.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.secondary),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Receptionist Invitation Code',
                          style: TextStyle(
                            color: AppColors.darkNavy,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          clinic.inviteCode,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: clinic.inviteCode));
                      showMessage(
                        context,
                        'Invitation code copied: ${clinic.inviteCode}',
                      );
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy Code'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      _editConsultationTimings(context, clinic, store),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Edit consultation timings'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _editAverageDuration(context, clinic, store),
                  icon: const Icon(Icons.timer_outlined),
                  label: Text('Average: ${clinic.averageMinutes} min'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.primary,
              title: const Text(
                'Clinic queue is active',
                style: TextStyle(
                  color: AppColors.darkNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                clinic.isWithinConsultationHours
                    ? 'Current time is within listed consultation hours.'
                    : 'Current time is outside listed consultation hours.',
              ),
              value: clinic.queueEnabled,
              onChanged: (val) {
                clinic.queueEnabled = val;
                store.persistClinicSettings(clinic);
                store.notifyChanged();
              },
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _editStaffProfile(
    Clinic clinic, {
    required bool isDoctor,
  }) async {
    final profile = await FirebaseBackend.instance.loadUserProfile();
    final name = TextEditingController(
      text:
          '${profile?['name'] ?? FirebaseBackend.instance.currentUser?.displayName ?? ''}',
    );
    final phone = TextEditingController(
      text: '${profile?['phone'] ?? (isDoctor ? clinic.phone : '')}',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 10,
                decoration: const InputDecoration(labelText: 'Mobile number'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      final normalizedName = name.text.trim();
      final normalizedPhone = phone.text.trim();
      if (normalizedName.isEmpty || normalizedPhone.length != 10) {
        showMessage(
          context,
          'Enter a name and a valid 10-digit mobile number.',
        );
      } else {
        try {
          await FirebaseBackend.instance.updateStaffProfile(
            clinicId: clinic.id,
            name: normalizedName,
            phone: normalizedPhone,
            isDoctor: isDoctor,
          );
          if (isDoctor) {
            clinic.doctorName = normalizedName;
            clinic.phone = normalizedPhone;
          }
          setState(() {
            _staffProfileName = normalizedName;
            _staffProfilePhone = normalizedPhone;
          });
          store.notifyChanged();
          if (mounted) showMessage(context, 'Profile updated.');
        } catch (error) {
          if (mounted) showMessage(context, 'Could not update profile: $error');
        }
      }
    }
    name.dispose();
    phone.dispose();
  }

  Widget _buildProfilePage({
    required Clinic clinic,
    required bool isDoctor,
    required String staffEmail,
  }) => _PortalSurfaceCard(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _DoctorProfileAvatar(clinic: clinic, radius: 34),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isDoctor
                        ? clinic.doctorName
                        : (_staffProfileName?.isNotEmpty == true
                              ? _staffProfileName!
                              : 'Clinic Receptionist'),
                    style: const TextStyle(
                      color: AppColors.darkNavy,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isDoctor
                        ? '${clinic.speciality} • ${clinic.clinicName}'
                        : 'Linked to ${clinic.clinicName} (${clinic.doctorName})',
                    style: const TextStyle(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => _editStaffProfile(clinic, isDoctor: isDoctor),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit profile'),
        ),
        const Divider(height: 28),
        Wrap(
          spacing: 24,
          runSpacing: 14,
          children: [
            _DetailItem(
              label: 'Account Email',
              value: staffEmail.isNotEmpty ? staffEmail : clinic.email,
            ),
            _DetailItem(
              label: 'Role',
              value: isDoctor ? 'Doctor' : 'Receptionist',
            ),
            _DetailItem(label: 'Clinic', value: clinic.clinicName),
            if (isDoctor)
              _DetailItem(
                label: 'Medical registration number',
                value: clinic.registrationNumber.isEmpty
                    ? '—'
                    : clinic.registrationNumber,
              ),
            _DetailItem(
              label: 'Contact Number',
              value: isDoctor ? clinic.phone : (_staffProfilePhone ?? '—'),
            ),
            _DetailItem(label: 'Address', value: clinic.address),
          ],
        ),
      ],
    ),
  );
}

class _ExecutiveSidebar extends StatelessWidget {
  const _ExecutiveSidebar({
    required this.clinic,
    required this.isDoctor,
    required this.activeTab,
    required this.waitingCount,
    required this.onSelectTab,
    required this.onLogout,
  });

  final Clinic clinic;
  final bool isDoctor;
  final _DashboardTab activeTab;
  final int waitingCount;
  final ValueChanged<_DashboardTab> onSelectTab;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.darkNavy, AppColors.primary],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: _ClinicBrandMark(darkBackground: true),
          ),
          Divider(color: AppColors.lavender.withValues(alpha: 0.18), height: 1),
          const SizedBox(height: 12),
          _SidebarNavItem(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            selected: activeTab == _DashboardTab.dashboard,
            onTap: () => onSelectTab(_DashboardTab.dashboard),
          ),
          if (isDoctor)
            _SidebarNavItem(
              icon: Icons.local_hospital_outlined,
              label: 'My Clinic',
              selected: activeTab == _DashboardTab.myClinic,
              onTap: () => onSelectTab(_DashboardTab.myClinic),
            ),
          if (isDoctor)
            _SidebarNavItem(
              icon: Icons.description_outlined,
              label: 'Prescriptions',
              selected: activeTab == _DashboardTab.prescriptions,
              onTap: () => onSelectTab(_DashboardTab.prescriptions),
            ),
          _SidebarNavItem(
            icon: Icons.confirmation_number_outlined,
            label: isDoctor ? 'Token Queue' : 'Manage Queue',
            badge: waitingCount > 0 ? '$waitingCount' : null,
            selected: activeTab == _DashboardTab.tokenQueue,
            onTap: () => onSelectTab(_DashboardTab.tokenQueue),
          ),
          if (!isDoctor)
            _SidebarNavItem(
              icon: Icons.person_add_alt_1_outlined,
              label: 'Walk-In Entry',
              selected: activeTab == _DashboardTab.walkInEntry,
              onTap: () => onSelectTab(_DashboardTab.walkInEntry),
            ),
          _SidebarNavItem(
            icon: Icons.person_outline,
            label: 'Profile',
            selected: activeTab == _DashboardTab.profile,
            onTap: () => onSelectTab(_DashboardTab.profile),
          ),
          const Spacer(),
          Divider(color: AppColors.lavender.withValues(alpha: 0.18), height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: clinic.queueEnabled
                              ? AppColors.success
                              : AppColors.waiting,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          clinic.queueEnabled ? 'Queue Active' : 'Queue Paused',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _SidebarNavItem(
                  icon: Icons.logout,
                  label: 'Logout',
                  selected: false,
                  onTap: onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _TopWebsiteBar extends StatelessWidget {
  const _TopWebsiteBar({
    required this.title,
    required this.clinic,
    required this.isDoctor,
    required this.staffEmail,
    required this.hasAlert,
    required this.showBack,
    required this.onBack,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onBellPressed,
  });

  final String title;
  final Clinic clinic;
  final bool isDoctor;
  final String staffEmail;
  final bool hasAlert;
  final bool showBack;
  final VoidCallback onBack;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final VoidCallback onBellPressed;

  @override
  Widget build(BuildContext context) => Container(
    height: 66,
    padding: const EdgeInsets.symmetric(horizontal: 24),
    decoration: const BoxDecoration(
      color: AppColors.white,
      border: Border(bottom: BorderSide(color: AppColors.border)),
    ),
    child: Row(
      children: [
        if (showBack)
          IconButton(
            tooltip: 'Back to dashboard',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back, color: AppColors.darkNavy),
          ),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.darkNavy,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _DoctorProfileAvatar(clinic: clinic, radius: 18),
        const SizedBox(width: 10),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isDoctor ? clinic.doctorName : 'Reception Desk',
              style: const TextStyle(
                color: AppColors.darkNavy,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            Text(
              isDoctor
                  ? clinic.speciality
                  : (staffEmail.isNotEmpty ? staffEmail : 'Receptionist'),
              style: const TextStyle(color: AppColors.bodyText, fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(width: 14),
        IconButton(
          tooltip: 'Refresh data',
          onPressed: isRefreshing ? null : onRefresh,
          icon: isRefreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh, color: AppColors.darkNavy),
        ),
        _NotificationBellButton(hasAlert: hasAlert, onPressed: onBellPressed),
      ],
    ),
  );
}

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.hasAlert,
    required this.onPressed,
  });

  final bool hasAlert;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      IconButton(
        tooltip: 'Queue alerts',
        onPressed: onPressed,
        icon: const Icon(
          Icons.notifications_outlined,
          color: AppColors.darkNavy,
        ),
      ),
      if (hasAlert)
        Positioned(
          right: 10,
          top: 10,
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: AppColors.waiting,
              shape: BoxShape.circle,
            ),
          ),
        ),
    ],
  );
}

class _DoctorHeroWelcomeBanner extends StatelessWidget {
  const _DoctorHeroWelcomeBanner({required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.white, AppColors.lavender.withValues(alpha: 0.65)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: AppColors.darkNavy.withValues(alpha: 0.045),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    padding: const EdgeInsets.all(22),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome, ${clinic.doctorName}',
                style: const TextStyle(
                  color: AppColors.darkNavy,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Manage your clinic and patients efficiently.',
                style: TextStyle(color: AppColors.bodyText, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusPill(
                    icon: Icons.local_hospital_outlined,
                    label: clinic.clinicName,
                    color: AppColors.primary,
                  ),
                  _StatusPill(
                    label: clinic.isWithinConsultationHours
                        ? 'Within Consultation Hours'
                        : 'Outside Consultation Hours',
                    color: clinic.isWithinConsultationHours
                        ? AppColors.success
                        : AppColors.waiting,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: clinic.clinicPhoto.isNotEmpty
              ? SizedBox(
                  width: 170,
                  height: 105,
                  child: ClinicBannerPhoto(url: clinic.clinicPhoto),
                )
              : Container(
                  width: 150,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_hospital_rounded,
                        color: AppColors.primary,
                        size: 36,
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Clinic Ready',
                        style: TextStyle(
                          color: AppColors.darkNavy,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}

class _DashboardKpiCard extends StatelessWidget {
  const _DashboardKpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: _PortalSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.bodyText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.darkNavy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _TimingRow extends StatelessWidget {
  const _TimingRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        Icons.calendar_today_outlined,
        size: 15,
        color: AppColors.secondary,
      ),
      const SizedBox(width: 8),
      Text(
        '$label: ',
        style: const TextStyle(
          color: AppColors.darkNavy,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(color: AppColors.bodyText, fontSize: 13),
        ),
      ),
    ],
  );
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    child: Material(
      color: selected ? AppColors.secondary : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? AppColors.white : AppColors.lavender,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.white : AppColors.lavender,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary
            : AppColors.background.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? AppColors.white : AppColors.darkNavy,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.bodyText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.darkNavy,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _PrescriptionDraft {
  const _PrescriptionDraft({
    required this.patientName,
    required this.patientPhone,
    required this.medicines,
    required this.notes,
  });
  final String patientName;
  final String patientPhone;
  final List<Map<String, dynamic>> medicines;
  final String notes;
}

class _PrescriptionComposerPage extends StatefulWidget {
  const _PrescriptionComposerPage({required this.clinic, this.visit});
  final Clinic clinic;
  final Visit? visit;

  @override
  State<_PrescriptionComposerPage> createState() =>
      _PrescriptionComposerPageState();
}

class _PrescriptionComposerPageState extends State<_PrescriptionComposerPage> {
  late final TextEditingController _patientName;
  late final TextEditingController _patientPhone;
  late final TextEditingController _notes;
  final List<_PrescriptionMedicineRowState> _medicineRows = [
    _PrescriptionMedicineRowState(),
  ];
  List<String> _suggestions = [];
  List<MedicineCatalogEntry> _catalog = [];
  bool _loadingSuggestions = true;

  @override
  void initState() {
    super.initState();
    _patientName = TextEditingController(text: widget.visit?.patientName ?? '');
    _patientPhone = TextEditingController(
      text: widget.visit?.patientPhone ?? '',
    );
    _notes = TextEditingController();
    MedicineCatalog.load()
        .then((items) {
          if (mounted) setState(() => _catalog = items);
        })
        .catchError((_) {});
    FirebaseBackend.instance
        .loadMedicineSuggestions(widget.clinic.id)
        .then((items) {
          if (mounted)
            setState(() {
              _suggestions = items;
              _loadingSuggestions = false;
            });
        })
        .catchError((_) {
          if (mounted) setState(() => _loadingSuggestions = false);
        });
  }

  @override
  void dispose() {
    _patientName.dispose();
    _patientPhone.dispose();
    _notes.dispose();
    for (final row in _medicineRows) {
      row.dispose();
    }
    super.dispose();
  }

  List<Map<String, dynamic>> _collectMedicines() {
    final result = <Map<String, dynamic>>[];
    for (final row in _medicineRows) {
      final name = row.name.text.trim();
      final daysText = row.days.text.trim();
      final days = int.tryParse(daysText);
      final hasDose = row.morning || row.afternoon || row.evening;
      if (name.isEmpty && daysText.isEmpty && !hasDose) continue;
      if (name.isEmpty || days == null || days < 1 || !hasDose) {
        throw const FormatException(
          'For each medicine, enter its name, select dose times, and enter the number of days.',
        );
      }
      final dosage =
          '${row.morning ? 1 : 0}-${row.afternoon ? 1 : 0}-${row.evening ? 1 : 0}';
      result.add({
        'name': name,
        'dosage': dosage,
        'frequency': '',
        'duration': '$days days',
        'instructions': '',
        'days': '$days',
        'morning': row.morning,
        'afternoon': row.afternoon,
        'evening': row.evening,
      });
    }
    if (result.isEmpty)
      throw const FormatException('Enter at least one medicine.');
    return result;
  }

  void _submit() {
    if (_patientName.text.trim().isEmpty || _patientPhone.text.trim().isEmpty) {
      showMessage(context, 'Enter the patient name and mobile number.');
      return;
    }
    try {
      Navigator.pop(
        context,
        _PrescriptionDraft(
          patientName: _patientName.text.trim(),
          patientPhone: _patientPhone.text.trim(),
          medicines: _collectMedicines(),
          notes: _notes.text.trim(),
        ),
      );
    } on FormatException catch (error) {
      showMessage(context, error.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.visit == null
              ? 'New prescription'
              : 'Prescribe for ${widget.visit!.patientName}',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Patient details',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 14,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: 360,
                    child: TextField(
                      controller: _patientName,
                      readOnly: widget.visit != null,
                      decoration: const InputDecoration(
                        labelText: 'Patient name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 280,
                    child: TextField(
                      controller: _patientPhone,
                      readOnly:
                          widget.visit != null &&
                          widget.visit!.patientPhone.isNotEmpty,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Mobile number',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Medicines and dosage',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (_loadingSuggestions) const LinearProgressIndicator(),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: const {
                    0: FixedColumnWidth(360),
                    1: FixedColumnWidth(100),
                    2: FixedColumnWidth(100),
                    3: FixedColumnWidth(100),
                    4: FixedColumnWidth(120),
                  },
                  border: TableBorder(
                    horizontalInside: BorderSide(color: AppColors.border),
                  ),
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        color: AppColors.background,
                      ),
                      children: [
                        _prescriptionHeader('Medicine'),
                        _prescriptionHeader('Morning'),
                        _prescriptionHeader('Afternoon'),
                        _prescriptionHeader('Evening'),
                        _prescriptionHeader('Days'),
                      ],
                    ),
                    for (var index = 0; index < _medicineRows.length; index++)
                      _medicineTableRow(_medicineRows[index], index),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(
                    () => _medicineRows.add(_PrescriptionMedicineRowState()),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add another row'),
                ),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Notes / advice',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save prescription and generate PDF'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _prescriptionHeader(String text) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.darkNavy,
      ),
    ),
  );

  TableRow _medicineTableRow(_PrescriptionMedicineRowState row, int index) =>
      TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: row.name,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() => row.showSuggestions = true),
                  decoration: InputDecoration(
                    hintText: 'Medicine ${index + 1}',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: const Icon(Icons.search, size: 18),
                  ),
                ),
                if (row.showSuggestions && row.name.text.isNotEmpty)
                  _medicineSuggestions(row),
              ],
            ),
          ),
          _doseCheckbox(
            row.morning,
            (value) => setState(() => row.morning = value),
          ),
          _doseCheckbox(
            row.afternoon,
            (value) => setState(() => row.afternoon = value),
          ),
          _doseCheckbox(
            row.evening,
            (value) => setState(() => row.evening = value),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: row.days,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'Days',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
        ],
      );

  Widget _medicineSuggestions(_PrescriptionMedicineRowState row) {
    final specialty = MedicineCatalog.specialtyKey(
      widget.clinic.specialityCategory.isEmpty
          ? widget.clinic.speciality
          : widget.clinic.specialityCategory,
    );
    final suggestions = MedicineCatalog.suggestions(
      query: row.name.text,
      specialty: specialty,
      catalog: _catalog,
      doctorHistory: _suggestions,
    );
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 220),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: suggestions.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(10),
              child: Text('No matching medicines in this clinic catalog.'),
            )
          : ListView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: suggestions.length,
              itemBuilder: (context, suggestionIndex) {
                final name = suggestions[suggestionIndex];
                return InkWell(
                  onTap: () => setState(() {
                    row.name.text = name;
                    row.showSuggestions = false;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: Text(name),
                  ),
                );
              },
            ),
    );
  }

  Widget _doseCheckbox(bool value, ValueChanged<bool> onChanged) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Center(
      child: Checkbox(
        value: value,
        onChanged: (next) => onChanged(next ?? false),
      ),
    ),
  );
}

class _PrescriptionMedicineRowState {
  final name = TextEditingController();
  final days = TextEditingController();
  bool showSuggestions = false;
  bool morning = false;
  bool afternoon = false;
  bool evening = false;

  void dispose() {
    name.dispose();
    days.dispose();
  }
}

class _StaffPrescriptionPdfPage extends StatelessWidget {
  const _StaffPrescriptionPdfPage({
    required this.record,
    required this.pdfBytes,
  });
  final Map<String, dynamic> record;
  final Uint8List pdfBytes;

  Future<void> _sendPdfToWhatsApp(BuildContext context) async {
    final patientUid = '${record['patientUid'] ?? ''}'.trim();
    final patientCopySaved = record['_patientArchiveSaved'] != false;
    final patientPhone = '${record['patientPhone'] ?? ''}'.trim();
    if (patientPhone.isEmpty || (patientUid.isNotEmpty && !patientCopySaved)) {
      showMessage(
        context,
        patientPhone.isEmpty
            ? 'A patient mobile number is not linked to this prescription. Save the PDF and share it manually.'
            : 'The patient copy is not available yet. Ask the patient to sign in to their account, then retry after the prescription is saved there.',
      );
      return;
    }
    late final Uri whatsappUri;
    try {
      final rawPhone = '${record['patientPhone'] ?? ''}';
      var phone = rawPhone.replaceAll(RegExp(r'\D'), '');
      if (phone.length == 10) phone = '91$phone';
      if (phone.length < 10) {
        throw StateError('The patient mobile number is invalid.');
      }
      final prescriptionId = '${record['id'] ?? ''}'.trim();
      if (prescriptionId.isEmpty) {
        throw StateError(
          'This prescription has no saved record ID, so a private link cannot be created.',
        );
      }
      final appUrl = Uri.https('avishkar1.web.app', '/', {
        'clinic': '${record['clinicId'] ?? ''}',
        'prescription': prescriptionId,
      }).toString();
      final patientName = '${record['patientName'] ?? 'Patient'}'.trim();
      final clinicName = '${record['clinicName'] ?? 'the clinic'}'.trim();
      final message =
          'Hi $patientName, your prescription from $clinicName is ready.\n'
          'Open your prescription here:\n$appUrl\n'
          'Create or sign in to your Avishkar patient account and enter the same mobile number you gave the clinic to view and download it.';
      whatsappUri = Uri.https('wa.me', '/$phone', {'text': message});
    } catch (error) {
      showMessage(context, 'Could not prepare the WhatsApp message: $error');
      return;
    }
    var patientOptedIn = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Share prescription link on WhatsApp?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'A private link will open this prescription. The patient must create or sign in to a patient account and enter the same number given to the clinic before viewing it. No SMS code is used.',
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: patientOptedIn,
                onChanged: (value) =>
                    setDialogState(() => patientOptedIn = value ?? false),
                title: const Text(
                  'The patient agreed to receive clinic messages on WhatsApp.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            Link(
              uri: patientOptedIn ? whatsappUri : null,
              target: LinkTarget.blank,
              builder: (linkContext, followLink) => FilledButton.icon(
                onPressed: followLink == null
                    ? null
                    : () {
                        followLink();
                        Navigator.pop(dialogContext, true);
                      },
                icon: const Icon(Icons.send_outlined),
                label: const Text('Open WhatsApp'),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    showMessage(
      context,
      'WhatsApp opened in a new tab with the patient portal link. Review the message and tap Send.',
    );
  }

  Future<void> _share(BuildContext context) async {
    try {
      if (kIsWeb) {
        final downloaded = await browser_download.downloadPdf(
          pdfBytes,
          PrescriptionPdf.filename(record),
        );
        if (context.mounted) {
          showMessage(
            context,
            downloaded
                ? 'PDF downloaded. Open it from browser downloads to view or share it.'
                : 'The browser could not download this PDF.',
          );
        }
        return;
      }
      final shared = await Printing.sharePdf(
        bytes: pdfBytes,
        filename: PrescriptionPdf.filename(record),
      );
      if (context.mounted) {
        if (!shared) {
          showMessage(
            context,
            'PDF is ready. Use Print / Save PDF to save a copy.',
          );
        }
      }
    } catch (error) {
      if (context.mounted)
        showMessage(context, 'Could not share the PDF: $error');
    }
  }

  Future<void> _printOrSave(BuildContext context) async {
    try {
      if (kIsWeb) {
        final opened = browser_download.openPdf(pdfBytes);
        if (opened) {
          showMessage(
            context,
            'Prescription opened in a new tab. Use the PDF viewer’s print or save controls.',
          );
          return;
        }
        final downloaded = await browser_download.downloadPdf(
          pdfBytes,
          PrescriptionPdf.filename(record),
        );
        if (context.mounted) {
          showMessage(
            context,
            downloaded
                ? 'The browser blocked the PDF tab, so the prescription was downloaded. Open it to print or save.'
                : 'The browser could not open or download the PDF.',
          );
        }
        return;
      }
      await Printing.layoutPdf(
        name: PrescriptionPdf.filename(record),
        onLayout: (_) async => pdfBytes,
      );
    } catch (error) {
      if (context.mounted)
        showMessage(context, 'Could not open PDF save/print: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Prescription PDF'),
      actions: [
        IconButton(
          tooltip: 'Share prescription link on WhatsApp',
          icon: const Icon(Icons.send_to_mobile_outlined),
          onPressed: () => _sendPdfToWhatsApp(context),
        ),
        IconButton(
          tooltip: 'Print or save PDF',
          icon: const Icon(Icons.print_outlined),
          onPressed: () => _printOrSave(context),
        ),
        IconButton(
          tooltip: kIsWeb ? 'Download PDF' : 'Share PDF',
          icon: const Icon(Icons.share_outlined),
          onPressed: () => _share(context),
        ),
      ],
    ),
    body: ColoredBox(
      color: Colors.white,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: _PrescriptionDocumentPreview(record: record),
        ),
      ),
    ),
  );
}

class _PrescriptionDocumentPreview extends StatelessWidget {
  const _PrescriptionDocumentPreview({required this.record});

  final Map<String, dynamic> record;

  DateTime? get _visitDate {
    final value = record['visitDate'] ?? record['createdAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final medicines = PrescriptionPdf.medicinesFor(record);
    final visitDate = _visitDate;
    final dateText = visitDate == null
        ? 'Not recorded'
        : MaterialLocalizations.of(context).formatMediumDate(visitDate);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(color: Color(0x14000000), blurRadius: 14),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.darkNavy,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${record['clinicName'] ?? 'Clinic'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Dr. ${record['doctorName'] ?? ''}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      if ('${record['doctorRegistrationNumber'] ?? ''}'
                          .trim()
                          .isNotEmpty)
                        Text(
                          'Medical registration no. ${record['doctorRegistrationNumber']}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      if ('${record['clinicAddress'] ?? ''}'.trim().isNotEmpty)
                        Text(
                          '${record['clinicAddress']}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'PRESCRIPTION',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Table(
                  border: TableBorder.all(color: Colors.grey.shade400),
                  columnWidths: const {
                    0: FlexColumnWidth(1.3),
                    1: FlexColumnWidth(2.2),
                  },
                  children: [
                    _fallbackDetailRow(
                      'Patient name',
                      '${record['patientName'] ?? ''}',
                    ),
                    _fallbackDetailRow(
                      'Mobile number',
                      '${record['patientPhone'] ?? ''}',
                    ),
                    _fallbackDetailRow('Visit date', dateText),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Medicines and dose schedule',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    border: TableBorder.all(color: Colors.grey.shade300),
                    children: [
                      _fallbackMedicineRow(const [
                        'Medicine',
                        'Morning',
                        'Afternoon',
                        'Evening',
                        'Days',
                      ], header: true),
                      for (final medicine in medicines)
                        _fallbackMedicineRow([
                          medicine['name'] ?? '',
                          medicine['morning'] == 'true' ? '✓' : '',
                          medicine['afternoon'] == 'true' ? '✓' : '',
                          medicine['evening'] == 'true' ? '✓' : '',
                          medicine['days']!.isNotEmpty
                              ? medicine['days']!
                              : medicine['duration']!,
                        ]),
                    ],
                  ),
                ),
                if ('${record['notes'] ?? ''}'.trim().isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Notes / advice',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text('${record['notes']}'),
                ],
                const SizedBox(height: 36),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 170,
                    child: Column(
                      children: [
                        if (profilePhotoProvider(
                              '${record['doctorSignatureUrl'] ?? ''}',
                            )
                            case final signature?)
                          SizedBox(
                            height: 52,
                            child: Image(
                              image: signature,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        Divider(color: Colors.black54),
                        Text('Dr. ${record['doctorName'] ?? ''}'),
                        if ('${record['doctorRegistrationNumber'] ?? ''}'
                            .trim()
                            .isNotEmpty)
                          Text(
                            'Reg. no. ${record['doctorRegistrationNumber']}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.bodyText,
                            ),
                          ),
                        Text("Doctor's signature"),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This is the prescription document preview. Use Download PDF or Print / Save PDF in the top bar for the generated PDF file.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TableRow _fallbackDetailRow(String label, String value) => TableRow(
    children: [
      Padding(
        padding: const EdgeInsets.all(9),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      Padding(padding: const EdgeInsets.all(9), child: Text(value)),
    ],
  );

  TableRow _fallbackMedicineRow(List<String> values, {bool header = false}) =>
      TableRow(
        decoration: header
            ? const BoxDecoration(color: AppColors.background)
            : null,
        children: [
          for (final value in values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
              child: Text(
                value,
                style: TextStyle(
                  fontWeight: header ? FontWeight.bold : FontWeight.normal,
                  color: header ? AppColors.primary : Colors.black87,
                ),
              ),
            ),
        ],
      );
}

class _OnlinePaymentRequestsPanel extends StatelessWidget {
  const _OnlinePaymentRequestsPanel({required this.clinicId});

  final String clinicId;

  Future<void> _review(
    BuildContext context,
    String requestId, {
    required bool approve,
  }) async {
    try {
      if (approve) {
        final token = await FirebaseBackend.instance
            .approveOnlinePaymentRequest(
              clinicId: clinicId,
              requestId: requestId,
            );
        if (context.mounted)
          showMessage(
            context,
            'Payment verified and token #$token added to the queue.',
          );
      } else {
        await FirebaseBackend.instance.rejectOnlinePaymentRequest(
          clinicId: clinicId,
          requestId: requestId,
        );
        if (context.mounted) showMessage(context, 'Online request rejected.');
      }
    } catch (error) {
      if (context.mounted)
        showMessage(context, 'Could not review request: $error');
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<List<Map<String, dynamic>>>(
    stream: FirebaseBackend.instance.watchClinicOnlinePaymentRequests(clinicId),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _StaffBanner(
          text: 'Could not load online payment requests: ${snapshot.error}',
        );
      }
      final requests = snapshot.data ?? const <Map<String, dynamic>>[];
      if (requests.isEmpty) return const SizedBox.shrink();
      return _PortalSurfaceCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Online consultation payment checks',
              style: TextStyle(
                color: AppColors.darkNavy,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Compare each reference with the clinic’s UPI/bank transaction record before approving.',
              style: TextStyle(color: AppColors.bodyText, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            for (final request in requests) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${request['patientName']} • ₹${request['amount']}',
                      style: const TextStyle(
                        color: AppColors.darkNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Phone: ${request['patientPhone']}  |  UPI reference: ${request['paymentReference']}',
                      style: const TextStyle(
                        color: AppColors.bodyText,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _review(
                            context,
                            '${request['id']}',
                            approve: true,
                          ),
                          icon: const Icon(Icons.verified_outlined),
                          label: const Text('Verify payment & add to queue'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _review(
                            context,
                            '${request['id']}',
                            approve: false,
                          ),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class StaffVisitCard extends StatelessWidget {
  const StaffVisitCard({
    super.key,
    required this.visit,
    required this.isDoctor,
    required this.clinic,
    this.onPrescribe,
  });

  final Visit visit;
  final bool isDoctor;
  final Clinic clinic;
  final VoidCallback? onPrescribe;

  void _completeConsultation(DemoStore store) => store.completeVisit(visit);

  Future<void> _changeVisitStatus(
    BuildContext context,
    DemoStore store,
    VisitStatus nextStatus,
  ) async {
    final previousStatus = visit.status;
    visit.status = nextStatus;
    store.notifyChanged();
    try {
      await FirebaseBackend.instance.updateVisitStatus(
        clinicId: visit.clinicId,
        visitId: visit.id,
        status: nextStatus.name,
      );
    } catch (error) {
      visit.status = previousStatus;
      store.notifyChanged();
      if (context.mounted) {
        showMessage(context, 'Could not update this patient: $error');
      }
    }
  }

  void _showPatientHistory(BuildContext context, DemoStore store) {
    final history = store.patientHistoryForClinic(
      email: visit.patientEmail,
      clinicId: clinic.id,
    );
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${visit.patientName} • Visit history'),
        content: SizedBox(
          width: 520,
          child: history.isEmpty
              ? const Text('No completed visits are recorded for this patient.')
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final previousVisit = history[index];
                    final visitDate =
                        previousVisit.completedAt ?? previousVisit.createdAt;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Visited ${MaterialLocalizations.of(context).formatMediumDate(visitDate)} • Token #${previousVisit.token}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final statusColor = _staffStatusColor(visit.status);
    final statusText = _staffStatusLabel(visit.status);
    final queueVisits = store.visitsFor(clinic.id);
    final hasCurrentConsultation = queueVisits.any(
      (queuedVisit) => queuedVisit.status == VisitStatus.called,
    );
    final nextWaiting = queueVisits
        .where((queuedVisit) => queuedVisit.status == VisitStatus.waiting)
        .firstOrNull;
    final canCallThisVisit =
        !hasCurrentConsultation &&
        nextWaiting?.id == visit.id &&
        visit.status == VisitStatus.waiting;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: visit.status == VisitStatus.called
            ? AppColors.lavender.withValues(alpha: 0.22)
            : AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: visit.status == VisitStatus.called
              ? AppColors.secondary
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      '#${visit.token}',
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.patientName,
                        style: const TextStyle(
                          color: AppColors.darkNavy,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        visit.registeredPatient
                            ? 'Online portal booking'
                            : 'Walk-in patient • name-only record',
                        style: const TextStyle(
                          color: AppColors.bodyText,
                          fontSize: 12.5,
                        ),
                      ),
                      if (visit.consultationMode == 'online') ...[
                        const SizedBox(height: 5),
                        const _StatusPill(
                          icon: Icons.phone_in_talk_outlined,
                          label: 'Online consultation • payment verified',
                          color: AppColors.success,
                        ),
                        if (visit.patientPhone.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            'Online patient contact: ${visit.patientPhone}',
                            style: const TextStyle(
                              color: AppColors.bodyText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (visit.status == VisitStatus.waiting)
                    _StatusPill(
                      icon: Icons.schedule,
                      label: 'Est. ${store.estimatedWait(visit)} min',
                      color: AppColors.bodyText,
                    ),
                  _StatusPill(label: statusText, color: statusColor),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (visit.consultationMode == 'online' &&
                  visit.status == VisitStatus.called &&
                  visit.patientPhone.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri(scheme: 'tel', path: visit.patientPhone);
                    if (!await launchUrl(uri) && context.mounted) {
                      showMessage(
                        context,
                        'Could not open the device calling app. Call ${visit.patientPhone} manually.',
                      );
                    }
                  },
                  icon: const Icon(Icons.call_outlined, size: 16),
                  label: const Text('Call online patient'),
                ),
              if (visit.status == VisitStatus.waiting)
                OutlinedButton.icon(
                  onPressed: canCallThisVisit
                      ? () => store.callVisit(visit)
                      : null,
                  icon: const Icon(Icons.campaign_outlined, size: 16),
                  label: const Text('Call patient'),
                ),
              if (visit.status == VisitStatus.called)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: () => _completeConsultation(store),
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Mark consultation completed'),
                ),
              if (onPrescribe != null)
                OutlinedButton.icon(
                  onPressed: onPrescribe,
                  icon: const Icon(Icons.medication_outlined, size: 16),
                  label: const Text('Prescribe'),
                ),
              if (isDoctor && visit.patientEmail.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _showPatientHistory(context, store),
                  icon: const Icon(Icons.history, size: 16),
                  label: const Text('Patient history'),
                ),
              if (visit.status == VisitStatus.waiting ||
                  visit.status == VisitStatus.called)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cancelled,
                    side: BorderSide(
                      color: AppColors.cancelled.withValues(alpha: 0.45),
                    ),
                  ),
                  onPressed: () =>
                      _changeVisitStatus(context, store, VisitStatus.skipped),
                  icon: const Icon(Icons.person_off_outlined, size: 16),
                  label: const Text('Cancel patient'),
                ),
              if (visit.status == VisitStatus.skipped)
                OutlinedButton.icon(
                  onPressed: () =>
                      _changeVisitStatus(context, store, VisitStatus.waiting),
                  icon: const Icon(Icons.undo, size: 16),
                  label: const Text('Rejoin queue'),
                ),
              if (isDoctor && visit.status == VisitStatus.completed)
                const Text(
                  'Consultation completed.',
                  style: TextStyle(
                    color: AppColors.success,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
