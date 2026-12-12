// Local fixtures only. Supply the test password through stdin, never a command-line argument.
import { createRequire } from "node:module";
import { readFileSync } from "node:fs";
const require = createRequire(
  new URL("../functions/package.json", import.meta.url),
);
process.env.FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:19099";
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:18080";
const { initializeApp, deleteApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth"),
  { getFirestore } = require("firebase-admin/firestore");
const config = JSON.parse(readFileSync(0, "utf8"));
if (
  typeof config.password !== "string" ||
  config.password.length < 6 ||
  !/^[a-z0-9_.-]{3,32}$/.test(config.adminUsername)
)
  throw Error("Provide local test credentials through standard input.");
const app = initializeApp({ projectId: "demo-rainlight" }),
  auth = getAuth(app),
  db = getFirestore(app);
const sections = [
  ["superAdmin", "Mr. Khalid"],
  ["admin", "Adam Malik"],
  ["manager", "Samira Ali"],
  ["teamLeader", "Raya Saleh"],
  ["employee", "Lina Saleh"],
  ["client", "Noor Haddad"],
  ["designer3d", "Rayan"],
  ["graphicDesigner", "Lina Mansour"],
  ["hr", "Hana Omar"],
  ["sales", "Amir Noor"],
];
try {
  for (const [role, name] of sections) {
    const username =
      role === "superAdmin"
        ? config.adminUsername
        : role === "hr"
          ? "humanresources"
          : role.toLowerCase();
    const email = role.toLowerCase() + "@rainlight.example",
      uid = role;
    const account = db.doc("accounts/" + uid),
      alias = db.doc("accountUsernames/" + username),
      member = db.doc("organizations/rainlight/members/" + uid);
    const previous = (await account.get()).data(),
      taken = (await alias.get()).data();
    if (
      (previous && previous.org !== "rainlight") ||
      (taken && taken.uid !== uid)
    )
      throw Error("Local fixture identity conflict: " + role);
    let existing;
    try {
      existing = await auth.getUser(uid);
    } catch (e) {
      if (e.code !== "auth/user-not-found") throw e;
    }
    if (existing && existing.email?.toLowerCase() !== email)
      throw Error("Unexpected existing local user: " + role);
    if (existing) await auth.updateUser(uid, { password: config.password });
    else
      await auth.createUser({
        uid,
        email,
        password: config.password,
        displayName: name,
      });
    await db.runTransaction(async (tx) => {
      const old = (await tx.get(account)).data(),
        a = (await tx.get(alias)).data();
      if (a && a.uid !== uid) throw Error("Username conflict");
      if (old?.username && old.username !== username) {
        const oldAlias = db.doc("accountUsernames/" + old.username);
        if ((await tx.get(oldAlias)).data()?.uid === uid) tx.delete(oldAlias);
      }
      tx.set(account, { org: "rainlight", username }, { merge: true });
      tx.set(alias, { uid });
      tx.set(
        member,
        { name, email, role, department: role, active: true },
        { merge: true },
      );
    });
  }
  console.log(
    "Provisioned " +
      sections.length +
      " assigned local accounts. Existing profile photos were preserved.",
  );
} finally {
  await deleteApp(app);
}
