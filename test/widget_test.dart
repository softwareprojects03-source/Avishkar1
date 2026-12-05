import 'package:flutter_test/flutter_test.dart';
import 'package:swasthnic/shared.dart';

Clinic _createTestClinic(DemoStore store) {
  final suffix = DateTime.now().microsecondsSinceEpoch.toString();
  return store.createClinic(
    doctorName: 'Dr. Queue Test',
    clinicName: 'Queue Test Clinic $suffix',
    speciality: 'General Physician',
    address: 'Test address',
    phone: '0000000000',
    email: 'queue-test-$suffix@example.com',
    profilePhoto: '',
    clinicPhoto: '',
    morningStart: '09:00',
    morningEnd: '12:00',
    eveningStart: '16:00',
    eveningEnd: '20:00',
  );
}

void main() {
  late DemoStore store;

  setUp(() {
    store = DemoStore.forTesting();
  });

  test('simultaneous booking requests receive unique ordered tokens', () async {
    final clinic = _createTestClinic(store);
    final visits = await Future.wait([
      store.book(
        name: 'First request',
        clinicId: clinic.id,
        email: 'first@example.com',
        phone: '1111111111',
        registered: true,
      ),
      store.book(
        name: 'Second request',
        clinicId: clinic.id,
        email: 'second@example.com',
        phone: '2222222222',
        registered: true,
      ),
    ]);

    expect(visits.map((visit) => visit.token), [1, 2]);
    expect(visits.map((visit) => visit.id).toSet(), hasLength(2));
  });

  test('walk-ins and online bookings share one increasing sequence', () async {
    final clinic = _createTestClinic(store);
    await store.addWalkIn('Walk-in patient', clinic.id);
    final onlineVisit = await store.book(
      name: 'Online patient',
      clinicId: clinic.id,
      email: 'online@example.com',
      phone: '3333333333',
      registered: true,
    );

    expect(store.visitsFor(clinic.id).map((visit) => visit.token), [1, 2]);
    expect(onlineVisit.token, 2);
  });

  test('completed visits appear in patient visit history', () async {
    final clinic = _createTestClinic(store);
    const patientEmail = 'returning-patient@example.com';
    final visit = await store.book(
      name: 'Returning patient',
      clinicId: clinic.id,
      email: patientEmail,
      phone: '4444444444',
      registered: true,
    );
    store.patientEmail = patientEmail;
    store.completeVisit(visit);

    expect(store.patientVisits(), contains(visit));
    expect(
      store.patientHistoryForClinic(email: patientEmail, clinicId: clinic.id),
      contains(visit),
    );
    expect(visit.completedAt, isNotNull);
    expect(visit.status, VisitStatus.completed);
  });

  test('active token is shown again only after completion', () async {
    final clinic = _createTestClinic(store);
    const patientEmail = 'active-token@example.com';
    final firstVisit = await store.book(
      name: 'Active patient',
      clinicId: clinic.id,
      email: patientEmail,
      phone: '5555555555',
      registered: true,
    );

    expect(
      store.activePatientVisitForClinic(
        email: patientEmail,
        clinicId: clinic.id,
      ),
      same(firstVisit),
    );
    await expectLater(
      store.book(
        name: 'Active patient',
        clinicId: clinic.id,
        email: patientEmail,
        phone: '5555555555',
        registered: true,
      ),
      throwsStateError,
    );

    store.completeVisit(firstVisit);
    expect(
      store.activePatientVisitForClinic(
        email: patientEmail,
        clinicId: clinic.id,
      ),
      isNull,
    );
    final nextVisit = await store.book(
      name: 'Active patient',
      clinicId: clinic.id,
      email: patientEmail,
      phone: '5555555555',
      registered: true,
    );
    expect(nextVisit.token, firstVisit.token + 1);
  });

  test('live ETA uses remaining consultation time after completion', () async {
    final clinic = _createTestClinic(store);
    final first = await store.book(
      name: 'First',
      clinicId: clinic.id,
      email: 'first-live@example.com',
      phone: '',
      registered: true,
    );
    final second = await store.book(
      name: 'Second',
      clinicId: clinic.id,
      email: 'second-live@example.com',
      phone: '',
      registered: true,
    );
    final third = await store.book(
      name: 'Third',
      clinicId: clinic.id,
      email: 'third-live@example.com',
      phone: '',
      registered: true,
    );
    first.status = VisitStatus.called;
    first.calledAt = DateTime.now().subtract(const Duration(minutes: 7));

    expect(store.estimatedWait(first), 3);
    expect(store.estimatedWait(second), 3);
    expect(store.estimatedWait(third), 13);

    store.patientEmail = 'second-live@example.com';
    store.completeVisit(first);
    expect(store.estimatedWait(second), 0);
    expect(store.estimatedWait(third), 7);
    expect(
      store
          .patientNotices()
          .where((notice) => notice.message.contains('Token #'))
          .isNotEmpty,
      isTrue,
    );
  });

  test('doctor schedule supports Sunday morning-only hours', () {
    final clinic = _createTestClinic(store);
    clinic.weeklySchedule[DateTime.sunday] = ClinicDaySchedule(
      morningStart: '09:00',
      morningEnd: '12:00',
    );

    expect(clinic.weeklySchedule[DateTime.sunday]!.eveningStart, isNull);
    expect(clinic.weeklySchedule[DateTime.sunday]!.label, 'AM 09:00–12:00');
  });
}
