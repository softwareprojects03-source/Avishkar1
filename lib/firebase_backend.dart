import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Firebase access boundary for authentication and clinic data.
/// Passwords are handled only by Firebase Authentication and are never stored
/// in Firestore or in the app's local models.
class FirebaseBackend {
  FirebaseBackend._();
  static final FirebaseBackend instance = FirebaseBackend._();

  final FirebaseAuth auth = FirebaseAuth.instance;
  final FirebaseFirestore db = FirebaseFirestore.instance;
  // Cloudinary unsigned-upload configuration. No Firebase Cloud Function is required.
  static const String _cloudinaryCloudName = 'bgysyxj2';
  static const String _cloudinaryUploadPreset = 'avishkar1_clinic';
  bool _googleInitialized = false;

  Future<void> initialize() async {
    await db.enableNetwork();
  }

  User? get currentUser => auth.currentUser;

  Future<UserCredential> register({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String role,
  }) async {
    final credential = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user!.updateDisplayName(name.trim());
    try {
      await db.collection('users').doc(credential.user!.uid).set({
        'uid': credential.user!.uid,
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        // Doctor/receptionist privileges come from clinic ownership/membership,
        // never from a role string supplied by the client.
        'accountType': role == 'Patient' ? 'patient' : 'staff_pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      await credential.user?.delete();
      rethrow;
    }
    return credential;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) =>
      auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> sendPasswordReset(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  Future<UserCredential> signInWithGoogle() async {
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      return auth.signInWithPopup(provider);
    }
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final tokens = account.authentication;
    final credential = GoogleAuthProvider.credential(idToken: tokens.idToken);
    return auth.signInWithCredential(credential);
  }

  Future<UserCredential> beginGoogleAccountSelection() => signInWithGoogle();

  Future<void> saveGoogleProfile({
    required String role,
    required String name,
    required String phone,
  }) async {
    final user = currentUser;
    if (user == null ||
        !user.providerData.any((provider) => provider.providerId == 'google.com')) {
      throw StateError('Select a Google account first.');
    }
    await user.updateDisplayName(name.trim());
    final isPatient = role == 'Patient';
    await db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email?.trim().toLowerCase() ?? '',
      'phone': phone.trim(),
      'accountType': isPatient ? 'patient' : 'staff_pending',
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<String> uploadImageDataUrl({
    required String dataUrl,
    required String imageType,
    String? clinicId,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required to upload images.');
    // The upload preset must be configured as UNSIGNED in Cloudinary.
    // Keep the existing method signature so callers do not need changes.
    final parts = dataUrl.split(',');
    if (parts.length != 2 || !parts.first.startsWith('data:image/')) {
      throw StateError('The selected image could not be read.');
    }
    final bytes = base64Decode(parts[1]);
    if (bytes.length > 5 * 1024 * 1024) {
      throw StateError('Choose an image smaller than 5 MB.');
    }
    final extension = parts.first.split('/').last.split(';').first;
    final request = http.MultipartRequest(
      'POST',
      Uri.https(
        'api.cloudinary.com',
        '/v1_1/$_cloudinaryCloudName/image/upload',
      ),
    )
      ..fields.addAll({
        'upload_preset': _cloudinaryUploadPreset,
        'folder': 'swasthnic/${user.uid}',
        'context': 'image_type=$imageType',
      })
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: '$imageType.$extension',
      ));
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw StateError('Cloudinary returned an unreadable response (${response.statusCode}).');
    }
    final body = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = body['error'];
      final message = error is Map ? error['message'] : null;
      throw StateError('Cloudinary upload failed: ${message ?? response.statusCode}');
    }
    final url = body['secure_url'] as String?;
    if (url == null || !url.startsWith('https://')) {
      throw StateError('Cloudinary did not return a secure image URL.');
    }
    return url;
  }

  Future<void> savePatientProfile({
    required String name,
    required String phone,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    await db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email?.toLowerCase() ?? '',
      'phone': phone.trim(),
      'accountType': 'patient',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> saveClinic(
    String id,
    Map<String, Object?> data, {
    required String inviteCode,
  }) async {
    final user = currentUser;
    if (user == null)
      throw StateError('Sign in is required to create a clinic.');
    await db.collection('clinics').doc(id).set({
      ...data,
      'inviteCode': inviteCode.trim().toUpperCase(),
      'ownerUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final code = inviteCode;
    if (code.length != 6) {
      throw StateError('The clinic needs a valid six-character join code.');
    }
    await db.collection('clinicInvites').doc(code.toUpperCase()).set({
      'clinicId': id,
      'ownerUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await db.collection('users').doc(user.uid).set({
      'clinicId': id,
      'clinicInviteCode': code.toUpperCase(),
      'accountType': 'doctor',
    }, SetOptions(merge: true));
  }

  Future<void> updateClinicSettings(
    String clinicId,
    Map<String, Object?> data,
  ) => db.collection('clinics').doc(clinicId).update({
    'queueEnabled': data['queueEnabled'],
    'averageMinutes': data['averageMinutes'],
    'weeklySchedule': data['weeklySchedule'],
    'morningStart': data['morningStart'],
    'morningEnd': data['morningEnd'],
    'eveningStart': data['eveningStart'],
    'eveningEnd': data['eveningEnd'],
    'minimumEstimatedFee': data['minimumEstimatedFee'],
    'maximumEstimatedFee': data['maximumEstimatedFee'],
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<String> joinClinic({
    required String inviteCode,
    required String name,
    required String phone,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    final invite = db
        .collection('clinicInvites')
        .doc(inviteCode.trim().toUpperCase());
    String? resolvedClinicId;
    await db.runTransaction((transaction) async {
      final inviteSnapshot = await transaction.get(invite);
      final id = inviteSnapshot.data()?['clinicId'] as String?;
      if (!inviteSnapshot.exists || id == null) {
        throw StateError('That clinic code is not valid.');
      }
      resolvedClinicId = id;
      final clinic = db.collection('clinics').doc(id);
      final member = clinic.collection('staff').doc(user.uid);
      final clinicSnapshot = await transaction.get(clinic);
      if (!clinicSnapshot.exists) {
        throw StateError('That clinic code is not valid.');
      }
      transaction.set(member, {
        'uid': user.uid,
        'role': 'receptionist',
        'name': name.trim(),
        'email': user.email?.toLowerCase() ?? '',
        'inviteCode': inviteCode.trim().toUpperCase(),
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(db.collection('users').doc(user.uid), {
        'uid': user.uid,
        'name': name.trim(),
        'email': user.email?.toLowerCase() ?? '',
        'phone': phone.trim(),
        'accountType': 'receptionist',
        'clinicId': id,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
    return resolvedClinicId!;
  }

  Future<int> allocateQueueToken({
    required String clinicId,
    required String sessionId,
    required String patientName,
    required String patientEmail,
    required String patientPhone,
    required bool registeredPatient,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required to book a token.');
    final clinic = db.collection('clinics').doc(clinicId);
    final counter = clinic.collection('queueCounters').doc(sessionId);
    final visits = clinic.collection('visits');
    final active = clinic.collection('activePatients').doc('${sessionId}_${user.uid}');
    return db.runTransaction<int>((transaction) async {
      final counterSnapshot = await transaction.get(counter);
      final activeSnapshot = registeredPatient
          ? await transaction.get(active)
          : null;
      if (activeSnapshot?.exists == true) {
        throw StateError('You already have an active token for this clinic.');
      }
      final token =
          ((counterSnapshot.data()?['nextToken'] as num?)?.toInt() ?? 0) + 1;
      final visitId = '${sessionId}_$token';
      final visit = visits.doc(visitId);
      final now = FieldValue.serverTimestamp();
      final privateData = <String, Object?>{
        'clinicId': clinicId,
        'sessionId': sessionId,
        'visitId': visitId,
        'token': token,
        'patientUid': registeredPatient ? user.uid : null,
        'patientName': patientName.trim(),
        'patientEmail': patientEmail.trim().toLowerCase(),
        'patientPhone': patientPhone.trim(),
        'registeredPatient': registeredPatient,
        'status': 'waiting',
        'createdAt': now,
      };
      transaction.set(counter, {'sessionId': sessionId, 'nextToken': token});
      transaction.set(visit, {
        'token': token,
        'sessionId': sessionId,
        'clinicId': clinicId,
        'status': 'waiting',
        'createdAt': now,
      });
      transaction.set(
        clinic.collection('privateVisits').doc(visitId),
        privateData,
      );
      if (registeredPatient) {
        transaction.set(active, {
          'visitId': visitId,
          'sessionId': sessionId,
          'token': token,
        });
        transaction.set(
          db
              .collection('users')
              .doc(user.uid)
              .collection('visits')
              .doc('${clinicId}_${sessionId}_$token'),
          privateData,
        );
      }
      return token;
    });
  }

  Future<void> updateVisitStatus({
    required String clinicId,
    required String visitId,
    required String status,
  }) async {
    final clinic = db.collection('clinics').doc(clinicId);
    final visit = clinic.collection('visits').doc(visitId);
    await db.runTransaction((transaction) async {
      final privateVisit = clinic.collection('privateVisits').doc(visitId);
      final snapshot = await transaction.get(privateVisit);
      final patientUid = snapshot.data()?['patientUid'] as String?;
      final sessionId = snapshot.data()?['sessionId'] as String?;
      transaction.update(visit, {
        'status': status,
        if (status == 'called') 'calledAt': FieldValue.serverTimestamp(),
        if (status == 'completed') 'completedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(privateVisit, {
        'status': status,
        if (status == 'called') 'calledAt': FieldValue.serverTimestamp(),
        if (status == 'completed') 'completedAt': FieldValue.serverTimestamp(),
      });
      if (patientUid != null) {
        transaction.update(
          db
              .collection('users')
              .doc(patientUid)
              .collection('visits')
              .doc('${clinicId}_$visitId'),
          {
            'status': status,
            if (status == 'called') 'calledAt': FieldValue.serverTimestamp(),
            if (status == 'completed')
              'completedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      if (status == 'completed' && patientUid != null) {
        if (sessionId != null) {
          transaction.delete(
            clinic.collection('activePatients').doc('${sessionId}_$patientUid'),
          );
        }
      }
    });
  }

  Future<void> addPrescription({
    required String clinicId,
    required String patientName,
    required String patientPhone,
    required String prescriptionText,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    if (patientName.trim().isEmpty ||
        patientPhone.trim().isEmpty ||
        prescriptionText.trim().isEmpty) {
      throw StateError('Enter the patient name, phone number and prescription.');
    }
    final clinicRef = db.collection('clinics').doc(clinicId);
    final clinicSnapshot = await clinicRef.get();
    if (!clinicSnapshot.exists || clinicSnapshot.data()?['ownerUid'] != user.uid) {
      throw StateError('Only the doctor who owns this clinic can save prescriptions.');
    }
    await clinicRef.collection('prescriptions').add({
      'clinicId': clinicId,
      'patientName': patientName.trim(),
      'patientPhone': patientPhone.trim(),
      'prescriptionText': prescriptionText.trim(),
      'doctorUid': user.uid,
      'doctorName': user.displayName ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Map<String, dynamic>>> watchPrescriptions(String clinicId) =>
      db
          .collection('clinics')
          .doc(clinicId)
          .collection('prescriptions')
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .toList());

  Future<List<Map<String, dynamic>>> loadClinics() async {
    final snapshot = await db.collection('clinics').get();
    return snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
  }

  Future<Map<String, dynamic>?> loadClinic(String clinicId) async {
    final doc = await db.collection('clinics').doc(clinicId).get();
    return doc.exists ? {'id': doc.id, ...doc.data()!} : null;
  }

  Future<String?> resolveInviteCode(String code) async {
    if (currentUser == null) throw StateError('Create an account first.');
    final snapshot = await db
        .collection('clinicInvites')
        .doc(code.trim().toUpperCase())
        .get();
    return snapshot.data()?['clinicId'] as String?;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchClinics() =>
      db.collection('clinics').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchVisits(
    String clinicId,
    String sessionId,
  ) => db
      .collection('clinics')
      .doc(clinicId)
      .collection('visits')
      .where('sessionId', isEqualTo: sessionId)
      .snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchStaffVisits(
    String clinicId,
    String sessionId,
  ) => db
      .collection('clinics')
      .doc(clinicId)
      .collection('privateVisits')
      .where('sessionId', isEqualTo: sessionId)
      .snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchPatientVisits() {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    return db
        .collection('users')
        .doc(user.uid)
        .collection('visits')
        .snapshots();
  }

  Future<Map<String, dynamic>?> loadUserProfile() async {
    final user = currentUser;
    if (user == null) return null;
    final doc = await db.collection('users').doc(user.uid).get();
    return doc.data();
  }

  Future<void> signOut() async {
    await auth.signOut();
    if (!kIsWeb && _googleInitialized) await GoogleSignIn.instance.signOut();
  }

  Future<void> discardPendingAccount() async {
    final user = currentUser;
    if (user == null) return;
    await db.collection('users').doc(user.uid).delete();
    await user.delete();
  }
}
