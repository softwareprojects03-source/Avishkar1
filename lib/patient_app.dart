import 'package:flutter/material.dart';
import 'shared.dart';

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
