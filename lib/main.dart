import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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
        home: kIsWeb ? const WebsiteEntry() : const PatientEntry(),
      );
}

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

class PatientEntry extends StatelessWidget {
  const PatientEntry({super.key});

  @override
  Widget build(BuildContext context) => const PatientWelcome();
}

class PatientWelcome extends StatelessWidget {
  const PatientWelcome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.local_hospital,
                      size: 76, color: Color(0xFF087F8C)),
                  const SizedBox(height: 18),
                  Text('Your clinic, made simpler',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text(
                    'Find doctors, book a token and follow your visit.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const PatientLoginPage()),
                      ),
                      child: const Text('Login'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const PatientSignupPage()),
                      ),
                      child: const Text('Sign Up'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Prototype: login and sign-up details are not securely stored yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class PatientLoginPage extends StatefulWidget {
  const PatientLoginPage({super.key});
  @override
  State<PatientLoginPage> createState() => _PatientLoginPageState();
}

class _PatientLoginPageState extends State<PatientLoginPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  void login() {
    if (name.text.trim().isEmpty ||
        email.text.trim().isEmpty ||
        phone.text.trim().isEmpty) {
      showMessage(context, 'Enter your name, email and mobile number.');
      return;
    }
    final store = DemoStore.instance;
    store.patientName = name.text.trim();
    store.patientEmail = email.text.trim();
    store.patientPhone = phone.text.trim();
    store.notifyChanged();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const PatientDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Patient Login')),
        body: FormColumn(
          children: [
            const PageTitle('Welcome back'),
            const Text('Enter your registered details to continue.'),
            const SizedBox(height: 18),
            LabeledField(controller: name, label: 'Full name'),
            LabeledField(
                controller: email,
                label: 'Email address',
                type: TextInputType.emailAddress),
            LabeledField(
                controller: phone,
                label: 'Mobile number',
                type: TextInputType.phone),
            const SizedBox(height: 8),
            FilledButton(
                onPressed: login,
                child: const Text('Login and continue')),
            TextButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const PatientSignupPage()),
              ),
              child: const Text('New patient? Sign up'),
            ),
          ],
        ),
      );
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

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  void signup() {
    if (name.text.trim().isEmpty ||
        email.text.trim().isEmpty ||
        phone.text.trim().isEmpty) {
      showMessage(context, 'Complete all three fields.');
      return;
    }
    final store = DemoStore.instance;
    store.patientName = name.text.trim();
    store.patientEmail = email.text.trim();
    store.patientPhone = phone.text.trim();
    store.notifyChanged();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const PatientDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Patient Sign Up')),
        body: FormColumn(
          children: [
            const PageTitle('Create your patient profile'),
            const Text('Enter your details to open your patient dashboard.'),
            const SizedBox(height: 18),
            LabeledField(controller: name, label: 'Full name'),
            LabeledField(
                controller: email,
                label: 'Email address',
                type: TextInputType.emailAddress),
            LabeledField(
                controller: phone,
                label: 'Mobile number',
                type: TextInputType.phone),
            const SizedBox(height: 8),
            FilledButton(
                onPressed: signup,
                child: const Text('Create account')),
            TextButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const PatientLoginPage()),
              ),
              child: const Text('Already registered? Login'),
            ),
          ],
        ),
      );
}

class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key});
  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  int index = 0;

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
          const PatientAccountPage(),
        ];
        return Scaffold(
          appBar: AppBar(
            title: const Text('Patient Dashboard'),
            actions: [
              IconButton(
                tooltip: 'Account',
                onPressed: () => setState(() => index = 3),
                icon: const Icon(Icons.account_circle_outlined),
              )
            ],
          ),
          body: pages[index],
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (v) => setState(() => index = v),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined), label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.search), label: 'Search'),
              NavigationDestination(
                  icon: Icon(Icons.confirmation_number_outlined),
                  label: 'My tokens'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key, required this.onSearch});
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('Hello, ${store.patientName ?? 'Patient'}',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        const Text('Find a clinic and plan your visit.'),
        const SizedBox(height: 20),
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.search, size: 34),
                const SizedBox(height: 10),
                const Text('Search for doctors',
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const Text(
                    'Browse doctor and clinic profiles registered on this platform.'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: onSearch,
                    child: const Text('Search doctors')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Your latest tokens',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (store.patientVisits().isEmpty)
          const InfoCard(
              text:
                  'You have no bookings yet. Search for a doctor to book your first token.'),
        ...store.patientVisits().take(3).map((v) => PatientVisitCard(visit: v)),
      ],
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
        final query = search.text.toLowerCase();
        final clinics = store.clinics.where((c) {
          return c.doctorName.toLowerCase().contains(query) ||
              c.clinicName.toLowerCase().contains(query) ||
              c.speciality.toLowerCase().contains(query) ||
              c.address.toLowerCase().contains(query);
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageTitle('Search doctors'),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Doctor, clinic, speciality or area',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 16),
            if (clinics.isEmpty)
              const InfoCard(
                text:
                    'No doctors are listed yet. Doctors will appear here after they create and publish their clinic profiles on the website.',
              ),
            ...clinics.map((clinic) => ClinicProfileCard(clinic: clinic)),
          ],
        );
      },
    );
  }
}

class ClinicProfileCard extends StatelessWidget {
  const ClinicProfileCard({super.key, required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (clinic.clinicPhoto.isNotEmpty)
              NetworkPhoto(url: clinic.clinicPhoto, height: 150)
            else
              Container(
                height: 115,
                width: double.infinity,
                color: Theme.of(context).colorScheme.primaryContainer,
                child: const Icon(Icons.local_hospital, size: 48),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (clinic.profilePhoto.isNotEmpty)
                        CircleAvatar(
                          backgroundImage: NetworkImage(clinic.profilePhoto),
                        )
                      else
                        const CircleAvatar(child: Icon(Icons.person)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(clinic.doctorName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17)),
                            Text(clinic.speciality),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(clinic.clinicName,
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(clinic.address),
                  Text('Contact: ${clinic.phone}'),
                  Text(clinic.timings),
                  Text(clinic.isWithinConsultationHours
                      ? 'Consultation hours: currently within listed timings'
                      : 'Consultation hours: currently outside listed timings'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: clinic.isWithinConsultationHours &&
                              clinic.queueEnabled
                          ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PatientBookingPage(clinic: clinic),
                                ),
                              )
                          : () => showMessage(
                                context,
                                'Tokens are available when the clinic queue is active during the listed consultation hours.',
                              ),
                      child: Text(clinic.queueEnabled &&
                              clinic.isWithinConsultationHours
                          ? 'Book a token'
                          : 'Tokens not available now'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class PatientBookingPage extends StatelessWidget {
  const PatientBookingPage({super.key, required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Confirm token')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(clinic.clinicName,
                  style: Theme.of(context).textTheme.headlineSmall),
              Text(clinic.doctorName),
              Text(clinic.timings),
              const SizedBox(height: 16),
              const Text(
                  'A token will be booked using your patient profile details.'),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final store = DemoStore.instance;
                    final visit = store.book(
                      name: store.patientName ?? 'Patient',
                      clinicId: clinic.id,
                      email: store.patientEmail ?? '',
                      phone: store.patientPhone ?? '',
                      registered: true,
                    );
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (_) => PatientBookingSuccess(visit: visit)),
                    );
                  },
                  child: const Text('Confirm booking'),
                ),
              )
            ],
          ),
        ),
      );
}

class PatientBookingSuccess extends StatelessWidget {
  const PatientBookingSuccess({super.key, required this.visit});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final clinic = DemoStore.instance.clinicById(visit.clinicId)!;
    return Scaffold(
      appBar: AppBar(title: const Text('Token booked')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 12),
              const Text('Your token number'),
              Text('${visit.token}',
                  style: Theme.of(context).textTheme.displayLarge),
              Text(clinic.clinicName),
              Text('Estimated waiting time: '
                  '${DemoStore.instance.estimatedWait(visit)} minutes'),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PatientDashboard()),
                  (_) => false,
                ),
                child: const Text('Back to dashboard'),
              )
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
    final visits = DemoStore.instance.patientVisits();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const PageTitle('My tokens and visit history'),
        if (visits.isEmpty)
          const InfoCard(
              text:
                  'Your bookings and completed visits will appear here after you book a token.'),
        ...visits.map((v) => PatientVisitCard(visit: v)),
      ],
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
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('${visit.token}')),
        title: Text('${clinic?.clinicName ?? 'Clinic'} • Token ${visit.token}'),
        subtitle: Text('${clinic?.doctorName ?? ''}\n'
            '${statusLabel(visit.status)}'
            '${visit.status == VisitStatus.waiting ? ' • Est. ${store.estimatedWait(visit)} min' : ''}'),
        isThreeLine: true,
        trailing: Icon(Icons.circle, size: 12, color: statusColour(visit.status)),
      ),
    );
  }
}

class PatientAccountPage extends StatelessWidget {
  const PatientAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const PageTitle('My profile'),
        const CircleAvatar(radius: 34, child: Icon(Icons.person, size: 36)),
        const SizedBox(height: 12),
        Text(store.patientName ?? ''),
        Text(store.patientEmail ?? ''),
        Text(store.patientPhone ?? ''),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () {
            store.patientName = null;
            store.patientEmail = null;
            store.patientPhone = null;
            store.notifyChanged();
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const PatientWelcome()),
              (_) => false,
            );
          },
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
        const InfoCard(
            text:
                'This prototype does not yet use secure passwords or real account authentication. Firebase Authentication will be added before real users are onboarded.'),
      ],
    );
  }
}

class WebsiteEntry extends StatelessWidget {
  const WebsiteEntry({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.medical_services_outlined,
                      size: 76, color: Color(0xFF087F8C)),
                  const SizedBox(height: 18),
                  Text('Clinic Management Portal',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'A workspace for doctors and clinic receptionists.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const StaffLoginPage()),
                      ),
                      child: const Text('Login'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const StaffCreateChoicePage()),
                      ),
                      child: const Text('Create Account'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Doctor accounts create clinic profiles. Receptionists join a clinic using its invitation code.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class StaffCreateChoicePage extends StatelessWidget {
  const StaffCreateChoicePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create account')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PageTitle('Choose account type'),
                  const Text('Are you registering as a doctor or receptionist?'),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.medical_services_outlined),
                      label: const Text('Doctor – Create clinic profile'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DoctorCreateAccountPage()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.support_agent),
                      label: const Text('Receptionist – Join a clinic'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                const ReceptionistCreateAccountPage()),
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
  final speciality = TextEditingController();
  final address = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final profilePhoto = TextEditingController();
  final clinicPhoto = TextEditingController();
  final morningStart = TextEditingController(text: '09:00');
  final morningEnd = TextEditingController(text: '12:00');
  final eveningStart = TextEditingController(text: '17:00');
  final eveningEnd = TextEditingController(text: '20:00');

  @override
  void dispose() {
    for (final c in [
      doctor,
      clinic,
      speciality,
      address,
      phone,
      email,
      profilePhoto,
      clinicPhoto,
      morningStart,
      morningEnd,
      eveningStart,
      eveningEnd
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? requiredValue(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  void create() {
    if (!formKey.currentState!.validate()) return;
    if (parseClock(morningStart.text) == null ||
        parseClock(morningEnd.text) == null ||
        parseClock(eveningStart.text) == null ||
        parseClock(eveningEnd.text) == null) {
      showMessage(context, 'Enter timings in 24-hour HH:MM format.');
      return;
    }
    final created = DemoStore.instance.createClinic(
      doctorName: doctor.text.trim(),
      clinicName: clinic.text.trim(),
      speciality: speciality.text.trim(),
      address: address.text.trim(),
      phone: phone.text.trim(),
      email: email.text.trim(),
      profilePhoto: profilePhoto.text.trim(),
      clinicPhoto: clinicPhoto.text.trim(),
      morningStart: morningStart.text.trim(),
      morningEnd: morningEnd.text.trim(),
      eveningStart: eveningStart.text.trim(),
      eveningEnd: eveningEnd.text.trim(),
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
          builder: (_) => DoctorCreatedPage(clinic: created)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Doctor registration')),
        body: Form(
          key: formKey,
          child: FormColumn(
            children: [
              const PageTitle('Create your doctor and clinic profile'),
              const Text(
                  'Complete these details. Your clinic profile will then appear in the patient app.'),
              const SizedBox(height: 16),
              const SectionLabel('Doctor details'),
              LabeledField(
                  controller: doctor,
                  label: 'Doctor full name',
                  validator: requiredValue),
              LabeledField(
                  controller: speciality,
                  label: 'Specialisation',
                  validator: requiredValue),
              LabeledField(
                  controller: phone,
                  label: 'Contact number',
                  type: TextInputType.phone,
                  validator: requiredValue),
              LabeledField(
                  controller: email,
                  label: 'Email address',
                  type: TextInputType.emailAddress,
                  validator: requiredValue),
              LabeledField(
                  controller: profilePhoto,
                  label: 'Doctor photo URL (prototype)',
                  helper: 'Image upload will be connected later.'),
              const SizedBox(height: 8),
              const SectionLabel('Clinic details'),
              LabeledField(
                  controller: clinic,
                  label: 'Clinic name',
                  validator: requiredValue),
              LabeledField(
                  controller: address,
                  label: 'Full clinic address',
                  maxLines: 2,
                  validator: requiredValue),
              LabeledField(
                  controller: clinicPhoto,
                  label: 'Clinic photo URL (prototype)',
                  helper: 'Image upload will be connected later.'),
              const SizedBox(height: 8),
              const SectionLabel('Consultation timings (24-hour HH:MM)'),
              const Text('Morning session'),
              Row(
                children: [
                  Expanded(
                      child: LabeledField(
                          controller: morningStart, label: 'Start')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: LabeledField(
                          controller: morningEnd, label: 'End')),
                ],
              ),
              const Text('Evening session'),
              Row(
                children: [
                  Expanded(
                      child: LabeledField(
                          controller: eveningStart, label: 'Start')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: LabeledField(
                          controller: eveningEnd, label: 'End')),
                ],
              ),
              const SizedBox(height: 12),
              const InfoCard(
                  text:
                      'This prototype accepts image URLs instead of uploading photos. Secure account creation, photo storage and clinic verification will be added in the backend stage.'),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: create,
                      child: const Text('Create doctor account and clinic'))),
            ],
          ),
        ),
      );
}

class DoctorCreatedPage extends StatelessWidget {
  const DoctorCreatedPage({super.key, required this.clinic});
  final Clinic clinic;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Clinic profile created')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(22),
              shrinkWrap: true,
              children: [
                const Icon(Icons.check_circle,
                    color: Colors.green, size: 64),
                const SizedBox(height: 12),
                const PageTitle('Your clinic profile is created'),
                Text(clinic.clinicName,
                    style: Theme.of(context).textTheme.titleLarge),
                Text(clinic.doctorName),
                Text(clinic.speciality),
                Text(clinic.address),
                Text('Contact: ${clinic.phone}'),
                Text(clinic.timings),
                const SizedBox(height: 18),
                const Text('Receptionist invitation code',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(
                  clinic.inviteCode,
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(letterSpacing: 4),
                ),
                const InfoCard(
                    text:
                        'Share this code only with the receptionist you authorise. In this demo, the code is stored locally and is not secure or shared across devices.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const StaffDashboard()),
                    (_) => false,
                  ),
                  child: const Text('Open doctor dashboard'),
                ),
              ],
            ),
          ),
        ),
      );
}

class StaffLoginPage extends StatefulWidget {
  const StaffLoginPage({super.key});
  @override
  State<StaffLoginPage> createState() => _StaffLoginPageState();
}

class _StaffLoginPageState extends State<StaffLoginPage> {
  final email = TextEditingController();
  final code = TextEditingController();
  String role = 'Doctor';

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  void login() {
    final store = DemoStore.instance;
    if (email.text.trim().isEmpty) {
      showMessage(context, 'Enter your email address.');
      return;
    }
    if (role == 'Doctor') {
      final match = store.clinics.where(
          (c) => c.email.toLowerCase() == email.text.trim().toLowerCase());
      if (match.isEmpty) {
        showMessage(
            context, 'No doctor profile found for this email in this demo.');
        return;
      }
      store.staffRole = 'Doctor';
      store.staffEmail = email.text.trim();
      store.selectedClinicId = match.first.id;
    } else {
      if (code.text.trim().isEmpty) {
        showMessage(context, 'Enter your clinic invitation code.');
        return;
      }
      final match = store.clinics.where((c) =>
          c.inviteCode.toLowerCase() == code.text.trim().toUpperCase());
      if (match.isEmpty) {
        showMessage(context, 'Invitation code not found.');
        return;
      }
      store.staffRole = 'Receptionist';
      store.staffEmail = email.text.trim();
      store.selectedClinicId = match.first.id;
      store.receptionistClinic[email.text.trim().toLowerCase()] =
          match.first.id;
    }
    store.notifyChanged();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const StaffDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Staff Login')),
        body: FormColumn(
          children: [
            const PageTitle('Login to your clinic portal'),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Doctor', label: Text('Doctor')),
                ButtonSegment(
                    value: 'Receptionist', label: Text('Receptionist')),
              ],
              selected: {role},
              onSelectionChanged: (v) => setState(() => role = v.first),
            ),
            const SizedBox(height: 16),
            LabeledField(
                controller: email,
                label: role == 'Doctor'
                    ? 'Doctor email address'
                    : 'Receptionist email address',
                type: TextInputType.emailAddress),
            if (role == 'Receptionist')
              LabeledField(
                  controller: code,
                  label: 'Clinic invitation code'),
            FilledButton(
                onPressed: login, child: const Text('Login')),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const StaffCreateChoicePage()),
              ),
              child: const Text('Create a new account'),
            ),
            const InfoCard(
                text:
                    'Demo login: doctor uses the email used during clinic creation. Receptionist uses an email and the invitation code from the doctor. No password authentication is connected yet.'),
          ],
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
  final name = TextEditingController();
  final email = TextEditingController();
  final code = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    code.dispose();
    super.dispose();
  }

  void joinClinic() {
    final store = DemoStore.instance;
    if (name.text.trim().isEmpty ||
        email.text.trim().isEmpty ||
        code.text.trim().isEmpty) {
      showMessage(context, 'Enter your name, email and clinic code.');
      return;
    }
    final match = store.clinics.where((c) =>
        c.inviteCode.toLowerCase() == code.text.trim().toLowerCase());
    if (match.isEmpty) {
      showMessage(context, 'That clinic code is not valid in this demo.');
      return;
    }
    store.staffRole = 'Receptionist';
    store.staffEmail = email.text.trim();
    store.selectedClinicId = match.first.id;
    store.receptionistClinic[email.text.trim().toLowerCase()] =
        match.first.id;
    store.notifyChanged();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const StaffDashboard()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Receptionist registration')),
        body: FormColumn(
          children: [
            const PageTitle('Join a clinic as receptionist'),
            LabeledField(controller: name, label: 'Full name'),
            LabeledField(
                controller: email,
                label: 'Email address',
                type: TextInputType.emailAddress),
            LabeledField(
                controller: code, label: 'Doctor-provided clinic code'),
            const InfoCard(
                text:
                    'The doctor must first create the clinic and share its invitation code with you. You will be linked to that clinic.'),
            FilledButton(
                onPressed: joinClinic,
                child: const Text('Create receptionist account')),
          ],
        ),
      );
}

class StaffDashboard extends StatefulWidget {
  const StaffDashboard({super.key});
  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard> {
  final store = DemoStore.instance;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final role = store.staffRole ?? 'Doctor';
          final isDoctor = role == 'Doctor';
          final assignedId = store.selectedClinicId;
          final clinic = assignedId == null ? null : store.clinicById(assignedId);
          if (clinic == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Staff Portal')),
              body: const Center(
                  child: Text('No clinic is linked to this account.')),
            );
          }
          final visits = store.visitsFor(clinic.id);
          final active = store.activeCount(clinic.id);
          final completed =
              visits.where((v) => v.status == VisitStatus.completed).length;
          return Scaffold(
            appBar: AppBar(
              title: Text('$role Dashboard'),
              actions: [
                IconButton(
                  tooltip: 'Logout',
                  onPressed: () {
                    store.staffRole = null;
                    store.staffEmail = null;
                    store.selectedClinicId = null;
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const WebsiteEntry()),
                      (_) => false,
                    );
                  },
                  icon: const Icon(Icons.logout),
                )
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text('Welcome, ${clinic.doctorName}',
                    style: Theme.of(context).textTheme.headlineSmall),
                Text(clinic.clinicName),
                Text(clinic.address),
                Text(clinic.timings),
                const SizedBox(height: 16),
                if (isDoctor) ...[
                  const SectionLabel('Doctor controls'),
                  InfoCard(text: 'Receptionist invitation code: ${clinic.inviteCode}'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Clinic queue is active'),
                    subtitle: Text(clinic.isWithinConsultationHours
                        ? 'Current time is within the listed clinic hours.'
                        : 'Current time is outside the listed clinic hours.'),
                    value: clinic.queueEnabled,
                    onChanged: (value) {
                      clinic.queueEnabled = value;
                      store.notifyChanged();
                    },
                  ),
                  const Text(
                    'Queue booking is enabled only when the clinic is within its listed timings and the doctor has activated the queue.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SummaryCard(label: 'Active tokens', value: '$active'),
                    SummaryCard(
                        label: 'Completed consultations',
                        value: '$completed'),
                    SummaryCard(
                        label: 'Total visits today',
                        value:
                            '${visits.where((v) => v.createdAt.day == DateTime.now().day && v.createdAt.month == DateTime.now().month && v.createdAt.year == DateTime.now().year).length}'),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text('Patient queue',
                          style: Theme.of(context).textTheme.titleLarge),
                    ),
                    FilledButton(
                      onPressed: clinic.queueEnabled &&
                              clinic.isWithinConsultationHours &&
                              visits.any((v) => v.status == VisitStatus.waiting)
                          ? () => callNext(clinic.id)
                          : null,
                      child: const Text('Call next'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (visits.isEmpty)
                  const InfoCard(
                      text:
                          'No patients have booked tokens or been added as walk-ins yet.'),
                ...visits.map((visit) => StaffVisitCard(
                      visit: visit,
                      isDoctor: isDoctor,
                      clinic: clinic,
                    )),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => addWalkIn(context, clinic.id),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add walk-in patient (name only)'),
                ),
                if (isDoctor) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => showClinicProfile(context, clinic),
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('View clinic profile'),
                  ),
                ],
                const SizedBox(height: 20),
                InfoCard(
                    text: isDoctor
                        ? 'Doctor access: manage queue, call patients and complete consultations. Actual prescriptions and medical records are not included in this demo.'
                        : 'Receptionist access: add walk-in patients, assign tokens, call patients and mark consultation status. Prescribing and clinical record controls are not available to receptionists.'),
              ],
            ),
          );
        },
      );

  void callNext(String clinicId) {
    final waiting = store
        .visitsFor(clinicId)
        .where((v) => v.status == VisitStatus.waiting)
        .toList();
    if (waiting.isNotEmpty) {
      waiting.first.status = VisitStatus.called;
      store.notifyChanged();
    }
  }

  Future<void> addWalkIn(BuildContext context, String clinicId) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add walk-in patient'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Patient name',
            hintText: 'Only name is required',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Assign token')),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      store.addWalkIn(name, clinicId);
    }
  }

  void showClinicProfile(BuildContext context, Clinic clinic) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(clinic.clinicName),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (clinic.profilePhoto.isNotEmpty)
                NetworkPhoto(url: clinic.profilePhoto, height: 100),
              if (clinic.clinicPhoto.isNotEmpty)
                NetworkPhoto(url: clinic.clinicPhoto, height: 120),
              Text(clinic.doctorName),
              Text(clinic.speciality),
              Text(clinic.address),
              Text(clinic.phone),
              Text(clinic.email),
              Text(clinic.timings),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'))
        ],
      ),
    );
  }
}

class StaffVisitCard extends StatelessWidget {
  const StaffVisitCard({
    super.key,
    required this.visit,
    required this.isDoctor,
    required this.clinic,
  });
  final Visit visit;
  final bool isDoctor;
  final Clinic clinic;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text('${visit.token}')),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(visit.patientName,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(visit.registeredPatient
                          ? 'App patient'
                          : 'Walk-in patient • name-only record'),
                    ],
                  ),
                ),
                Chip(
                  label: Text(statusLabel(visit.status)),
                  labelStyle: TextStyle(color: statusColour(visit.status)),
                ),
              ],
            ),
            if (visit.status == VisitStatus.waiting)
              Text('Estimated waiting time: ${store.estimatedWait(visit)} min'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (visit.status == VisitStatus.waiting)
                  OutlinedButton(
                    onPressed: () {
                      visit.status = VisitStatus.called;
                      store.notifyChanged();
                    },
                    child: const Text('Call patient'),
                  ),
                if (visit.status == VisitStatus.called)
                  FilledButton(
                    onPressed: () {
                      visit.status = VisitStatus.completed;
                      store.notifyChanged();
                    },
                    child: const Text('Mark consultation completed'),
                  ),
                if (visit.status == VisitStatus.waiting ||
                    visit.status == VisitStatus.called)
                  TextButton(
                    onPressed: () {
                      visit.status = VisitStatus.skipped;
                      store.notifyChanged();
                    },
                    child: const Text('Mark skipped'),
                  ),
                if (visit.status == VisitStatus.skipped)
                  TextButton(
                    onPressed: () {
                      visit.status = VisitStatus.waiting;
                      store.notifyChanged();
                    },
                    child: const Text('Rejoin queue'),
                  ),
              ],
            ),
            if (isDoctor && visit.status == VisitStatus.completed)
              const Text('Doctor: consultation marked complete.'),
          ],
        ),
      ),
    );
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
