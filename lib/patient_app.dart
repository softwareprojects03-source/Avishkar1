import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:printing/printing.dart';
import 'firebase_backend.dart';
import 'pdf_download.dart' as browser_download;
import 'prescription_pdf.dart';
import 'shared.dart';
import 'staff_website.dart' show WebsiteEntry;
import 'diagnostic_center.dart';

const Color _primary = Color(0xFF293A9B);
const Color _secondary = Color(0xFF4856C9);
const Color _background = Color(0xFFEEF0FF);
const Color _navy = Color(0xFF172554);
const Color _muted = Color(0xFF64748B);

String _authErrorMessage(FirebaseAuthException error) => switch (error.code) {
  'email-already-in-use' => 'An account with this email already exists.',
  'invalid-email' => 'Enter a valid email address.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Email or password is incorrect.',
  'weak-password' => 'Choose a stronger password (at least 6 characters).',
  'network-request-failed' => 'Check your internet connection and try again.',
  _ => error.message ?? 'Authentication failed. Please try again.',
};

class _MobileNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 10 ? digits.substring(0, 10) : digits;
    final formatted = limited.length > 5
        ? '${limited.substring(0, 5)} ${limited.substring(5)}'
        : limited;
    final selection = formatted.length;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: selection),
    );
  }
}

class PatientEntry extends StatelessWidget {
  const PatientEntry({super.key});

  @override
  Widget build(BuildContext context) => const PatientWelcome();
}

class PatientWelcome extends StatelessWidget {
  const PatientWelcome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 650;
                  final brand = Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(compact ? 24 : 34),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF334BB5),
                          _primary,
                          Color(0xFF172B78),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withValues(alpha: .18),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          'SWASTHNIK',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: compact ? 24 : 32,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Your Health, Our Priority',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ],
                    ),
                  );
                  final access = Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(compact ? 24 : 36),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0xFFC9D0FF)),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withValues(alpha: .08),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Patient Access',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Choose an option to continue.',
                          style: TextStyle(color: _muted, fontSize: 15),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          height: 66,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(17),
                              ),
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PatientLoginPage(),
                              ),
                            ),
                            icon: const Icon(Icons.login_rounded),
                            label: const Text(
                              'Login',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 66,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primary,
                              side: const BorderSide(
                                color: Color(0xFF4856C9),
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(17),
                              ),
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PatientSignupPage(),
                              ),
                            ),
                            icon: const Icon(Icons.person_add_alt_1_rounded),
                            label: const Text(
                              'Create a New Account',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (compact) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: 205, child: brand),
                        const SizedBox(height: 14),
                        access,
                      ],
                    );
                  }
                  return SizedBox(
                    height: 510,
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
    );
  }
}

class PatientLoginPage extends StatefulWidget {
  const PatientLoginPage({super.key, this.clinicId, this.prescriptionId});

  final String? clinicId;
  final String? prescriptionId;

  @override
  State<PatientLoginPage> createState() => _PatientLoginPageState();
}

class _PatientLoginPageState extends State<PatientLoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool obscurePassword = true;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      showMessage(context, 'Enter your email address and password.');
      return;
    }
    try {
      await FirebaseBackend.instance.signIn(
        email: email.text.trim(),
        password: password.text,
      );
      final profile = await FirebaseBackend.instance.loadUserProfile();
      if (profile == null || profile['accountType'] != 'patient') {
        await FirebaseBackend.instance.signOut();
        showMessage(context, 'This account is not registered as a patient.');
        return;
      }

      final store = DemoStore.instance;
      store.patientName = '${profile['name'] ?? ''}';
      store.patientEmail = FirebaseBackend.instance.currentUser?.email;
      store.patientPhone = '${profile['phone'] ?? ''}';
      await store.loadFirebaseClinics();
      store.notifyChanged();

      final dashboard = MaterialPageRoute<void>(
        builder: (_) => widget.prescriptionId == null || widget.clinicId == null
            ? const PatientDashboard()
            : PatientPrescriptionLinkPage(
                clinicId: widget.clinicId!,
                prescriptionId: widget.prescriptionId!,
              ),
      );
      if (kIsWeb) {
        Navigator.pushReplacement(context, dashboard);
      } else {
        Navigator.pushAndRemoveUntil(context, dashboard, (_) => false);
      }
    } on FirebaseAuthException catch (error) {
      showMessage(context, _authErrorMessage(error));
    } catch (error) {
      showMessage(context, 'Could not sign in: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Log in to manage your clinic visits and tokens.',
      children: [
        LabeledField(
          controller: email,
          label: 'Email address',
          type: TextInputType.emailAddress,
        ),
        TextFormField(
          controller: password,
          obscureText: obscurePassword,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: InputDecoration(
            labelText: 'Password',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => obscurePassword = !obscurePassword),
              icon: Icon(
                obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: login,
            child: const Text('Login and continue'),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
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
                await FirebaseBackend.instance.sendPasswordReset(address);
                if (context.mounted) {
                  showMessage(
                    context,
                    'Password reset link sent to your email.',
                  );
                }
              } on FirebaseAuthException catch (error) {
                if (context.mounted)
                  showMessage(context, _authErrorMessage(error));
              }
            },
            child: const Text('Forgot password?'),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final credential = await FirebaseBackend.instance
                  .signInWithGoogle();
              final backend = FirebaseBackend.instance;
              var profile = await backend.loadUserProfile();
              if (profile == null) {
                await backend.savePatientProfile(
                  name: credential.user?.displayName ?? 'Patient',
                  phone: '',
                );
                profile = await backend.loadUserProfile();
              }
              if (profile?['accountType'] != 'patient') {
                await backend.signOut();
                if (context.mounted)
                  showMessage(
                    context,
                    'This account is not registered as a patient.',
                  );
                return;
              }
              final store = DemoStore.instance;
              store.patientName = '${profile?['name'] ?? 'Patient'}';
              store.patientEmail = backend.currentUser?.email;
              store.patientPhone = '${profile?['phone'] ?? ''}';
              await store.loadFirebaseClinics();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      widget.prescriptionId == null || widget.clinicId == null
                      ? const PatientDashboard()
                      : PatientPrescriptionLinkPage(
                          clinicId: widget.clinicId!,
                          prescriptionId: widget.prescriptionId!,
                        ),
                ),
                (_) => false,
              );
            } on FirebaseAuthException catch (error) {
              if (context.mounted)
                showMessage(context, _authErrorMessage(error));
            } catch (error) {
              if (context.mounted)
                showMessage(context, 'Google sign-in failed: $error');
            }
          },
          icon: const Icon(Icons.g_mobiledata, size: 24),
          label: const Text('Continue with Google'),
        ),
        Center(
          child: TextButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const PatientSignupPage()),
            ),
            child: const Text('New patient? Create an account'),
          ),
        ),
      ],
    );
  }
}

class PatientSignupPage extends StatefulWidget {
  const PatientSignupPage({super.key});

  @override
  State<PatientSignupPage> createState() => _PatientSignupPageState();
}

class _PatientSignupPageState extends State<PatientSignupPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool _googleSelected = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    confirmPassword.dispose();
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
      });
    } on FirebaseAuthException catch (error) {
      if (mounted) showMessage(context, _authErrorMessage(error));
    } catch (error) {
      if (mounted)
        showMessage(context, 'Google account selection failed: $error');
    }
  }

  Future<void> signup() async {
    if (name.text.trim().isEmpty ||
        email.text.trim().isEmpty ||
        phone.text.trim().isEmpty ||
        (!_googleSelected &&
            (password.text.isEmpty || confirmPassword.text.isEmpty))) {
      showMessage(context, 'Complete all fields to create your account.');
      return;
    }
    final emailValue = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(emailValue)) {
      showMessage(context, 'Enter a valid email address.');
      return;
    }
    final phoneDigits = phone.text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\d{10}$').hasMatch(phoneDigits)) {
      showMessage(context, 'Enter a valid 10-digit mobile number.');
      return;
    }
    if (!_googleSelected && password.text.length < 6) {
      showMessage(context, 'Password must contain at least 6 characters.');
      return;
    }
    if (!_googleSelected && password.text.length > 60) {
      showMessage(context, 'Password must be 60 characters or fewer.');
      return;
    }
    if (!_googleSelected && password.text != confirmPassword.text) {
      showMessage(context, 'Passwords do not match.');
      return;
    }

    try {
      if (_googleSelected) {
        await FirebaseBackend.instance.saveGoogleProfile(
          role: 'Patient',
          name: name.text,
          phone: phoneDigits,
        );
      } else {
        await FirebaseBackend.instance.register(
          name: name.text,
          email: emailValue,
          phone: phoneDigits,
          password: password.text,
          role: 'Patient',
        );
      }
      await FirebaseBackend.instance.savePatientProfile(
        name: name.text,
        phone: phoneDigits,
      );
      final store = DemoStore.instance;
      store.patientName = name.text.trim();
      store.patientEmail = emailValue.toLowerCase();
      store.patientPhone = phoneDigits;
      await store.loadFirebaseClinics();
      store.notifyChanged();

      final dashboard = MaterialPageRoute<void>(
        builder: (_) => const PatientDashboard(),
      );
      if (kIsWeb) {
        Navigator.pushReplacement(context, dashboard);
      } else {
        Navigator.pushAndRemoveUntil(context, dashboard, (_) => false);
      }
    } on FirebaseAuthException catch (error) {
      showMessage(context, _authErrorMessage(error));
    } catch (error) {
      showMessage(context, 'Could not create the account: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      title: 'Create your account',
      subtitle: 'Set up your patient profile to book and track clinic visits.',
      children: [
        LabeledField(controller: name, label: 'Full name'),
        OutlinedButton.icon(
          onPressed: _googleSelected ? null : _selectGoogleAccount,
          icon: const Icon(Icons.g_mobiledata, size: 24),
          label: Text(
            _googleSelected
                ? 'Google account selected'
                : 'Continue with Google',
          ),
        ),
        TextFormField(
          controller: email,
          readOnly: _googleSelected,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: 'Email address',
            suffixIcon: _googleSelected
                ? const Icon(Icons.verified_outlined)
                : null,
          ),
        ),
        TextFormField(
          controller: phone,
          keyboardType: TextInputType.number,
          inputFormatters: [_MobileNumberFormatter()],
          decoration: const InputDecoration(
            labelText: 'Mobile number',
            hintText: 'xxxxx xxxxx',
            counterText: '',
          ),
        ),
        if (!_googleSelected)
          TextFormField(
            controller: password,
            obscureText: obscurePassword,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(
              labelText: 'Create password',
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => obscurePassword = !obscurePassword),
                icon: Icon(
                  obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        TextFormField(
          controller: confirmPassword,
          obscureText: obscureConfirmPassword,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: InputDecoration(
            labelText: 'Confirm password',
            suffixIcon: IconButton(
              onPressed: () => setState(
                () => obscureConfirmPassword = !obscureConfirmPassword,
              ),
              icon: Icon(
                obscureConfirmPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: signup,
            child: const Text('Create account'),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const PatientLoginPage()),
            ),
            child: const Text('Already registered? Login'),
          ),
        ),
      ],
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(title: const Text('Patient Portal')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.045),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(color: _muted, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    ...children.map(
                      (child) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: child,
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
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Patient Portal'),
        backgroundColor: _background,
      ),
      body: FormColumn(
        children: [
          const Icon(
            Icons.health_and_safety_rounded,
            color: _primary,
            size: 48,
          ),
          const SizedBox(height: 12),
          PageTitle(title),
          Text(subtitle, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          ...children,
          const SizedBox(height: 12),
          const InfoCard(
            text:
                'Prototype notice: patient accounts are stored only in temporary app memory. They are cleared when the app restarts. This is not secure production authentication.',
          ),
        ],
      ),
    );
  }
}

class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  late int index;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    index = widget.initialIndex.clamp(0, 5).toInt();
    DemoStore.instance.addListener(_showTurnCallAlert);
  }

  void _showTurnCallAlert() {
    final message = DemoStore.instance.takeTurnCallMessage();
    if (message == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(
            Icons.notifications_active,
            color: _primary,
            size: 34,
          ),
          title: const Text('It’s your turn'),
          content: Text(message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Got it'),
            ),
          ],
        ),
      );
    });
  }

  @override
  void dispose() {
    DemoStore.instance.removeListener(_showTurnCallAlert);
    super.dispose();
  }

  Future<void> _softRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await DemoStore.instance.loadFirebaseClinics();
      if (mounted) showMessage(context, 'Doctor and queue data refreshed.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not refresh data: $error');
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _logoutFromWebsite() async {
    await DemoStore.instance.stopFirebaseSync();
    await FirebaseBackend.instance.signOut();
    final store = DemoStore.instance;
    store.patientName = null;
    store.patientEmail = null;
    store.patientPhone = null;
    store.notifyChanged();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => const WebsiteEntry()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final pages = [
          PatientHomePage(onSearch: () => setState(() => index = 1)),
          const PatientDoctorSearchPage(),
          const PatientTokenPage(),
          PatientAccountPage(onLogout: kIsWeb ? _logoutFromWebsite : null),
          const PatientDiagnosticCentersPage(),
          const PatientDiagnosticResultsPage(),
        ];

        if (kIsWeb) {
          return _PatientWebsiteShell(
            index: index,
            onSelect: (value) => setState(() => index = value),
            onLogout: _logoutFromWebsite,
            isRefreshing: _isRefreshing,
            onRefresh: _softRefresh,
            child: IndexedStack(index: index, children: pages),
          );
        }

        return Scaffold(
          appBar: AppBar(
            leading: index == 0
                ? null
                : IconButton(
                    tooltip: 'Back to dashboard',
                    onPressed: () => setState(() => index = 0),
                    icon: const Icon(Icons.arrow_back),
                  ),
            title: Text(
              [
                'Patient Portal',
                'Find Doctors',
                'My Tokens',
                'My profile',
                'Diagnostic Centers',
                'Diagnostic Results',
              ][index],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh data',
                onPressed: _isRefreshing ? null : _softRefresh,
                icon: _isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'My profile',
                onPressed: () => setState(() => index = 3),
                icon: const Icon(Icons.account_circle_outlined),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: IndexedStack(index: index, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (value) => setState(() => index = value),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_rounded),
                label: 'Find doctors',
              ),
              NavigationDestination(
                icon: Icon(Icons.confirmation_number_outlined),
                selectedIcon: Icon(Icons.confirmation_number_rounded),
                label: 'My tokens',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
              NavigationDestination(icon: Icon(Icons.biotech_outlined), label: 'Centers'),
              NavigationDestination(icon: Icon(Icons.description_outlined), label: 'Results'),
            ],
          ),
        );
      },
    );
  }
}

class _PatientWebsiteShell extends StatelessWidget {
  const _PatientWebsiteShell({
    required this.index,
    required this.onSelect,
    required this.onLogout,
    required this.isRefreshing,
    required this.onRefresh,
    required this.child,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final Widget child;

  static const _titles = ['Dashboard', 'Find Doctors', 'My Tokens', 'Profile', 'Diagnostic Centers', 'Diagnostic Results'];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.search_rounded,
    Icons.confirmation_number_outlined,
    Icons.person_outline_rounded,
    Icons.biotech_outlined,
    Icons.description_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    Widget sidebar(bool inDrawer) => _PatientWebsiteSidebar(
      selectedIndex: index,
      onSelect: (value) {
        onSelect(value);
        if (inDrawer) Navigator.of(context).pop();
      },
      onLogout: onLogout,
    );

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              leading: index == 0
                  ? null
                  : IconButton(
                      tooltip: 'Back to dashboard',
                      onPressed: () => onSelect(0),
                      icon: const Icon(Icons.arrow_back),
                    ),
              title: Text(_titles[index]),
              actions: [
                IconButton(
                  tooltip: 'Refresh data',
                  onPressed: isRefreshing ? null : onRefresh,
                  icon: isRefreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                ),
                IconButton(
                  tooltip: 'My profile',
                  onPressed: () => onSelect(3),
                  icon: const Icon(Icons.account_circle_outlined),
                ),
              ],
            ),
      drawer: wide ? null : Drawer(child: sidebar(true)),
      body: Row(
        children: [
          if (wide) SizedBox(width: 244, child: sidebar(false)),
          Expanded(
            child: Column(
              children: [
                if (wide)
                  Container(
                    height: 66,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (index != 0)
                          IconButton(
                            tooltip: 'Back to dashboard',
                            onPressed: () => onSelect(0),
                            icon: const Icon(Icons.arrow_back, color: _navy),
                          ),
                        Expanded(
                          child: Text(
                            _titles[index],
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.account_circle_outlined,
                          color: _primary,
                        ),
                        IconButton(
                          tooltip: 'Refresh data',
                          onPressed: isRefreshing ? null : onRefresh,
                          icon: isRefreshing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh, color: _navy),
                        ),
                        const SizedBox(width: 9),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DemoStore.instance.patientName ?? 'Patient',
                              style: const TextStyle(
                                color: _navy,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              DemoStore.instance.patientEmail ?? '',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Container(
                    color: _background,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: child,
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
  }
}

class _PatientWebsiteSidebar extends StatelessWidget {
  const _PatientWebsiteSidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLogout,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_navy, _primary],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Center(
              child: Image(
                image: AssetImage('assets/images/swasthnik_logo.png'),
                width: 190,
                height: 92,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Divider(color: Colors.white.withValues(alpha: 0.18), height: 1),
          const SizedBox(height: 12),
          for (var item = 0; item < _PatientWebsiteShell._titles.length; item++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Material(
                color: selectedIndex == item ? _secondary : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelect(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _PatientWebsiteShell._icons[item],
                          size: 19,
                          color: selectedIndex == item
                              ? Colors.white
                              : const Color(0xFFC9D0FF),
                        ),
                        const SizedBox(width: 11),
                        Text(
                          _PatientWebsiteShell._titles[item],
                          style: TextStyle(
                            color: selectedIndex == item
                                ? Colors.white
                                : const Color(0xFFC9D0FF),
                            fontWeight: selectedIndex == item
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Divider(color: Colors.white.withValues(alpha: 0.18), height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: TextButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout, color: Color(0xFFC9D0FF)),
              label: const Text(
                'Logout',
                style: TextStyle(color: Color(0xFFC9D0FF)),
              ),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            ),
          ),
        ],
      ),
    ),
  );
}

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key, required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final visits = store.patientVisits();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Hello, ${store.patientName ?? 'Patient'}',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: _navy,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Where would you like to go today?',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_primary, _secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.medical_services_outlined,
                color: Colors.white,
                size: 34,
              ),
              const SizedBox(height: 14),
              const Text(
                'Book your clinic visit',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Search doctors, check their consultation timings and reserve your token.',
                style: TextStyle(color: Colors.white, height: 1.4),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _primary,
                ),
                onPressed: onSearch,
                icon: const Icon(Icons.search),
                label: const Text('Search doctors'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (store.patientNotices().isNotEmpty) ...[
          const Text(
            'Queue updates',
            style: TextStyle(
              color: _navy,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...store
              .patientNotices()
              .take(4)
              .map(
                (notice) => Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.notifications_active_outlined,
                      color: _primary,
                    ),
                    title: Text(notice.message),
                    subtitle: Text(
                      TimeOfDay.fromDateTime(notice.createdAt).format(context),
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 12),
        ],
        const _SectionHeader(title: 'Available doctors'),
        const SizedBox(height: 10),
        ...store.clinics
            .where(
              (clinic) =>
                  clinic.queueEnabled && clinic.isWithinConsultationHours,
            )
            .take(3)
            .map((clinic) => ClinicProfileCard(clinic: clinic, compact: true)),
        if (!store.clinics.any(
          (clinic) => clinic.queueEnabled && clinic.isWithinConsultationHours,
        ))
          const InfoCard(
            text: 'No doctors are currently available for token booking.',
          ),
        const SizedBox(height: 12),
        const Text(
          'Your latest tokens',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        if (visits.isEmpty)
          const InfoCard(
            text:
                'You have no bookings yet. Search for a doctor to book your first token.',
          ),
        ...visits.take(2).map((visit) => PatientVisitCard(visit: visit)),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          color: _navy,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class PatientDoctorSearchPage extends StatefulWidget {
  const PatientDoctorSearchPage({super.key});

  @override
  State<PatientDoctorSearchPage> createState() =>
      _PatientDoctorSearchPageState();
}

class _PatientDoctorSearchPageState extends State<PatientDoctorSearchPage> {
  final search = TextEditingController();
  final Set<String> selectedCategories = {};

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final query = search.text.trim().toLowerCase();
        final clinics = store.clinics.where((clinic) {
          final category = clinic.specialityCategory.isEmpty
              ? clinic.speciality
              : clinic.specialityCategory;
          final matchesCategory =
              selectedCategories.isEmpty ||
              selectedCategories.contains(category) ||
              (category == 'Other' && selectedCategories.contains('Other'));
          return matchesCategory &&
              (clinic.doctorName.toLowerCase().contains(query) ||
                  clinic.clinicName.toLowerCase().contains(query) ||
                  clinic.speciality.toLowerCase().contains(query) ||
                  clinic.address.toLowerCase().contains(query));
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageTitle('Find your doctor'),
            const Text(
              'Search by doctor name, speciality, clinic or location.',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'e.g. General Physician, Sion...',
                prefixIcon: const Icon(Icons.search, color: _primary),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: Colors.white,
              child: ExpansionTile(
                leading: const Icon(Icons.filter_list, color: _primary),
                title: Text(
                  selectedCategories.isEmpty
                      ? 'Filter by speciality'
                      : '${selectedCategories.length} specialities selected',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [...clinicSpecialityCategories, 'Other']
                          .map(
                            (category) => FilterChip(
                              label: Text(category),
                              selected: selectedCategories.contains(category),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  selectedCategories.add(category);
                                } else {
                                  selectedCategories.remove(category);
                                }
                              }),
                              selectedColor: _background,
                              checkmarkColor: _primary,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Doctor listings',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${clinics.length} found',
                  style: const TextStyle(color: _muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (clinics.isEmpty)
              const InfoCard(
                text:
                    'No matching doctors found. Try another doctor name, speciality or area.',
              ),
            ...clinics.map((clinic) => ClinicProfileCard(clinic: clinic)),
          ],
        );
      },
    );
  }
}

class ClinicProfileCard extends StatelessWidget {
  const ClinicProfileCard({
    super.key,
    required this.clinic,
    this.compact = false,
  });

  final Clinic clinic;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final activeTokens = store.visits
        .where(
          (visit) =>
              visit.clinicId == clinic.id &&
              (visit.status == VisitStatus.waiting ||
                  visit.status == VisitStatus.called),
        )
        .length;
    final canBook = clinic.isWithinConsultationHours && clinic.queueEnabled;
    final profilePhoto = profilePhotoProvider(clinic.profilePhoto);
    final bookedVisit = store.activePatientVisitForClinic(
      email: store.patientEmail ?? '',
      clinicId: clinic.id,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (clinic.clinicPhoto.isNotEmpty)
            ClinicBannerPhoto(url: clinic.clinicPhoto)
          else
            Container(
              height: compact ? 90 : 118,
              width: double.infinity,
              color: _background,
              child: const Icon(
                Icons.local_hospital_rounded,
                size: 46,
                color: _primary,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (profilePhoto != null)
                      CircleAvatar(backgroundImage: profilePhoto)
                    else
                      const CircleAvatar(
                        backgroundColor: _background,
                        child: Icon(Icons.person, color: _primary),
                      ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            clinic.doctorName,
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            clinic.speciality,
                            style: const TextStyle(color: _muted),
                          ),
                          if (clinic.registrationNumber.isNotEmpty)
                            Text(
                              'Reg. no. ${clinic.registrationNumber}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.verified_rounded,
                      color: _secondary,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  clinic.clinicName,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                _DetailLine(
                  icon: Icons.location_on_outlined,
                  text: clinic.address,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _openClinicDirections(context, clinic.address),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Get Directions'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _primary,
                      side: const BorderSide(color: _primary),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                _DetailLine(icon: Icons.phone_outlined, text: clinic.phone),
                _DetailLine(
                  icon: Icons.access_time_rounded,
                  text: clinic.timings,
                ),
                if (clinic.minimumEstimatedFee > 0 ||
                    clinic.maximumEstimatedFee > 0)
                  _DetailLine(
                    icon: Icons.currency_rupee_rounded,
                    text:
                        'Estimated consultation fee: ₹${clinic.minimumEstimatedFee} – ₹${clinic.maximumEstimatedFee}',
                  ),
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: canBook ? _background : const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        canBook ? Icons.check_circle : Icons.schedule,
                        size: 15,
                        color: canBook ? _primary : const Color(0xFFB7791F),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        canBook
                            ? 'Tokens currently available'
                            : 'Outside consultation hours',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: canBook ? _primary : const Color(0xFFB7791F),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$activeTokens active tokens in the queue',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                if (bookedVisit != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.confirmation_number_rounded,
                          color: _primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Your token #${bookedVisit.token} is ${statusLabel(bookedVisit.status).toLowerCase()}. Open to view its summary.',
                            style: const TextStyle(
                              color: _navy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: canBook || bookedVisit != null
                        ? () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  PatientBookingPage(clinic: clinic),
                            ),
                          )
                        : () => showMessage(
                            context,
                            'Tokens can be booked during the clinic consultation hours.',
                          ),
                    child: Text(
                      bookedVisit != null
                          ? 'View booked token'
                          : canBook
                          ? 'View details and book token'
                          : 'Booking unavailable',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _secondary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatMobile(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10) {
    return '${digits.substring(0, 5)} ${digits.substring(5)}';
  }
  return value;
}

Future<void> _openClinicDirections(BuildContext context, String address) async {
  final encodedAddress = Uri.encodeComponent(address);
  final uri = defaultTargetPlatform == TargetPlatform.iOS
      ? Uri.parse('https://maps.apple.com/?daddr=$encodedAddress')
      : Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$encodedAddress',
        );
  try {
    if (!await launchUrl(
          uri,
          mode: kIsWeb
              ? LaunchMode.platformDefault
              : LaunchMode.externalApplication,
          webOnlyWindowName: kIsWeb ? '_self' : null,
        ) &&
        context.mounted) {
      showMessage(context, 'Could not open maps for this clinic.');
    }
  } catch (_) {
    if (context.mounted) {
      showMessage(context, 'Could not open maps for this clinic.');
    }
  }
}

class _BookingQueuePreview extends StatelessWidget {
  const _BookingQueuePreview({required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final ahead = store.patientsAhead(clinic.id);
    final waitMinutes = store.bookingEstimateMinutes(clinic.id);
    final turnAt = DateTime.now().add(Duration(minutes: waitMinutes));
    final turnText = TimeOfDay.fromDateTime(turnAt).format(context);
    final arrivalText = TimeOfDay.fromDateTime(
      turnAt.isBefore(DateTime.now().add(const Duration(minutes: 10)))
          ? DateTime.now()
          : turnAt.subtract(const Duration(minutes: 10)),
    ).format(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC9D0FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.queue_rounded, color: _primary),
              SizedBox(width: 8),
              Text(
                'LIVE QUEUE ESTIMATE',
                style: TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .7,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QueueMetric(value: '$ahead', label: 'Patients ahead'),
              ),
              Container(width: 1, height: 48, color: const Color(0xFFC9D0FF)),
              Expanded(
                child: _QueueMetric(
                  value: '$waitMinutes min',
                  label: 'Estimated wait',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, color: _primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Your estimated turn',
                style: TextStyle(color: _navy, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                turnText,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.circle, color: Color(0xFF16A34A), size: 10),
              const SizedBox(width: 7),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9D0FF),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              const Icon(Icons.person_pin_circle, color: _primary, size: 21),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            'Please be at the clinic by $arrivalText (10 minutes before your estimated turn). Queue estimates can change as consultations finish.',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _BookedTokenSummary extends StatelessWidget {
  const _BookedTokenSummary({required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final turnTime = store.estimatedTurnTime(visit);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC9D0FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'YOUR TOKEN IS BOOKED',
            style: TextStyle(
              color: _navy,
              fontWeight: FontWeight.w800,
              letterSpacing: .5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Token #${visit.token}',
            style: const TextStyle(
              color: _navy,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text('Status: ${statusLabel(visit.status)}'),
          const SizedBox(height: 4),
          Text('Patients ahead: ${store.patientsAheadForVisit(visit)}'),
          const SizedBox(height: 4),
          Text('Estimated wait: ${store.estimatedWait(visit)} minutes'),
          const SizedBox(height: 4),
          Text(
            'Estimated turn: ${TimeOfDay.fromDateTime(turnTime).format(context)}',
          ),
          Text(
            'Please arrive 10 minutes before your estimated turn. Queue estimates may change live.',
          ),
        ],
      ),
    );
  }
}

class _QueueMetric extends StatelessWidget {
  const _QueueMetric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: _navy,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ],
    ),
  );
}

class PatientBookingPage extends StatefulWidget {
  const PatientBookingPage({super.key, required this.clinic});

  final Clinic clinic;

  @override
  State<PatientBookingPage> createState() => _PatientBookingPageState();
}

class _PatientBookingPageState extends State<PatientBookingPage> {
  final _paymentReference = TextEditingController();
  String _consultationMode = 'offline';
  String? _onlineRequestId;
  bool _submitting = false;

  @override
  void dispose() {
    _paymentReference.dispose();
    super.dispose();
  }

  Future<void> _submitOnlineRequest(Clinic clinic) async {
    if (_submitting || _onlineRequestId != null) return;
    final store = DemoStore.instance;
    if (!clinic.isWithinConsultationHours || !clinic.queueEnabled) {
      showMessage(context, 'Online booking is not available now.');
      return;
    }
    if (store.hasPatientBookedClinic(
      email: store.patientEmail ?? '',
      clinicId: clinic.id,
    )) {
      showMessage(context, 'You already have an active token for this doctor.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final request = await FirebaseBackend.instance.createOnlinePaymentRequest(
        clinicId: clinic.id,
        patientName: store.patientName ?? 'Patient',
        patientEmail: store.patientEmail ?? '',
        patientPhone: store.patientPhone ?? '',
        paymentReference: _paymentReference.text,
        sessionId: clinicQueueSessionId(clinic),
      );
      if (!mounted) return;
      setState(() => _onlineRequestId = request['requestId'] as String);
      showMessage(
        context,
        'Request sent. The clinic will verify your payment and add your token.',
      );
    } catch (error) {
      if (mounted)
        showMessage(
          context,
          'Could not send the online booking request: $error',
        );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _bookOffline(Clinic clinic) async {
    final store = DemoStore.instance;
    if (!clinic.isWithinConsultationHours || !clinic.queueEnabled) {
      showMessage(context, 'Token booking is not available now.');
      return;
    }
    if (store.hasPatientBookedClinic(
      email: store.patientEmail ?? '',
      clinicId: clinic.id,
    )) {
      showMessage(context, 'You have already booked a token for this doctor.');
      return;
    }
    try {
      final visit = await store.book(
        name: store.patientName ?? 'Patient',
        clinicId: clinic.id,
        email: store.patientEmail ?? '',
        phone: store.patientPhone ?? '',
        registered: true,
        consultationMode: 'offline',
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => PatientBookingSuccess(visit: visit)),
      );
    } on StateError catch (error) {
      if (mounted) showMessage(context, error.message.toString());
    } catch (error) {
      if (mounted) showMessage(context, 'Could not book your token: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinic = widget.clinic;
    final store = DemoStore.instance;
    final existingVisit = store.activePatientVisitForClinic(
      email: store.patientEmail ?? '',
      clinicId: clinic.id,
    );
    final alreadyBooked = existingVisit != null;

    final bookingContent = ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const PageTitle('Confirm your visit'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (clinic.clinicPhoto.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ClinicBannerPhoto(url: clinic.clinicPhoto),
                  ),
                  const SizedBox(height: 14),
                ],
                Text(
                  clinic.doctorName,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(clinic.speciality, style: const TextStyle(color: _muted)),
                if (clinic.registrationNumber.isNotEmpty)
                  Text(
                    'Medical registration no. ${clinic.registrationNumber}',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                const Divider(height: 24),
                Text(
                  clinic.clinicName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                _DetailLine(
                  icon: Icons.location_on_outlined,
                  text: clinic.address,
                ),
                _DetailLine(
                  icon: Icons.access_time_rounded,
                  text: clinic.timings,
                ),
                if (clinic.minimumEstimatedFee > 0 ||
                    clinic.maximumEstimatedFee > 0)
                  _DetailLine(
                    icon: Icons.currency_rupee_rounded,
                    text:
                        'Estimated consultation fee: ₹${clinic.minimumEstimatedFee} – ₹${clinic.maximumEstimatedFee}',
                  ),
                _DetailLine(icon: Icons.phone_outlined, text: clinic.phone),
              ],
            ),
          ),
        ),
        if (clinic.offersOnlineConsultation) ...[
          const SizedBox(height: 14),
          const Text(
            'Consultation type',
            style: TextStyle(color: _navy, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('In-clinic'),
                selected: _consultationMode == 'offline',
                onSelected: _onlineRequestId == null
                    ? (_) => setState(() => _consultationMode = 'offline')
                    : null,
              ),
              ChoiceChip(
                label: const Text('Online'),
                selected: _consultationMode == 'online',
                onSelected: _onlineRequestId == null
                    ? (_) => setState(() => _consultationMode = 'online')
                    : null,
              ),
            ],
          ),
          if (_consultationMode == 'online') ...[
            const SizedBox(height: 8),
            Text(
              'Online consultation fee: ₹${clinic.onlineConsultationFee}',
              style: const TextStyle(color: _navy, fontWeight: FontWeight.w700),
            ),
            if (clinic.paymentQr.isNotEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Image.network(
                    clinic.paymentQr,
                    width: 210,
                    height: 210,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Text(
                      'The clinic payment QR could not be loaded.',
                    ),
                  ),
                ),
              ),
            const Text(
              'Pay the exact amount to the clinic using its QR. Check the recipient name before sending. The clinic verifies the transaction in its payment account before adding a queue token. The doctor will contact you on the number in your patient profile when your turn arrives.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _paymentReference,
              enabled: _onlineRequestId == null,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'UPI transaction reference *',
                hintText: 'Enter the reference shown by your payment app',
              ),
            ),
            if (_onlineRequestId != null)
              _OnlineRequestStatus(
                requestId: _onlineRequestId!,
                clinicId: clinic.id,
                onRetry: () => setState(() => _onlineRequestId = null),
              ),
          ],
        ],
        const SizedBox(height: 16),
        const Text(
          'Patient details',
          style: TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        _ProfileDetail(label: 'Full name', value: store.patientName ?? ''),
        _ProfileDetail(label: 'Email', value: store.patientEmail ?? ''),
        _ProfileDetail(
          label: 'Mobile',
          value: _formatMobile(store.patientPhone ?? ''),
        ),
        const SizedBox(height: 14),
        if (existingVisit == null)
          _BookingQueuePreview(clinic: clinic)
        else
          _BookedTokenSummary(visit: existingVisit),
        InfoCard(
          text: _consultationMode == 'online'
              ? 'Your request will enter the queue only after clinic staff confirms the payment reference against its payment account.'
              : 'Your token will be added to this clinic queue. The displayed consultation timing is the clinic schedule, not a guaranteed individual appointment slot.',
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: _secondary.withValues(alpha: 0.45),
              disabledForegroundColor: Colors.white,
            ),
            onPressed: alreadyBooked || _onlineRequestId != null || _submitting
                ? null
                : _consultationMode == 'online'
                ? () => _submitOnlineRequest(clinic)
                : () => _bookOffline(clinic),
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _consultationMode == 'online'
                        ? Icons.payments_outlined
                        : Icons.confirmation_number_outlined,
                  ),
            label: Text(
              _submitting
                  ? 'Submitting request…'
                  : alreadyBooked
                  ? 'Already booked for this doctor'
                  : _onlineRequestId != null
                  ? 'Payment request sent'
                  : _consultationMode == 'online'
                  ? 'Request online consultation'
                  : 'Confirm and book token',
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Book your token'),
        backgroundColor: _background,
        foregroundColor: _navy,
      ),
      body: kIsWeb
          ? Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 760),
                margin: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.045),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: bookingContent,
              ),
            )
          : bookingContent,
    );
  }
}

class _OnlineRequestStatus extends StatelessWidget {
  const _OnlineRequestStatus({
    required this.requestId,
    required this.clinicId,
    required this.onRetry,
  });

  final String requestId;
  final String clinicId;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>?>(
    stream: FirebaseBackend.instance.watchOnlinePaymentRequest(
      clinicId: clinicId,
      requestId: requestId,
    ),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text(
          'Could not load your request status. Refresh to try again.',
        );
      }
      final request = snapshot.data;
      if (request == null) {
        return const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text(
            'Payment request submitted. Waiting for the clinic to verify it.',
          ),
        );
      }
      final status = '${request['status'] ?? 'pending'}';
      final message = switch (status) {
        'approved' =>
          'Payment verified. Your token is #${request['token']}. Open My Tokens to follow the queue.',
        'rejected' =>
          'The clinic could not verify this payment reference. Contact the clinic before submitting another payment.',
        _ =>
          'Payment request submitted. The clinic will verify the reference and add you to the queue.',
      };
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(
                color: status == 'rejected' ? Colors.red.shade700 : _navy,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (status == 'rejected')
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Correct reference and try again'),
              ),
          ],
        ),
      );
    },
  );
}

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        title: Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        subtitle: Text(
          value,
          style: const TextStyle(
            color: _navy,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class PatientBookingSuccess extends StatelessWidget {
  const PatientBookingSuccess({super.key, required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final clinic = store.clinicById(visit.clinicId)!;

    return Scaffold(
      appBar: AppBar(title: const Text('Token confirmed')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 82,
                width: 82,
                decoration: const BoxDecoration(
                  color: _background,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: _primary,
                  size: 52,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Your token is booked',
                style: TextStyle(
                  color: _navy,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Show this token at the clinic reception.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 22),
              Card(
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const Text(
                          'TOKEN NUMBER',
                          style: TextStyle(
                            color: _muted,
                            letterSpacing: 1.3,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${visit.token}',
                          style: const TextStyle(
                            color: _primary,
                            fontSize: 64,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          clinic.doctorName,
                          style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          clinic.clinicName,
                          style: const TextStyle(color: _muted),
                        ),
                        const Divider(height: 26),
                        Text(
                          'Patients ahead: ${store.patientsAheadForVisit(visit)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Estimated waiting time: ${store.estimatedWait(visit)} minutes',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Estimated turn: ${TimeOfDay.fromDateTime(store.estimatedTurnTime(visit)).format(context)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Please arrive 10 minutes before your estimated turn. Queue estimates may change live.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const PatientDashboard(initialIndex: 1),
                      ),
                      (_) => false,
                    );
                    // The token is already persisted; navigation never cancels it.
                  },
                  child: const Text('Back to doctors'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientTokenPage extends StatelessWidget {
  const PatientTokenPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final visits = store.patientVisits();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageTitle('My tokens'),
            const Text(
              'Track your bookings and previous clinic visits.',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 14),
            if (visits.isEmpty)
              const InfoCard(
                text:
                    'No tokens booked yet. Your token details and visit history will appear here.',
              ),
            ...visits.map((visit) => PatientVisitCard(visit: visit)),
          ],
        );
      },
    );
  }
}

class PatientVisitCard extends StatelessWidget {
  const PatientVisitCard({super.key, required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final clinic = store.clinicById(visit.clinicId);
    final isActive =
        visit.status == VisitStatus.waiting ||
        visit.status == VisitStatus.called;
    final visitDate = visit.completedAt ?? visit.createdAt;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _background,
                  child: Text(
                    '${visit.token}',
                    style: const TextStyle(
                      color: _primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clinic?.clinicName ?? 'Clinic',
                        style: const TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        clinic?.doctorName ?? '',
                        style: const TextStyle(color: _muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColour(visit.status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel(visit.status),
                    style: TextStyle(
                      color: statusColour(visit.status),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              visit.status == VisitStatus.completed
                  ? 'Visited ${MaterialLocalizations.of(context).formatMediumDate(visitDate)}'
                  : 'Booked ${MaterialLocalizations.of(context).formatMediumDate(visit.createdAt)}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
            if (isActive) ...[
              const Divider(height: 22),
              Row(
                children: [
                  const Icon(
                    Icons.hourglass_bottom,
                    color: _secondary,
                    size: 18,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Patients ahead: ${store.patientsAheadForVisit(visit)}',
                      style: const TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  const Icon(Icons.schedule_rounded, color: _primary, size: 18),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Estimated turn: ${TimeOfDay.fromDateTime(store.estimatedTurnTime(visit)).format(context)}  •  Wait: ${store.estimatedWait(visit)} min',
                      style: const TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: visit.status == VisitStatus.called ? 0.85 : 0.35,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFDCE4E8),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF16A34A),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Please arrive at the clinic 10 minutes before your estimated turn.',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PatientEditProfilePage extends StatefulWidget {
  const PatientEditProfilePage({super.key});

  @override
  State<PatientEditProfilePage> createState() => _PatientEditProfilePageState();
}

class _PatientEditProfilePageState extends State<PatientEditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final store = DemoStore.instance;
    _name = TextEditingController(text: store.patientName ?? '');
    final digits = (store.patientPhone ?? '').replaceAll(RegExp(r'\D'), '');
    _phone = TextEditingController(
      text: digits.length == 10
          ? '${digits.substring(0, 5)} ${digits.substring(5)}'
          : digits,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    setState(() => _saving = true);
    try {
      await FirebaseBackend.instance.savePatientProfile(
        name: _name.text.trim(),
        phone: digits,
      );
      final store = DemoStore.instance;
      store.patientName = _name.text.trim();
      store.patientPhone = digits;
      store.notifyChanged();
      if (!mounted) return;
      showMessage(context, 'Profile updated successfully.');
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not update your profile: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit profile'),
        leading: Navigator.canPop(context) ? const BackButton() : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const PageTitle('Update your details'),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your full name.'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: store.patientEmail ?? '',
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                    helperText: 'Email cannot be changed here.',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [_MobileNumberFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    hintText: 'xxxxx xxxxx',
                    counterText: '',
                  ),
                  validator: (value) {
                    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                    return digits.length == 10
                        ? null
                        : 'Enter exactly 10 digits.';
                  },
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving...' : 'Save changes'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PatientAccountPage extends StatelessWidget {
  const PatientAccountPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const PageTitle('My profile'),
        Center(
          child: Column(
            children: [
              const CircleAvatar(
                radius: 42,
                backgroundColor: _primary,
                child: Icon(
                  Icons.person_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                store.patientName ?? 'Patient',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text('Patient account', style: TextStyle(color: _muted)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Personal information',
          style: TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        _ProfileDetail(label: 'Full name', value: store.patientName ?? '—'),
        _ProfileDetail(
          label: 'Email address',
          value: store.patientEmail ?? '—',
        ),
        _ProfileDetail(
          label: 'Mobile number',
          value: _formatMobile(store.patientPhone ?? ''),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PatientEditProfilePage()),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Profile'),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'My prescriptions',
          style: TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: FirebaseBackend.instance.watchPatientPrescriptions(),
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return Text('Could not load prescriptions: ${snapshot.error}');
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.data!.isEmpty)
              return const Text(
                'Your saved prescriptions will appear here after your visit.',
              );
            return Column(
              children: snapshot.data!.map((record) {
                final dateValue = record['visitDate'];
                final date = dateValue is DateTime
                    ? dateValue
                    : dateValue is Timestamp
                    ? dateValue.toDate()
                    : null;
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.medication_outlined,
                      color: _primary,
                    ),
                    title: Text('${record['clinicName'] ?? 'Clinic'}'),
                    subtitle: Text(
                      'Dr. ${record['doctorName'] ?? ''}${date == null ? '' : ' • ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            PatientPrescriptionViewerPage(record: record),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade200),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            ),
            onPressed:
                onLogout ??
                () async {
                  await store.stopFirebaseSync();
                  await FirebaseBackend.instance.signOut();
                  store.patientName = null;
                  store.patientEmail = null;
                  store.patientPhone = null;
                  store.notifyChanged();
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const WebsiteEntry()),
                    (_) => false,
                  );
                },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
          ),
        ),
      ],
    );
  }
}

class PatientPrescriptionLinkPage extends StatefulWidget {
  const PatientPrescriptionLinkPage({
    super.key,
    required this.clinicId,
    required this.prescriptionId,
  });

  final String clinicId;
  final String prescriptionId;

  @override
  State<PatientPrescriptionLinkPage> createState() =>
      _PatientPrescriptionLinkPageState();
}

class _PatientPrescriptionLinkPageState
    extends State<PatientPrescriptionLinkPage> {
  Map<String, dynamic>? _record;
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  String? _error;
  bool _loading = true;
  bool _busy = false;
  bool _patientAccount = false;
  bool _wrongAccount = false;

  @override
  void initState() {
    super.initState();
    _prepareLinkFlow();
  }

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _prepareLinkFlow() async {
    final backend = FirebaseBackend.instance;
    try {
      final user = backend.currentUser;
      if (user != null) {
        final profile = await backend.loadUserProfile();
        if (profile?['accountType'] == 'patient') {
          _patientAccount = true;
          _phone.text = '${profile?['phone'] ?? ''}';
          _name.text = '${profile?['name'] ?? user.displayName ?? ''}';
          _email.text = '${profile?['email'] ?? user.email ?? ''}';
          final existing = await backend.loadPatientPrescription(
            widget.prescriptionId,
          );
          if (existing != null) {
            if (mounted)
              setState(() {
                _record = existing;
                _loading = false;
              });
            return;
          }
          await _claimPrescription();
          return;
        }
        if (mounted) {
          setState(() {
            _wrongAccount = true;
            _error =
                'Please log out of this account and continue with a patient account.';
            _loading = false;
          });
        }
        return;
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = '$error';
        });
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _createPatientAccount() async {
    if (_busy) return;
    final name = _name.text.trim();
    final email = _email.text.trim();
    late final String normalizedPhone;
    try {
      normalizedPhone = FirebaseBackend.normalizeIndianPhone(_phone.text);
    } catch (error) {
      setState(() => _error = '$error');
      return;
    }
    if (name.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter your name and a valid email address.');
      return;
    }
    if (_password.text.length < 6 || _password.text != _confirmPassword.text) {
      setState(
        () =>
            _error = 'Passwords must match and contain at least 6 characters.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final backend = FirebaseBackend.instance;
      var user = backend.currentUser;
      if (user == null) {
        final credential = await backend.register(
          email: email,
          password: _password.text,
          name: name,
          phone: normalizedPhone,
          role: 'Patient',
        );
        user = credential.user;
        _patientAccount = true;
      } else {
        final profile = await backend.loadUserProfile();
        if (profile?['accountType'] != 'patient') {
          throw StateError('Use a patient account to claim this prescription.');
        }
        if (!user!.providerData.any(
          (provider) => provider.providerId == 'password',
        )) {
          throw StateError(
            'This account uses a different sign-in method. Sign in with an email and password patient account.',
          );
        }
        if (user.email?.toLowerCase() != email.toLowerCase()) {
          throw StateError(
            'The email must match the signed-in patient account.',
          );
        }
      }
      final patientUser = user!;
      await patientUser.updateDisplayName(name);
      await backend.savePatientProfile(name: name, phone: normalizedPhone);
      final claimed = await backend.claimClinicPrescription(
        clinicId: widget.clinicId,
        prescriptionId: widget.prescriptionId,
      );
      final store = DemoStore.instance;
      store.patientName = name;
      store.patientEmail = patientUser.email ?? email;
      store.patientPhone = normalizedPhone;
      store.startPatientVisitSync();
      if (mounted)
        setState(() {
          _record = claimed;
          _busy = false;
        });
    } on FirebaseAuthException catch (error) {
      final message = error.code == 'email-already-in-use'
          ? 'An account already uses that email. Log in to that patient account to continue.'
          : error.message ?? 'Account creation failed.';
      if (mounted)
        setState(() {
          _error = message;
          _busy = false;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _error = 'Could not create the patient account: $error';
          _busy = false;
        });
    }
  }

  Future<void> _claimPrescription() async {
    if (_busy) return;
    final backend = FirebaseBackend.instance;
    final user = backend.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = await backend.loadUserProfile();
      final phone = FirebaseBackend.normalizeIndianPhone(
        _phone.text.isEmpty ? '${profile?['phone'] ?? ''}' : _phone.text,
      );
      final name = '${profile?['name'] ?? _name.text}'.trim();
      await backend.savePatientProfile(name: name, phone: phone);
      final record = await backend.claimClinicPrescription(
        clinicId: widget.clinicId,
        prescriptionId: widget.prescriptionId,
      );
      final store = DemoStore.instance;
      store.patientName = name;
      store.patientEmail = user.email ?? '';
      store.patientPhone = phone;
      store.startPatientVisitSync();
      if (mounted)
        setState(() {
          _record = record;
          _busy = false;
          _loading = false;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _error = '$error';
          _busy = false;
          _loading = false;
        });
    }
  }

  Future<void> _openExistingAccountLogin() async {
    final current = FirebaseBackend.instance.currentUser;
    if (current != null) {
      await FirebaseBackend.instance.signOut();
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PatientLoginPage(
          clinicId: widget.clinicId,
          prescriptionId: widget.prescriptionId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final record = _record;
    if (record != null) return PatientPrescriptionViewerPage(record: record);
    final signedInPatient = _patientAccount;
    return Scaffold(
      appBar: AppBar(title: const Text('Your prescription')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.medication_outlined,
                    size: 48,
                    color: _primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    signedInPatient
                        ? 'Claim your prescription'
                        : 'Create your patient account',
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _error ??
                        'Enter the phone number you gave the clinic. The private link and matching number are required to add this prescription to your account.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Mobile number given to clinic',
                      hintText: '+91 98765 43210',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                    ),
                  ),
                  if (!signedInPatient) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Create password',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _confirmPassword,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : signedInPatient
                          ? _claimPrescription
                          : _createPatientAccount,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              signedInPatient
                                  ? Icons.lock_open_outlined
                                  : Icons.person_add_alt_1,
                            ),
                      label: Text(
                        _busy
                            ? 'Please wait…'
                            : signedInPatient
                            ? 'Claim and open prescription'
                            : 'Create account and open prescription',
                      ),
                    ),
                  ),
                  if (!signedInPatient)
                    TextButton(
                      onPressed: _busy ? null : _openExistingAccountLogin,
                      child: Text(
                        _wrongAccount
                            ? 'Switch to a patient account'
                            : 'Already have a patient account? Log in',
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
}

class PatientPrescriptionViewerPage extends StatefulWidget {
  const PatientPrescriptionViewerPage({super.key, required this.record});
  final Map<String, dynamic> record;

  @override
  State<PatientPrescriptionViewerPage> createState() =>
      _PatientPrescriptionViewerPageState();
}

class _PatientPrescriptionViewerPageState
    extends State<PatientPrescriptionViewerPage> {
  bool _isPreparingPdf = false;
  Map<String, dynamic> _doctorDetails = const {};

  Map<String, dynamic> get _displayRecord => {
    ...widget.record,
    ..._doctorDetails,
  };

  @override
  void initState() {
    super.initState();
    _loadMissingDoctorDetails();
  }

  Future<void> _loadMissingDoctorDetails() async {
    final record = widget.record;
    final signature = '${record['doctorSignatureUrl'] ?? ''}'.trim();
    final registration = '${record['doctorRegistrationNumber'] ?? ''}'.trim();
    if (signature.isNotEmpty && registration.isNotEmpty) return;
    final clinicId = '${record['clinicId'] ?? ''}'.trim();
    if (clinicId.isEmpty) return;
    try {
      final clinic = await FirebaseBackend.instance.loadClinic(clinicId);
      if (!mounted || clinic == null) return;
      setState(() {
        _doctorDetails = {
          if (signature.isEmpty)
            'doctorSignatureUrl': '${clinic['signatureImage'] ?? ''}',
          if (registration.isEmpty)
            'doctorRegistrationNumber': '${clinic['registrationNumber'] ?? ''}',
        };
      });
    } catch (error) {
      debugPrint(
        'Could not load saved doctor details for prescription: $error',
      );
    }
  }

  Future<void> _downloadPdf() async {
    if (_isPreparingPdf) return;
    setState(() => _isPreparingPdf = true);
    try {
      final bytes = await PrescriptionPdf.build(_displayRecord);
      final filename = PrescriptionPdf.filename(_displayRecord);
      if (kIsWeb) {
        final downloaded = await browser_download.downloadPdf(bytes, filename);
        if (!mounted) return;
        showMessage(
          context,
          downloaded
              ? 'Prescription PDF downloaded to this device.'
              : 'The browser could not download the prescription PDF.',
        );
      } else {
        final shared = await Printing.sharePdf(
          bytes: bytes,
          filename: filename,
        );
        if (!mounted) return;
        if (!shared) {
          showMessage(
            context,
            'The PDF is ready, but this device could not open its save/share options.',
          );
        }
      }
    } catch (error) {
      if (mounted)
        showMessage(context, 'Could not create the prescription PDF: $error');
    } finally {
      if (mounted) setState(() => _isPreparingPdf = false);
    }
  }

  DateTime? _recordDate(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final record = _displayRecord;
    final date =
        _recordDate(record['visitDate']) ?? _recordDate(record['createdAt']);
    final medicines = PrescriptionPdf.medicinesFor(record);
    final dateLabel = date == null
        ? 'Not recorded'
        : MaterialLocalizations.of(context).formatMediumDate(date);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prescription'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isPreparingPdf ? null : _downloadPdf,
              icon: _isPreparingPdf
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
              label: Text(_isPreparingPdf ? 'Preparing…' : 'Download PDF'),
            ),
          ),
        ],
      ),
      body: ColoredBox(
        color: _background,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Card(
                color: Colors.white,
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: _navy,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${record['clinicName'] ?? 'Clinic'}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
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
                            if ('${record['clinicAddress'] ?? ''}'
                                .trim()
                                .isNotEmpty)
                              Text(
                                '${record['clinicAddress']}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'PRESCRIPTION',
                        style: TextStyle(
                          color: _primary,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _patientPrescriptionDetail(
                        'Patient name',
                        '${record['patientName'] ?? ''}',
                      ),
                      _patientPrescriptionDetail(
                        'Mobile number',
                        '${record['patientPhone'] ?? ''}',
                      ),
                      _patientPrescriptionDetail('Visit date', dateLabel),
                      const SizedBox(height: 22),
                      const Text(
                        'Medicines and dose schedule',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (medicines.isEmpty)
                        const Text('No medicines were recorded.')
                      else
                        ...medicines.map(_medicineCard),
                      if ('${record['notes'] ?? ''}'.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'Notes / advice',
                          style: TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('${record['notes']}'),
                      ],
                      const SizedBox(height: 28),
                      Align(
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          width: 180,
                          child: Column(
                            children: [
                              if (profilePhotoProvider(
                                    '${record['doctorSignatureUrl'] ?? ''}',
                                  )
                                  case final signature?)
                                SizedBox(
                                  height: 60,
                                  width: 180,
                                  child: Image(
                                    image: signature,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: Text(
                                        'Signature image unavailable',
                                        style: TextStyle(
                                          color: _muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              const Divider(color: _muted),
                              Text(
                                'Dr. ${record['doctorName'] ?? ''}',
                                textAlign: TextAlign.center,
                              ),
                              if ('${record['doctorRegistrationNumber'] ?? ''}'
                                  .trim()
                                  .isNotEmpty)
                                Text(
                                  'Reg. no. ${record['doctorRegistrationNumber']}',
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 11,
                                  ),
                                ),
                              const Text(
                                "Doctor's signature",
                                style: TextStyle(color: _muted, fontSize: 11),
                              ),
                            ],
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
      ),
    );
  }

  Widget _patientPrescriptionDetail(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 132,
          child: Text(
            label,
            style: const TextStyle(color: _muted, fontWeight: FontWeight.w600),
          ),
        ),
        const Text(':  '),
        Expanded(child: Text(value.isEmpty ? '—' : value)),
      ],
    ),
  );

  Widget _medicineCard(Map<String, String> medicine) {
    final schedule = <String>[
      if (medicine['morning'] == 'true') 'Morning',
      if (medicine['afternoon'] == 'true') 'Afternoon',
      if (medicine['evening'] == 'true') 'Evening',
    ];
    final duration = (medicine['days'] ?? '').isNotEmpty
        ? medicine['days']!
        : medicine['duration'] ?? '';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            medicine['name'] ?? '',
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          if ((medicine['dosage'] ?? '').isNotEmpty)
            Text('Dose: ${medicine['dosage']}'),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final time in schedule)
                Chip(
                  avatar: const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: _primary,
                  ),
                  label: Text(time),
                  visualDensity: VisualDensity.compact,
                ),
              if (duration.isNotEmpty)
                Chip(
                  label: Text('$duration days'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if ((medicine['instructions'] ?? '').isNotEmpty)
            Text(
              medicine['instructions']!,
              style: const TextStyle(color: _muted),
            ),
        ],
      ),
    );
  }
}
