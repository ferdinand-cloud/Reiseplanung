// @firebase/app aus der bereits geladenen firebase-app-compat (gleicher Weg wie die offiziellen *-compat.js-Dateien)
const m = globalThis.firebase.INTERNAL.modularAPIs;
export const _isFirebaseServerApp = m._isFirebaseServerApp, _getProvider = m._getProvider, getApp = m.getApp,
  _registerComponent = m._registerComponent, registerVersion = m.registerVersion, SDK_VERSION = m.SDK_VERSION;
