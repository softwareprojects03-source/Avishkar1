const crypto = require('node:crypto');
const cloudinary = require('cloudinary').v2;
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineString, defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

initializeApp();

const CLOUDINARY_CLOUD_NAME = defineString('CLOUDINARY_CLOUD_NAME');
const CLOUDINARY_API_KEY = defineString('CLOUDINARY_API_KEY');
const CLOUDINARY_API_SECRET = defineSecret('CLOUDINARY_API_SECRET');

const uploadTypes = new Set([
  'doctor_profile',
  'clinic_banner',
  'degree_certificate',
  'patient_profile',
]);

exports.signCloudinaryUpload = onCall(
  { region: 'us-central1', secrets: [CLOUDINARY_API_SECRET] },
  async (request) => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Sign-in is required.');
    const imageType = request.data?.imageType;
    if (!uploadTypes.has(imageType)) {
      throw new HttpsError('invalid-argument', 'Unsupported image type.');
    }

    const db = getFirestore();
    const uid = request.auth.uid;
    const day = new Date().toISOString().slice(0, 10);
    const quotaRef = db.collection('cloudinaryUploadLimits').doc(`${uid}_${day}`);
    await db.runTransaction(async (transaction) => {
      const quota = await transaction.get(quotaRef);
      const used = quota.data()?.count ?? 0;
      if (used >= 30) throw new HttpsError('resource-exhausted', 'Daily image upload limit reached.');
      transaction.set(quotaRef, { count: used + 1, updatedAt: new Date() });
    });
    const profileSnapshot = await db.collection('users').doc(uid).get();
    const accountType = profileSnapshot.data()?.accountType;
    const roleAllowed = imageType === 'patient_profile'
      ? accountType === 'patient'
      : accountType === 'doctor' || accountType === 'staff_pending';
    if (!roleAllowed) throw new HttpsError('permission-denied', 'This account cannot upload that image.');

    const clinicId = request.data?.clinicId;
    if (clinicId) {
      const clinic = await db.collection('clinics').doc(clinicId).get();
      if (!clinic.exists || clinic.data()?.ownerUid !== uid) {
        throw new HttpsError('permission-denied', 'Only the clinic owner can upload clinic images.');
      }
    }

    const cloudName = CLOUDINARY_CLOUD_NAME.value();
    const apiKey = CLOUDINARY_API_KEY.value();
    const apiSecret = CLOUDINARY_API_SECRET.value();
    if (!cloudName || !apiKey || !apiSecret) {
      throw new HttpsError('failed-precondition', 'Cloudinary server configuration is incomplete.');
    }
    cloudinary.config({ cloud_name: cloudName, api_key: apiKey, api_secret: apiSecret });
    const timestamp = Math.floor(Date.now() / 1000);
    const folder = `swasthnic/${uid}`;
    const publicId = `${imageType}_${crypto.randomUUID()}`;
    const params = { folder, public_id: publicId, timestamp };
    const signature = cloudinary.utils.api_sign_request(params, apiSecret);

    return { cloudName, apiKey, timestamp, folder, publicId, signature };
  },
);
