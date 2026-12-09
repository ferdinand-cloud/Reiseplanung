import { getStorage, ref, uploadBytes, getBlob, deleteObject, connectStorageEmulator } from "@firebase/storage";
globalThis.rpStorage = { getStorage, ref, uploadBytes, getBlob, deleteObject, connectStorageEmulator };
