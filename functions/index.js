const crypto = require('node:crypto');
const cloudinary = require('cloudinary').v2;
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineString, defineSecret } = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

initializeApp();

const CLOUDINARY_CLOUD_NAME = defineString('CLOUDINARY_CLOUD_NAME');
const CLOUDINARY_API_KEY = defineString('CLOUDINARY_API_KEY');
const CLOUDINARY_API_SECRET = defineSecret('CLOUDINARY_API_SECRET');
const WHATSAPP_ACCESS_TOKEN = defineSecret('WHATSAPP_ACCESS_TOKEN');
const WHATSAPP_PHONE_NUMBER_ID = defineString('WHATSAPP_PHONE_NUMBER_ID');
const WHATSAPP_GRAPH_API_VERSION = defineString('WHATSAPP_GRAPH_API_VERSION', { default: 'v27.0' });
const WHATSAPP_PRESCRIPTION_TEMPLATE = defineString('WHATSAPP_PRESCRIPTION_TEMPLATE', { default: 'clinic_prescription_pdf' });
const WHATSAPP_TEMPLATE_LANGUAGE = defineString('WHATSAPP_TEMPLATE_LANGUAGE', { default: 'en_US' });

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

async function postWhatsAppApi(url, options) {
  let response;
  try {
    response = await fetch(url, options);
  } catch (error) {
    throw new HttpsError(
      'unavailable',
      `Could not connect to WhatsApp: ${error.message || 'network request failed.'}`,
    );
  }
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) {
    const apiError = payload.error || {};
    const details = apiError.error_user_msg || apiError.error_data?.details || apiError.message;
    throw new HttpsError(
      'failed-precondition',
      details || `WhatsApp API request failed (${response.status}).`,
    );
  }
  return payload;
}

function whatsappNumber(rawPhone) {
  let digits = String(rawPhone || '').replace(/\D/g, '');
  if (digits.length === 10) digits = `91${digits}`;
  if (digits.length === 11 && digits.startsWith('0')) digits = `91${digits.slice(1)}`;
  if (digits.length < 11 || digits.length > 15) {
    throw new HttpsError('invalid-argument', 'The patient phone number is not a valid WhatsApp number.');
  }
  return digits;
}

exports.sendPrescriptionPdfWhatsApp = onCall(
  {
    region: 'us-central1',
    secrets: [WHATSAPP_ACCESS_TOKEN],
    timeoutSeconds: 120,
    memory: '512MiB',
    maxInstances: 5,
  },
  async (request) => {
    let stage = 'validating the request';
    try {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in is required.');
    if (request.data?.patientOptedIn !== true) {
      throw new HttpsError('failed-precondition', 'Confirm the patient opted in to WhatsApp messages.');
    }
    const clinicId = String(request.data?.clinicId || '');
    const prescriptionId = String(request.data?.prescriptionId || '');
    const pdfBase64 = String(request.data?.pdfBase64 || '');
    if (!clinicId || !prescriptionId || !pdfBase64 || pdfBase64.length > 9 * 1024 * 1024) {
      throw new HttpsError('invalid-argument', 'Prescription PDF data is missing or too large.');
    }
    const pdfBytes = Buffer.from(pdfBase64, 'base64');
    if (pdfBytes.length === 0 || pdfBytes.length > 6 * 1024 * 1024 || pdfBytes.subarray(0, 5).toString() !== '%PDF-') {
      throw new HttpsError('invalid-argument', 'The prescription PDF is invalid or too large.');
    }

    stage = 'checking clinic and prescription access';
    const db = getFirestore();
    const clinicSnapshot = await db.collection('clinics').doc(clinicId).get();
    if (!clinicSnapshot.exists || clinicSnapshot.data()?.ownerUid !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'Only the clinic doctor can send its prescriptions.');
    }
    const prescriptionSnapshot = await db.collection('clinics').doc(clinicId)
      .collection('prescriptions').doc(prescriptionId).get();
    if (!prescriptionSnapshot.exists || prescriptionSnapshot.data()?.doctorUid !== request.auth.uid) {
      throw new HttpsError('not-found', 'This prescription could not be found for your clinic.');
    }
    const prescription = prescriptionSnapshot.data();
    const recipient = whatsappNumber(prescription.patientPhone);
    stage = 'loading WhatsApp configuration';
    const token = WHATSAPP_ACCESS_TOKEN.value();
    const phoneNumberId = WHATSAPP_PHONE_NUMBER_ID.value();
    if (!token || !phoneNumberId) {
      throw new HttpsError('failed-precondition', 'WhatsApp Business API credentials are not configured.');
    }
    const version = WHATSAPP_GRAPH_API_VERSION.value();
    const endpoint = `https://graph.facebook.com/${version}/${phoneNumberId}`;
    const safePatient = String(prescription.patientName || 'patient').replace(/[^a-z0-9-]+/gi, '-').replace(/^-|-$/g, '').toLowerCase();
    const filename = `prescription-${safePatient || 'patient'}.pdf`;
    stage = 'uploading the PDF to WhatsApp';
    const upload = new FormData();
    upload.set('messaging_product', 'whatsapp');
    upload.set('type', 'application/pdf');
    upload.set('file', new Blob([pdfBytes], { type: 'application/pdf' }), filename);
    const media = await postWhatsAppApi(`${endpoint}/media`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
      body: upload,
    });
    if (!media.id) throw new HttpsError('unavailable', 'WhatsApp did not accept the prescription PDF.');

    stage = 'sending the approved document template';
    const visitDateValue = prescription.visitDate?.toDate?.() || new Date(prescription.visitDate || Date.now());
    const dateLabel = new Intl.DateTimeFormat('en-IN', { dateStyle: 'medium', timeZone: 'Asia/Kolkata' }).format(visitDateValue);
    const sent = await postWhatsAppApi(`${endpoint}/messages`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        messaging_product: 'whatsapp',
        recipient_type: 'individual',
        to: recipient,
        type: 'template',
        template: {
          name: WHATSAPP_PRESCRIPTION_TEMPLATE.value(),
          language: { code: WHATSAPP_TEMPLATE_LANGUAGE.value() },
          components: [
            {
              type: 'header',
              parameters: [{ type: 'document', document: { id: media.id, filename } }],
            },
            {
              type: 'body',
              parameters: [
                { type: 'text', text: String(prescription.patientName || 'Patient') },
                { type: 'text', text: String(clinicSnapshot.data()?.clinicName || 'Clinic') },
                { type: 'text', text: dateLabel },
              ],
            },
          ],
        },
      }),
    });
    return { messageId: sent.messages?.[0]?.id || '', status: 'sent' };
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      logger.error('Prescription WhatsApp delivery failed.', {
        stage,
        error: error?.message || String(error),
      });
      throw new HttpsError(
        'internal',
        `Prescription WhatsApp delivery failed while ${stage}. Check the function logs and WhatsApp configuration.`,
      );
    }
  },
);
