// ignore_for_file: file_names

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ClinicPrototypeApp());

/// One Flutter codebase:
/// - Android/iOS: patient-facing interface
/// - Web: doctor/receptionist-facing interface
///
/// This prototype stores data in memory only. Restarting the app clears it.
/// Firebase authentication, Firestore sync and push notifications can be added
/// in the next development stage.

class ClinicPrototypeApp extends StatelessWidget {
  const ClinicPrototypeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clinic Management Prototype',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF087F8C),
        scaffoldBackgroundColor: const Color(0xFFF5F8FA),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: kIsWeb ? const StaffPortal() : const PatientApp(),
    );
  }
}

enum VisitStatus { waiting, called, completed, skipped }

class Clinic {
  Clinic({
    required this.id,
    required this.name,
    required this.address,
    required this.doctor,
    required this.speciality,
    required this.hours,
    this.rating = 4.5,
    this.averageMinutes = 10,
  });

  final String id;
  final String name;
  final String address;
  final String doctor;
  final String speciality;
  final String hours;
  final double rating;
  final int averageMinutes;
}

class Visit {
  Visit({
    required this.id,
    required this.patientName,
    required this.clinicId,
    required this.doctorName,
    required this.token,
    required this.createdAt,
    this.registeredPatient = false,
    this.status = VisitStatus.waiting,
  });

  final String id;
  final String patientName;
  final String clinicId;
  final String doctorName;
  final int token;
  final DateTime createdAt;
  final bool registeredPatient;
  VisitStatus status;
}

class DemoStore extends ChangeNotifier {
  DemoStore._() {
    visits.addAll([
      Visit(
        id: 'v1',
        patientName: 'Aarav Mehta',
        clinicId: 'c1',
        doctorName: 'Dr. Ananya Shah',
        token: 1,
        createdAt: DateTime.now().subtract(const Duration(minutes: 48)),
        registeredPatient: true,
        status: VisitStatus.completed,
      ),
      Visit(
        id: 'v2',
        patientName: 'Priya Nair',
        clinicId: 'c1',
        doctorName: 'Dr. Ananya Shah',
        token: 2,
        createdAt: DateTime.now().subtract(const Duration(minutes: 35)),
        registeredPatient: true,
        status: VisitStatus.called,
      ),
      Visit(
        id: 'v3',
        patientName: 'Rahul Sharma',
        clinicId: 'c1',
        doctorName: 'Dr. Ananya Shah',
        token: 3,
        createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
        status: VisitStatus.waiting,
      ),
      Visit(
        id: 'v4',
        patientName: 'Neha Patil',
        clinicId: 'c1',
        doctorName: 'Dr. Ananya Shah',
        token: 4,
        createdAt: DateTime.now().subtract(const Duration(minutes: 8)),
        status: VisitStatus.waiting,
        registeredPatient: true,
      ),
      Visit(
        id: 'v5',
        patientName: 'Imran Khan',
        clinicId: 'c2',
        doctorName: 'Dr. Rohan Desai',
        token: 1,
        createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
        status: VisitStatus.waiting,
      ),
    ]);
  }

  static final DemoStore instance = DemoStore._();

  final List<Clinic> clinics = [
    Clinic(
      id: 'c1',
      name: 'City Care Clinic',
      address: 'Sion, Mumbai',
      doctor: 'Dr. Ananya Shah',
      speciality: 'General Physician',
      hours: 'Mon–Sat • 6:00 PM–9:00 PM',
      rating: 4.8,
      averageMinutes: 10,
    ),
    Clinic(
      id: 'c2',
      name: 'Healthy Life Clinic',
      address: 'Matunga, Mumbai',
      doctor: 'Dr. Rohan Desai',
      speciality: 'Family Physician',
      hours: 'Mon–Sat • 5:00 PM–8:00 PM',
      rating: 4.6,
      averageMinutes: 12,
    ),
    Clinic(
      id: 'c3',
      name: 'Wellness Medical Centre',
      address: 'Dadar, Mumbai',
      doctor: 'Dr. Meera Kulkarni',
      speciality: 'Paediatrics',
      hours: 'Mon–Fri • 4:00 PM–8:00 PM',
      rating: 4.7,
      averageMinutes: 15,
    ),
  ];

  final List<Visit> visits = [];
  final Map<String, int> nextToken = {'c1': 5, 'c2': 2, 'c3': 1};
  final Map<String, int> averageDurations = {'c1': 10, 'c2': 12, 'c3': 15};
  String? signedInPatientName;
  String? signedInPatientEmail;

  Clinic clinicById(String id) => clinics.firstWhere((c) => c.id == id);

  List<Visit> forClinic(String clinicId) {
    final result = visits.where((v) => v.clinicId == clinicId).toList();
    result.sort((a, b) => a.token.compareTo(b.token));
    return result;
  }

  List<Visit> forPatient(String name) => visits
      .where((v) => v.patientName.toLowerCase() == name.toLowerCase())
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int waitingCount(String clinicId) => visits
      .where((v) =>
          v.clinicId == clinicId &&
          (v.status == VisitStatus.waiting || v.status == VisitStatus.called))
      .length;

  int estimatedWait(Visit visit) {
    final clinicVisits = forClinic(visit.clinicId);
    final ahead = clinicVisits.where((v) =>
        v.token < visit.token &&
        (v.status == VisitStatus.waiting || v.status == VisitStatus.called));
    return ahead.length * (averageDurations[visit.clinicId] ?? 10);
  }

  Visit book({
    required String name,
    required String clinicId,
    required bool registered,
  }) {
    final clinic = clinicById(clinicId);
    final token = nextToken[clinicId] ?? 1;
    nextToken[clinicId] = token + 1;
    final visit = Visit(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      patientName: name.trim(),
      clinicId: clinicId,
      doctorName: clinic.doctor,
      token: token,
      createdAt: DateTime.now(),
      registeredPatient: registered,
    );
    visits.add(visit);
    notifyListeners();
    return visit;
  }

  void callNext(String clinicId) {
    final waiting = forClinic(clinicId)
        .where((v) => v.status == VisitStatus.waiting)
        .toList();
    if (waiting.isNotEmpty) {
      waiting.first.status = VisitStatus.called;
      notifyListeners();
    }
  }

  void updateStatus(Visit visit, VisitStatus status) {
    visit.status = status;
    notifyListeners();
  }

  void addWalkIn({
    required String name,
    required String clinicId,
  }) {
    if (name.trim().isEmpty) return;
    book(name: name, clinicId: clinicId, registered: false);
  }

  void setAverage(String clinicId, int minutes) {
    averageDurations[clinicId] = minutes;
    notifyListeners();
  }

  void notifyChanged() => notifyListeners();
}

String statusText(VisitStatus status) {
  switch (status) {
    case VisitStatus.waiting:
      return 'Waiting';
    case VisitStatus.called:
      return 'Your turn';
    case VisitStatus.completed:
      return 'Completed';
    case VisitStatus.skipped:
      return 'Skipped';
  }
}

Color statusColor(VisitStatus status) {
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

class PatientApp extends StatefulWidget {
  const PatientApp({super.key});

  @override
  State<PatientApp> createState() => _PatientAppState();
}

class _PatientAppState extends State<PatientApp> {
  int tab = 0;
  final store = DemoStore.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final pages = [
          PatientHome(onBrowse: () => setState(() => tab = 1)),
          ClinicDirectory(onBooked: () => setState(() => tab = 2)),
          PatientBookings(),
          PatientProfile(onSignedIn: () => setState(() {})),
        ];
        return Scaffold(
          appBar: AppBar(
            title: const Text('My Clinic'),
            actions: [
              IconButton(
                tooltip: 'Profile',
                onPressed: () => setState(() => tab = 3),
                icon: const Icon(Icons.account_circle_outlined),
              ),
            ],
          ),
          body: SafeArea(child: pages[tab]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (value) => setState(() => tab = value),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined), label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.local_hospital_outlined), label: 'Clinics'),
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

class PatientHome extends StatelessWidget {
  const PatientHome({super.key, required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final name = store.signedInPatientName;
    final myVisits = name == null ? <Visit>[] : store.forPatient(name);
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          name == null ? 'Welcome to your healthcare companion' : 'Hello, $name',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Find a clinic, book a token and follow your visit status without waiting in a physical line.',
        ),
        const SizedBox(height: 20),
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.calendar_month, size: 34),
                const SizedBox(height: 12),
                Text('Plan your clinic visit',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const Text('Explore nearby demo clinics and reserve a token.'),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onBrowse,
                  icon: const Icon(Icons.search),
                  label: const Text('Find clinics'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeading('Available clinics'),
        ...store.clinics.take(3).map((clinic) => ClinicCard(
              clinic: clinic,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingPage(clinic: clinic),
                ),
              ),
            )),
        if (myVisits.isNotEmpty) ...[
          const SizedBox(height: 12),
          const SectionHeading('Your recent booking'),
          VisitCard(visit: myVisits.first),
        ],
        const SizedBox(height: 20),
        const InfoBanner(
          text:
              'Prototype notice: clinic listings and queue information shown here are sample data, not verified live medical services.',
        ),
      ],
    );
  }
}

class ClinicDirectory extends StatelessWidget {
  const ClinicDirectory({super.key, required this.onBooked});
  final VoidCallback onBooked;

  @override
  Widget build(BuildContext context) {
    final clinics = DemoStore.instance.clinics;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionHeading('Find a doctor or clinic'),
        const Text('Choose a clinic to view details and book a token.'),
        const SizedBox(height: 12),
        ...clinics.map((clinic) => ClinicCard(
              clinic: clinic,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingPage(clinic: clinic),
                ),
              ),
            )),
      ],
    );
  }
}

class ClinicCard extends StatelessWidget {
  const ClinicCard({super.key, required this.clinic, required this.onTap});
  final Clinic clinic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: const Icon(Icons.local_hospital),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(clinic.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      Text(clinic.address),
                    ],
                  ),
                ),
                const Icon(Icons.star, color: Colors.amber, size: 18),
                Text(clinic.rating.toStringAsFixed(1)),
              ],
            ),
            const Divider(height: 22),
            Text(clinic.doctor,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${clinic.speciality} • ${clinic.hours}'),
            const SizedBox(height: 8),
            Text('${store.waitingCount(clinic.id)} active tokens • '
                'Approx. ${store.averageDurations[clinic.id] ?? clinic.averageMinutes} min/patient'),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: onTap,
                child: const Text('View and book'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookingPage extends StatefulWidget {
  const BookingPage({super.key, required this.clinic});
  final Clinic clinic;

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  final nameController = TextEditingController();
  bool useProfile = true;

  @override
  void initState() {
    super.initState();
    nameController.text = DemoStore.instance.signedInPatientName ?? '';
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  void submit() {
    final store = DemoStore.instance;
    final name = useProfile ? store.signedInPatientName : nameController.text;
    if (name == null || name.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name first.')),
      );
      return;
    }
    final visit = store.book(
      name: name,
      clinicId: widget.clinic.id,
      registered: useProfile && store.signedInPatientName != null,
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => BookingConfirmation(visit: visit)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final hasProfile = store.signedInPatientName != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Book a token')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(widget.clinic.name,
              style: Theme.of(context).textTheme.headlineSmall),
          Text('${widget.clinic.doctor} • ${widget.clinic.speciality}'),
          const SizedBox(height: 8),
          Text(widget.clinic.address),
          Text(widget.clinic.hours),
          const SizedBox(height: 20),
          const SectionHeading('Patient details'),
          if (hasProfile)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use my registered profile'),
              subtitle: Text(store.signedInPatientName!),
              value: useProfile,
              onChanged: (value) => setState(() => useProfile = value),
            ),
          if (!useProfile || !hasProfile) ...[
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Patient full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'For this prototype, a name is enough to create a demo booking. A secure account and verified patient profile will be added with Firebase.',
              style: TextStyle(fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: submit,
            icon: const Icon(Icons.confirmation_number),
            label: const Text('Confirm token booking'),
          ),
          const SizedBox(height: 12),
          const InfoBanner(
            text:
                'This is a demonstration booking. Confirm clinic availability directly with the clinic before relying on a real appointment.',
          ),
        ],
      ),
    );
  }
}

class BookingConfirmation extends StatelessWidget {
  const BookingConfirmation({super.key, required this.visit});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final clinic = DemoStore.instance.clinicById(visit.clinicId);
    return Scaffold(
      appBar: AppBar(title: const Text('Booking confirmed')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 68),
              const SizedBox(height: 12),
              Text('Token ${visit.token}',
                  style: Theme.of(context).textTheme.displaySmall),
              Text(clinic.name,
                  style: Theme.of(context).textTheme.titleLarge),
              Text(visit.patientName),
              const SizedBox(height: 10),
              Text('Estimated wait: ${DemoStore.instance.estimatedWait(visit)} minutes'),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Go to home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientBookings extends StatelessWidget {
  const PatientBookings({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    final name = store.signedInPatientName;
    final visits = name == null ? <Visit>[] : store.forPatient(name);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionHeading('My tokens and visit history'),
        if (name == null)
          const InfoBanner(
            text:
                'Sign in or create a demo profile from the Profile tab to see bookings linked to your name. Walk-in records are managed by clinic staff.',
          ),
        if (visits.isEmpty && name != null)
          const Text('No bookings yet. Explore clinics to book your first token.'),
        ...visits.map((visit) => VisitCard(visit: visit)),
      ],
    );
  }
}

class PatientProfile extends StatefulWidget {
  const PatientProfile({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;

  @override
  State<PatientProfile> createState() => _PatientProfileState();
}

class _PatientProfileState extends State<PatientProfile> {
  final name = TextEditingController();
  final email = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const SectionHeading('Patient profile'),
        if (store.signedInPatientName != null) ...[
          CircleAvatar(
            radius: 34,
            child: Text(store.signedInPatientName![0].toUpperCase(),
                style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(height: 12),
          Text(store.signedInPatientName!,
              style: Theme.of(context).textTheme.titleLarge),
          Text(store.signedInPatientEmail ?? ''),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              store.signedInPatientName = null;
              store.signedInPatientEmail = null;
              store.notifyChanged();
              setState(() {});
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out of demo profile'),
          ),
        ] else ...[
          const Text(
              'Create a temporary demo profile. This is not real authentication yet.'),
          const SizedBox(height: 14),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email address'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter your name.')),
                );
                return;
              }
              store.signedInPatientName = name.text.trim();
              store.signedInPatientEmail = email.text.trim();
              store.notifyChanged();
              widget.onSignedIn();
              setState(() {});
            },
            child: const Text('Create demo profile'),
          ),
        ],
        const SizedBox(height: 24),
        const InfoBanner(
          text:
              'Real sign-in, permanent patient IDs, account recovery and protected records require Firebase Authentication and Firestore. Do not enter sensitive medical information in this demo.',
        ),
      ],
    );
  }
}

class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final clinic = DemoStore.instance.clinicById(visit.clinicId);
    final wait = DemoStore.instance.estimatedWait(visit);
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('${visit.token}')),
        title: Text('${visit.patientName} • Token ${visit.token}'),
        subtitle: Text('${clinic.name}\n${visit.doctorName}\n'
            '${statusText(visit.status)}'
            '${visit.status == VisitStatus.waiting ? ' • Approx. $wait min wait' : ''}'),
        isThreeLine: true,
        trailing: Icon(Icons.circle, color: statusColor(visit.status), size: 13),
      ),
    );
  }
}

class StaffPortal extends StatefulWidget {
  const StaffPortal({super.key});

  @override
  State<StaffPortal> createState() => _StaffPortalState();
}

class _StaffPortalState extends State<StaffPortal> {
  String selectedClinicId = 'c1';
  String staffRole = 'Doctor';
  final store = DemoStore.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final clinic = store.clinicById(selectedClinicId);
        final visits = store.forClinic(selectedClinicId);
        final active = visits
            .where((v) =>
                v.status == VisitStatus.waiting ||
                v.status == VisitStatus.called)
            .length;
        final completed =
            visits.where((v) => v.status == VisitStatus.completed).length;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Clinic Staff Portal'),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: DropdownButton<String>(
                    value: staffRole,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'Doctor', child: Text('Doctor')),
                      DropdownMenuItem(
                          value: 'Receptionist', child: Text('Receptionist')),
                    ],
                    onChanged: (value) =>
                        setState(() => staffRole = value ?? 'Doctor'),
                  ),
                ),
              ),
            ],
          ),
          body: Row(
            children: [
              if (MediaQuery.of(context).size.width > 760)
                NavigationRail(
                  selectedIndex: 0,
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        label: Text('Dashboard')),
                    NavigationRailDestination(
                        icon: Icon(Icons.people_outline),
                        label: Text('Patients')),
                  ],
                  onDestinationSelected: (_) {},
                ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.all(
                      MediaQuery.of(context).size.width > 760 ? 28 : 16),
                  children: [
                    Text('Good day, $staffRole',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const Text(
                        'Manage the clinic queue and patient visits. Demo workspace only.'),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: selectedClinicId,
                      decoration:
                          const InputDecoration(labelText: 'Select clinic'),
                      items: store.clinics
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                      onChanged: (value) =>
                          setState(() => selectedClinicId = value ?? 'c1'),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        MetricCard(
                            title: 'Active tokens',
                            value: '$active',
                            icon: Icons.groups_outlined),
                        MetricCard(
                            title: 'Completed visits',
                            value: '$completed',
                            icon: Icons.task_alt),
                        MetricCard(
                            title: 'Avg. minutes / patient',
                            value: '${store.averageDurations[selectedClinicId]}',
                            icon: Icons.schedule),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Live patient queue',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        FilledButton.icon(
                          onPressed: store.waitingCount(selectedClinicId) == 0
                              ? null
                              : () => store.callNext(selectedClinicId),
                          icon: const Icon(Icons.campaign_outlined),
                          label: const Text('Call next'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(clinic.name,
                                style: Theme.of(context).textTheme.titleMedium),
                            Text('${clinic.doctor} • ${clinic.address}'),
                            const SizedBox(height: 10),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              children: [
                                const Text('Wait estimate'),
                                DropdownButton<int>(
                                  value: store.averageDurations[selectedClinicId],
                                  items: [5, 10, 12, 15, 20]
                                      .map((m) => DropdownMenuItem(
                                            value: m,
                                            child: Text('$m min'),
                                          ))
                                      .toList(),
                                  onChanged: staffRole == 'Doctor'
                                      ? (m) {
                                          if (m != null) {
                                            store.setAverage(
                                                selectedClinicId, m);
                                          }
                                        }
                                      : null,
                                ),
                                const Text('(demo average per patient)',
                                    style: TextStyle(fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => showWalkInDialog(context),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Add walk-in patient'),
                    ),
                    const SizedBox(height: 12),
                    if (visits.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No visits for this clinic yet.'),
                      ),
                    ...visits.map((visit) => StaffVisitTile(
                          visit: visit,
                          canEditClinical: staffRole == 'Doctor',
                        )),
                    const SizedBox(height: 20),
                    if (staffRole == 'Doctor')
                      const InfoBanner(
                        text:
                            'Doctor-only clinical notes, diagnosis and prescriptions are intentionally not included in this prototype. They need secure patient consent, access controls and a proper medical-record workflow.',
                      )
                    else
                      const InfoBanner(
                        text:
                            'Receptionist demo access: add walk-ins and manage queue status. Clinical records and prescriptions are reserved for authorised doctors.',
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> showWalkInDialog(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add walk-in patient'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Patient name',
            hintText: 'Enter name only',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Assign token'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      store.addWalkIn(name: name, clinicId: selectedClinicId);
    }
  }
}

class StaffVisitTile extends StatelessWidget {
  const StaffVisitTile({
    super.key,
    required this.visit,
    required this.canEditClinical,
  });

  final Visit visit;
  final bool canEditClinical;

  @override
  Widget build(BuildContext context) {
    final store = DemoStore.instance;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(child: Text('${visit.token}')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(visit.patientName,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(visit.registeredPatient
                          ? 'Registered app patient'
                          : 'Walk-in • name-only entry'),
                    ],
                  ),
                ),
                Chip(
                  label: Text(statusText(visit.status)),
                  side: BorderSide.none,
                  backgroundColor:
                      statusColor(visit.status).withValues(alpha: .12),
                  labelStyle: TextStyle(color: statusColor(visit.status)),
                ),
              ],
            ),
            if (visit.status == VisitStatus.waiting)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'Estimated wait: ${store.estimatedWait(visit)} minutes'),
              ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                if (visit.status == VisitStatus.waiting)
                  OutlinedButton(
                    onPressed: () =>
                        store.updateStatus(visit, VisitStatus.called),
                    child: const Text('Call patient'),
                  ),
                if (visit.status == VisitStatus.called)
                  FilledButton(
                    onPressed: () =>
                        store.updateStatus(visit, VisitStatus.completed),
                    child: const Text('Complete visit'),
                  ),
                if (visit.status == VisitStatus.waiting ||
                    visit.status == VisitStatus.called)
                  TextButton(
                    onPressed: () =>
                        store.updateStatus(visit, VisitStatus.skipped),
                    child: const Text('Mark skipped'),
                  ),
                if (visit.status == VisitStatus.skipped)
                  TextButton(
                    onPressed: () =>
                        store.updateStatus(visit, VisitStatus.waiting),
                    child: const Text('Rejoin queue'),
                  ),
                if (visit.status == VisitStatus.completed && canEditClinical)
                  const Text('Consultation completed'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 10),
              Text(value,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text(title),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      );
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
