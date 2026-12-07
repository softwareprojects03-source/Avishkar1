import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';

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

  static String normalizeIndianPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    if (phone.trim().startsWith('+') && digits.length >= 11 && digits.length <= 15) {
      return '+$digits';
    }
    throw StateError('Enter a valid mobile number with its country code.');
  }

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
        'accountType': role == 'Patient' ? 'patient' : (role == 'Diagnostic Center' ? 'diagnostic_center' : 'staff_pending'),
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
    'registrationNumber': data['registrationNumber'],
    'signatureImage': data['signatureImage'],
    'offersOnlineConsultation': data['offersOnlineConsultation'],
    'onlineConsultationFee': data['onlineConsultationFee'],
    'paymentQr': data['paymentQr'],
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> updateStaffProfile({
    required String clinicId,
    required String name,
    required String phone,
    required bool isDoctor,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    await user.updateDisplayName(name.trim());
    await db.collection('users').doc(user.uid).update({
      'name': name.trim(),
      'phone': phone.trim(),
    });
    if (isDoctor) {
      await db.collection('clinics').doc(clinicId).update({
        'doctorName': name.trim(),
        'phone': phone.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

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
    String consultationMode = 'offline',
    String paymentStatus = 'not_required',
    String paymentReference = '',
    String? onlineRequestId,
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
        'consultationMode': consultationMode,
        'paymentStatus': paymentStatus,
        if (paymentReference.isNotEmpty) 'paymentReference': paymentReference,
        if (onlineRequestId != null) 'onlineRequestId': onlineRequestId,
        'createdAt': now,
      };
      transaction.set(counter, {'sessionId': sessionId, 'nextToken': token});
      transaction.set(visit, {
        'token': token,
        'sessionId': sessionId,
        'clinicId': clinicId,
        'status': 'waiting',
        'consultationMode': consultationMode,
        'paymentStatus': paymentStatus,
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
          'patientUid': user.uid,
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

  Future<Map<String, dynamic>> createOnlinePaymentRequest({
    required String clinicId,
    required String patientName,
    required String patientEmail,
    required String patientPhone,
    required String paymentReference,
    required String sessionId,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in to request an online consultation.');
    final reference = paymentReference.trim();
    if (reference.length < 6 || reference.length > 80) {
      throw StateError('Enter the UPI transaction reference from your payment app.');
    }
    final clinicRef = db.collection('clinics').doc(clinicId);
    final requestRef = clinicRef.collection('onlinePaymentRequests').doc();
    return db.runTransaction<Map<String, dynamic>>((transaction) async {
      final clinicSnapshot = await transaction.get(clinicRef);
      final clinicData = clinicSnapshot.data();
      if (!clinicSnapshot.exists ||
          clinicData?['offersOnlineConsultation'] != true ||
          (clinicData?['onlineConsultationFee'] as num? ?? 0) < 1 ||
          '${clinicData?['paymentQr'] ?? ''}'.isEmpty) {
        throw StateError('This clinic is not accepting online consultation requests.');
      }
      final request = <String, dynamic>{
        'requestId': requestRef.id,
        'clinicId': clinicId,
        'sessionId': sessionId,
        'clinicName': '${clinicData?['clinicName'] ?? ''}',
        'doctorName': '${clinicData?['doctorName'] ?? ''}',
        'patientUid': user.uid,
        'patientName': patientName.trim(),
        'patientEmail': patientEmail.trim().toLowerCase(),
        'patientPhone': patientPhone.trim(),
        'amount': (clinicData?['onlineConsultationFee'] as num).toInt(),
        'paymentReference': reference,
        'consultationMode': 'online',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      };
      transaction.set(requestRef, request);
      return {...request, 'createdAt': DateTime.now()};
    });
  }

  Stream<List<Map<String, dynamic>>> watchClinicOnlinePaymentRequests(
    String clinicId,
  ) => db.collection('clinics').doc(clinicId)
      .collection('onlinePaymentRequests').snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) => {'id': doc.id, ...doc.data()})
          .where((request) => request['status'] == 'pending')
          .toList()
        ..sort((a, b) => '${a['createdAt']}'.compareTo('${b['createdAt']}')));

  Stream<Map<String, dynamic>?> watchOnlinePaymentRequest({
    required String clinicId,
    required String requestId,
  }) {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    return db.collection('clinics').doc(clinicId)
        .collection('onlinePaymentRequests').doc(requestId).snapshots()
        .map((snapshot) => snapshot.exists
            ? {'id': snapshot.id, ...snapshot.data()!}
            : null);
  }

  Future<int> approveOnlinePaymentRequest({
    required String clinicId,
    required String requestId,
  }) async {
    final clinicRef = db.collection('clinics').doc(clinicId);
    final requestRef = clinicRef.collection('onlinePaymentRequests').doc(requestId);
    final tx = await requestRef.get();
    final patientUid = tx.data()?['patientUid'] as String?;
    if (!tx.exists || patientUid == null) {
      throw StateError('This online booking request could not be found.');
    }
    final userVisitCollection = db.collection('users').doc(patientUid).collection('visits');
    final activeCollection = clinicRef.collection('activePatients');
    return db.runTransaction<int>((transaction) async {
      final requestSnapshot = await transaction.get(requestRef);
      if (!requestSnapshot.exists || requestSnapshot.data()?['status'] != 'pending') {
        throw StateError('This request has already been handled.');
      }
      final request = requestSnapshot.data()!;
      if (request['patientUid'] != patientUid) {
        throw StateError('The patient request changed; refresh and try again.');
      }
      final sessionId = request['sessionId'] as String?;
      if (sessionId == null || !RegExp(r'^\d{8}$').hasMatch(sessionId)) {
        throw StateError('This request does not have a valid queue session.');
      }
      final counter = clinicRef.collection('queueCounters').doc(sessionId);
      final active = activeCollection.doc('${sessionId}_$patientUid');
      final counterSnapshot = await transaction.get(counter);
      final activeSnapshot = await transaction.get(active);
      if (activeSnapshot.exists) {
        throw StateError('This patient already has an active token at this clinic.');
      }
      final token = ((counterSnapshot.data()?['nextToken'] as num?)?.toInt() ?? 0) + 1;
      final visitId = '${sessionId}_$token';
      final now = FieldValue.serverTimestamp();
      final visitData = <String, dynamic>{
        'clinicId': clinicId,
        'sessionId': sessionId,
        'visitId': visitId,
        'token': token,
        'patientUid': patientUid,
        'patientName': '${request['patientName'] ?? ''}',
        'patientEmail': '${request['patientEmail'] ?? ''}',
        'patientPhone': '${request['patientPhone'] ?? ''}',
        'registeredPatient': true,
        'status': 'waiting',
        'consultationMode': 'online',
        'paymentStatus': 'verified',
        'paymentReference': '${request['paymentReference'] ?? ''}',
        'onlineRequestId': requestId,
        'createdAt': now,
      };
      transaction.set(counter, {'sessionId': sessionId, 'nextToken': token});
      transaction.set(clinicRef.collection('visits').doc(visitId), {
        'token': token,
        'sessionId': sessionId,
        'clinicId': clinicId,
        'status': 'waiting',
        'consultationMode': 'online',
        'paymentStatus': 'verified',
        'createdAt': now,
      });
      transaction.set(clinicRef.collection('privateVisits').doc(visitId), visitData);
      transaction.set(active, {
        'visitId': visitId,
        'sessionId': sessionId,
        'token': token,
        'patientUid': patientUid,
      });
      transaction.set(userVisitCollection.doc('${clinicId}_${sessionId}_$token'), visitData);
      transaction.update(requestRef, {
        'status': 'approved',
        'token': token,
        'sessionId': sessionId,
        'visitId': visitId,
        'approvedAt': now,
      });
      return token;
    });
  }

  Future<void> rejectOnlinePaymentRequest({
    required String clinicId,
    required String requestId,
  }) async {
    final clinicRef = db.collection('clinics').doc(clinicId);
    final requestRef = clinicRef.collection('onlinePaymentRequests').doc(requestId);
    final snapshot = await requestRef.get();
    final patientUid = snapshot.data()?['patientUid'] as String?;
    if (!snapshot.exists || patientUid == null) {
      throw StateError('This online booking request could not be found.');
    }
    await db.runTransaction((transaction) async {
      final current = await transaction.get(requestRef);
      if (!current.exists || current.data()?['status'] != 'pending') {
        throw StateError('This request has already been handled.');
      }
      transaction.update(requestRef, {
        'status': 'rejected',
        'reviewedAt': FieldValue.serverTimestamp(),
      });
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

  Future<Map<String, dynamic>> sendPrescriptionPdfWhatsApp({
    required String clinicId,
    required String prescriptionId,
    required Uint8List pdfBytes,
    required bool patientOptedIn,
  }) async {
    if (currentUser == null) throw StateError('Sign in is required.');
    if (!patientOptedIn) {
      throw StateError('Confirm that the patient agreed to receive WhatsApp messages.');
    }
    // Callable requests have a finite payload limit; leave room for base64
    // expansion and the surrounding JSON envelope.
    if (pdfBytes.length > 6 * 1024 * 1024 ||
        String.fromCharCodes(pdfBytes.take(5)) != '%PDF-') {
      throw StateError('The generated prescription PDF is invalid or too large.');
    }
    final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
        .httpsCallable('sendPrescriptionPdfWhatsApp');
    late final HttpsCallableResult<dynamic> response;
    try {
      response = await callable.call({
        'clinicId': clinicId,
        'prescriptionId': prescriptionId,
        'pdfBase64': base64Encode(pdfBytes),
        'patientOptedIn': true,
      });
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'internal') {
        final serverMessage = error.message?.trim();
        throw StateError(
          serverMessage == null || serverMessage.isEmpty || serverMessage == 'internal'
              ? 'The WhatsApp server function failed internally. Confirm it is deployed and configured, then check Firebase Functions logs.'
              : serverMessage,
        );
      }
      throw StateError(
        'WhatsApp send failed (${error.code}): ${error.message ?? 'No server details were returned.'}',
      );
    }
    final data = response.data;
    if (data is! Map) throw StateError('WhatsApp returned an unreadable response.');
    return Map<String, dynamic>.from(data);
  }

  Future<List<String>> loadMedicineSuggestions(String clinicId) async {
    final snapshot = await db
        .collection('clinics')
        .doc(clinicId)
        .collection('medicineSuggestions')
        .orderBy('uses', descending: true)
        .limit(100)
        .get();
    return snapshot.docs
        .map((doc) => '${doc.data()['name'] ?? ''}'.trim())
        .where((name) => name.isNotEmpty)
        .toList();
  }

  Future<Map<String, dynamic>> saveStructuredPrescription({
    required String clinicId,
    required String patientName,
    required String patientPhone,
    required DateTime visitDate,
    required List<Map<String, dynamic>> medicines,
    required String notes,
    String? patientUid,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    if (patientName.trim().isEmpty || patientPhone.trim().isEmpty) {
      throw StateError('Enter the patient name and mobile number.');
    }
    if (medicines.isEmpty || medicines.any((medicine) =>
        '${medicine['name'] ?? ''}'.trim().isEmpty ||
        '${medicine['dosage'] ?? ''}'.trim().isEmpty)) {
      throw StateError('Enter a medicine name and dosage for each line.');
    }

    final clinicRef = db.collection('clinics').doc(clinicId);
    final clinicSnapshot = await clinicRef.get();
    final clinicData = clinicSnapshot.data();
    if (!clinicSnapshot.exists || clinicData?['ownerUid'] != user.uid) {
      throw StateError('Only the doctor who owns this clinic can save prescriptions.');
    }

    final prescriptionRef = clinicRef.collection('prescriptions').doc();
    final now = DateTime.now();
    final prescriptionText = medicines.map((medicine) {
      final values = [
        medicine['name'],
        medicine['dosage'],
        medicine['frequency'],
        medicine['duration'],
        medicine['instructions'],
      ].where((value) => value != null && '$value'.trim().isNotEmpty).join(' | ');
      return values;
    }).join('\n');
    final record = <String, dynamic>{
      'id': prescriptionRef.id,
      'clinicId': clinicId,
      'clinicName': '${clinicData?['clinicName'] ?? ''}',
      'clinicAddress': '${clinicData?['address'] ?? ''}',
      'doctorUid': user.uid,
      'doctorName': '${clinicData?['doctorName'] ?? user.displayName ?? ''}',
      'doctorRegistrationNumber': '${clinicData?['registrationNumber'] ?? ''}',
      'doctorSignatureUrl': '${clinicData?['signatureImage'] ?? ''}',
      'patientName': patientName.trim(),
      'patientPhone': patientPhone.trim(),
      'patientPhoneE164': normalizeIndianPhone(patientPhone),
      // Walk-in prescriptions can be claimed from their private WhatsApp link
      // for 30 days. Claiming is one-time and binds the record to one account.
      'claimExpiresAt': Timestamp.fromDate(
        now.add(const Duration(days: 30)),
      ),
      if (patientUid != null && patientUid.isNotEmpty) 'patientUid': patientUid,
      'visitDate': visitDate,
      'medicines': medicines,
      'notes': notes.trim(),
      'prescriptionText': prescriptionText,
      'createdAt': FieldValue.serverTimestamp(),
    };
    // Save the doctor's prescription first. Optional patient-copy and
    // autocomplete writes must not cause the primary record to be lost.
    try {
      await prescriptionRef.set(record);
    } catch (error) {
      if (error.toString().contains('permission-denied')) {
        throw StateError(
          'Firebase rejected the prescription write. Deploy firestore.rules to project avishkar1, then try saving again.',
        );
      }
      rethrow;
    }
    var patientArchiveSaved = patientUid == null || patientUid.isEmpty;
    if (patientUid != null && patientUid.isNotEmpty) {
      try {
        await db.collection('users').doc(patientUid).collection('prescriptions')
            .doc(prescriptionRef.id).set(record);
        patientArchiveSaved = true;
      } catch (error) {
        debugPrint('Prescription saved for clinic, but patient copy failed: $error');
      }
    }
    final suggestions = medicines
        .map((medicine) => '${medicine['name'] ?? ''}'.trim())
        .where((name) => name.isNotEmpty)
        .toSet();
    var suggestionsSaved = true;
    final suggestionBatch = db.batch();
    for (final name in suggestions) {
      final normalized = name.toLowerCase();
      final suggestionId = base64Url.encode(utf8.encode(normalized)).replaceAll('=', '');
      suggestionBatch.set(
        clinicRef.collection('medicineSuggestions').doc(suggestionId),
        {'name': name, 'uses': FieldValue.increment(1), 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    }
    if (suggestions.isNotEmpty) {
      try {
        await suggestionBatch.commit();
      } catch (error) {
        suggestionsSaved = false;
        debugPrint('Prescription saved, but medicine suggestions failed: $error');
      }
    }
    return {
      ...record,
      'createdAt': now,
      '_patientArchiveSaved': patientArchiveSaved,
      '_suggestionsSaved': suggestionsSaved,
    };
  }

  Stream<List<Map<String, dynamic>>> watchPatientPrescriptions() {
    final user = currentUser;
    if (user == null) throw StateError('Sign in is required.');
    return db
        .collection('users')
        .doc(user.uid)
        .collection('prescriptions')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => {'id': doc.id, ...doc.data()})
            .toList());
  }

  Future<Map<String, dynamic>?> loadPatientPrescription(String prescriptionId) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in with your patient account to view this prescription.');
    final snapshot = await db
        .collection('users')
        .doc(user.uid)
        .collection('prescriptions')
        .doc(prescriptionId)
        .get();
    if (!snapshot.exists) return null;
    final record = snapshot.data()!;
    if (record['patientUid'] != user.uid || record['id'] != prescriptionId) {
      return null;
    }
    return {'id': snapshot.id, ...record};
  }

  Future<Map<String, dynamic>> loadClinicPrescriptionForPhoneClaim({
    required String clinicId,
    required String prescriptionId,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('Create or sign in to your patient account first.');
    }
    final snapshot = await db
        .collection('clinics')
        .doc(clinicId)
        .collection('prescriptions')
        .doc(prescriptionId)
        .get();
    if (!snapshot.exists) {
      throw StateError('This prescription link is invalid or expired.');
    }
    final record = snapshot.data()!;
    final profile = await loadUserProfile();
    if (profile?['accountType'] != 'patient') {
      throw StateError('Sign in with a patient account to open this prescription.');
    }
    final digits = '${profile?['phone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final profilePhone = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : digits;
    final recordPhone = '${record['patientPhoneE164'] ?? record['patientPhone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final expiresAt = record['claimExpiresAt'];
    final expiration = expiresAt is Timestamp ? expiresAt.toDate() : expiresAt is DateTime ? expiresAt : null;
    final expectedPhone = recordPhone.length == 12 && recordPhone.startsWith('91')
        ? recordPhone.substring(2)
        : recordPhone;
    if (profilePhone != expectedPhone ||
        (record['patientUid'] != null && record['patientUid'] != user.uid) ||
        (expiration != null && DateTime.now().isAfter(expiration))) {
      throw StateError('The clinic number does not match this account, or this claim link has expired. Contact the clinic for help.');
    }
    return {'id': snapshot.id, ...record};
  }

  Future<Map<String, dynamic>> claimClinicPrescription({
    required String clinicId,
    required String prescriptionId,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Create your patient account first.');
    final existing = await loadPatientPrescription(prescriptionId);
    if (existing != null) return existing;
    final source = await loadClinicPrescriptionForPhoneClaim(
      clinicId: clinicId,
      prescriptionId: prescriptionId,
    );
    final profile = await loadUserProfile();
    final digits = '${profile?['phone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final profilePhone = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : digits;
    final recordPhone = '${source['patientPhoneE164'] ?? source['patientPhone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final expectedPhone = recordPhone.length == 12 && recordPhone.startsWith('91')
        ? recordPhone.substring(2)
        : recordPhone;
    if (profilePhone != expectedPhone) {
      throw StateError('Enter the same mobile number you gave the clinic when creating your account.');
    }
    final sourceRef = db.collection('clinics').doc(clinicId)
        .collection('prescriptions').doc(prescriptionId);
    final patientRef = db.collection('users').doc(user.uid)
        .collection('prescriptions').doc(prescriptionId);
    return db.runTransaction<Map<String, dynamic>>((transaction) async {
      final sourceSnapshot = await transaction.get(sourceRef);
      final patientSnapshot = await transaction.get(patientRef);
      if (patientSnapshot.exists) {
        return {'id': patientSnapshot.id, ...patientSnapshot.data()!};
      }
      final latest = sourceSnapshot.data();
      if (!sourceSnapshot.exists || latest == null) {
        throw StateError('This prescription link is invalid or expired.');
      }
      if (latest['patientUid'] != null && latest['patientUid'] != user.uid) {
        throw StateError('This prescription has already been claimed by another account.');
      }
      final claimed = <String, dynamic>{
        'id': prescriptionId,
        ...latest,
        'patientUid': user.uid,
        'patientClaimedAt': FieldValue.serverTimestamp(),
      };
      if (latest['patientUid'] == null) {
        transaction.update(sourceRef, {
          'patientUid': user.uid,
          'patientClaimedAt': FieldValue.serverTimestamp(),
        });
      }
      transaction.set(patientRef, claimed);
      return {...claimed, 'patientClaimedAt': DateTime.now()};
    });
  }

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
