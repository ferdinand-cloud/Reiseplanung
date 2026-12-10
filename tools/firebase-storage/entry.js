import { getStorage, ref, uploadBytes, getBlob, deleteObject, connectStorageEmulator } from "@firebase/storage";
import { initializeAppCheck, ReCaptchaEnterpriseProvider, CustomProvider, getToken } from "@firebase/app-check";
globalThis.rpStorage = { getStorage, ref, uploadBytes, getBlob, deleteObject, connectStorageEmulator };
// App Check (Schritt 3 Backend-Plan, 10.12.2026): modulare API, weil firebase.js kein app-check-compat enthält.
// Registriert sich in derselben App wie Firestore/Storage (über modularAPIs), die dann das Token mitschicken.
globalThis.rpAppCheck = { initializeAppCheck, ReCaptchaEnterpriseProvider, CustomProvider, getToken }; // CustomProvider nur für Tests
