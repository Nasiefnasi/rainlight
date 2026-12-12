// Run the same cleanup as Cloud Scheduler against loopback emulators only.
import { createRequire } from "node:module";
import { outsideAccess } from "../functions/outside_access.mjs";
const require = createRequire(new URL("../functions/package.json", import.meta.url));
process.env.FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:19099";
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:18080";
const app = require("firebase-admin/app").initializeApp({ projectId: "demo-rainlight" });
const cleanup = outsideAccess({
  db: require("firebase-admin/firestore").getFirestore(app),
  auth: require("firebase-admin/auth").getAuth(app),
}).cleanup;
for (;;) {
  try { await cleanup(); }
  catch (e) { console.warn("Local expiry service unavailable", e.code || e.name); }
  await new Promise(resolve => setTimeout(resolve, 60000));
}

