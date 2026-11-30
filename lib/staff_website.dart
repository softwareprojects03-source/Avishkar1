import 'package:flutter/material.dart';
import 'shared.dart';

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
