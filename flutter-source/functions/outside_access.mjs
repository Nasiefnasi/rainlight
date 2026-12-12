import { createHash } from "node:crypto";
import { Timestamp } from "firebase-admin/firestore";

// Each grant has a distinct workspace identity, including repeat hires of the same person.
export function outsideAccess({ db, auth, requireThat, limit }) {
  const grants = db.collection("outsideGrants");
  const phoneKey = phone => createHash("sha256").update(phone).digest("hex");
  const unavailable = "No active access matches these details. Contact your manager.";
  function identity(data) {
    const username = String(data.username || "").trim().toLowerCase();
    const phone = String(data.mobile || "").replace(/[ ()-]/g, "");
    requireThat(/^[a-z0-9][a-z0-9_.-]{2,31}$/.test(username) &&
      /^\+[1-9]\d{7,14}$/.test(phone), 400, "Enter a username and mobile number with country code.");
    const key = createHash("sha256").update(username + ":" + phone).digest("hex");
    return { username, phone, index: db.doc("outsideLookup/" + key) };
  }
  async function bearer(req) {
    const token = /^Bearer (.+)$/.exec(req.get("Authorization") || "")?.[1];
    requireThat(token, 401, "Sign in again.");
    try { return await auth.verifyIdToken(token, true); }
    catch { requireThat(false, 401, "Verification expired. Sign in again."); }
  }
  async function grant(data, ip, req) {
    const manager = await bearer(req);
    requireThat(manager.rainlightVerified === true && manager.firebase.sign_in_provider === "custom" &&
      !manager.outsideGrant, 403, "Manager access required.");
    const { username, phone, index } = identity(data);
    const minutes = data.minutes;
    requireThat(Number.isSafeInteger(minutes) && minutes >= 1 && minutes <= Math.floor((253402300799999 - Date.now()) / 60000), 400,
      "Enter a positive duration with a valid end date.");
    const ref = grants.doc(), uid = "guest_" + ref.id;
    return db.runTransaction(async tx => {
      const org = (await tx.get(db.doc("accounts/" + manager.uid))).get("org");
      requireThat(typeof org === "string", 403, "Manager access required.");
      const members = db.collection("organizations/" + org + "/members");
      const member = (await tx.get(members.doc(manager.uid))).data();
      requireThat(member?.active && ["superAdmin","admin","manager"].includes(member.role),
        403, "Manager access required.");
      const old = (await tx.get(index)).data(), now = Date.now();
      requireThat(!old || old.expiresAt.toMillis() <= now, 409, "This employee already has active access.");
      const expiresAt = Timestamp.fromMillis(now + minutes * 60000);
      tx.create(ref, { uid, org, phoneKey: phoneKey(phone), lookup: index.id, manager: manager.uid, startsAt: Timestamp.fromMillis(now), expiresAt });
      tx.set(index, { grant: ref.id, expiresAt });
      tx.create(db.doc("accounts/" + uid), { org, username, outsideGrant: ref.id });
      tx.create(members.doc(uid), { name: username, role: "outsideEmployee", department: "Event crew",
        active: true, outsideGrant: ref.id, expiresAt });
      return { uid, expiresAt: expiresAt.toDate().toISOString() };
    });
  }
  async function active(index) {
    const pointer = (await index.get()).data();
    requireThat(pointer && pointer.expiresAt.toMillis() > Date.now(), 403, unavailable);
    const row = (await grants.doc(pointer.grant).get()).data();
    requireThat(row && row.expiresAt.toMillis() > Date.now(), 403, unavailable);
    return { row, id: pointer.grant };
  }
  async function start(data, ip) {
    const { index } = identity(data);
    await limit("outside:start:" + ip, 45, 600000);
    await limit("outside:sms:" + index.id, 5, 600000);
    await active(index);
    return { ready: true };
  }
  async function enter(data, ip, req) {
    const { index, phone } = identity(data);
    await limit("outside:enter:" + ip, 60, 600000);
    const proof = await bearer(req);
    requireThat(proof.firebase.sign_in_provider === "phone" && proof.phone_number === phone &&
      proof.auth_time * 1000 > Date.now() - 5 * 60000, 403, "Verify this mobile number again.");
    const {row, id} = await active(index);
    requireThat(!row.startsAt || proof.auth_time >= row.startsAt.seconds, 403, "Verify this mobile number again.");
    // Track only a phone-only verifier created for a Rainlight guest grant.
    const user = await auth.getUser(proof.uid);
    if (row.phoneKey && row.startsAt && Date.parse(user.metadata.creationTime) >= row.startsAt.toMillis() - 1000 &&
        isGuestVerifier(user, row.phoneKey) && !(await db.doc("accounts/" + user.uid).get()).exists) {
      await db.doc("outsidePhoneVerifiers/" + row.phoneKey).set({ uid: user.uid });
    }
    return workspaceToken(row.uid, id);
  }
  async function workspaceToken(uid, id) {
    const token = await auth.createCustomToken(uid, {rainlightVerified: true, outsideGrant: id});
    return { token };
  }
  async function enterLocalFixture(data) {
    // Only the emulator-only account route calls this after checking fixture credentials.
    const { index } = identity(data);
    const {row, id} = await active(index);
    return workspaceToken(row.uid, id);
  }
  function isGuestVerifier(user, key) {
    return !user.email && user.phoneNumber && phoneKey(user.phoneNumber) === key &&
      user.providerData.length === 1 && user.providerData[0].providerId === "phone";
  }
  async function clearVerifier(row) {
    if (!row.phoneKey) return;
    const ref = db.doc("outsidePhoneVerifiers/" + row.phoneKey);
    const tracked = (await ref.get()).data();
    if (!tracked) return;
    const samePhone = await grants.where("phoneKey", "==", row.phoneKey).get();
    if (samePhone.docs.some(d => d.get("expiresAt").toMillis() > Date.now())) return;
    try {
      const user = await auth.getUser(tracked.uid);
      if (isGuestVerifier(user, row.phoneKey) && !(await db.doc("accounts/" + user.uid).get()).exists)
        await auth.deleteUser(user.uid);
    } catch (e) { if (e.code !== "auth/user-not-found") throw e; }
    await db.runTransaction(async tx => {
      if ((await tx.get(ref)).get("uid") === tracked.uid) tx.delete(ref);
    });
  }
  async function cleanup() {
    for (;;) {
      const expired = await grants.where("expiresAt", "<=", Timestamp.now()).limit(100).get();
      if (expired.empty) return;
      for (const doc of expired.docs) {
        const row = doc.data();
        await clearVerifier(row);
        try { await auth.deleteUser(row.uid); }
        catch (e) { if (e.code !== "auth/user-not-found") throw e; }
        await db.runTransaction(async tx => {
          const index = db.doc("outsideLookup/" + row.lookup);
          const pointer = (await tx.get(index)).data();
          if (pointer?.grant === doc.id) tx.delete(index);
          tx.delete(db.doc("organizations/" + row.org + "/members/" + row.uid));
          tx.delete(db.doc("accounts/" + row.uid));
          tx.delete(doc.ref);
        });
      }
    }
  }
  return { grant, start, enter, enterLocalFixture, cleanup };
}

