import {
  createHash,
  createHmac,
  randomBytes,
  randomInt,
  timingSafeEqual,
} from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { onRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { findLocalAlias, resolveAlias, verifyLocalPin } from "./local_alias.mjs";
import { outsideAccess } from "./outside_access.mjs";
import nodemailer from "nodemailer";
import sharp from "sharp";

initializeApp();
const db = getFirestore(),
  auth = getAuth();
const local =
  process.env.FUNCTIONS_EMULATOR === "true" &&
  Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST);
const localFixtures = local && Boolean(process.env.FIRESTORE_EMULATOR_HOST) && process.env.GCLOUD_PROJECT === "demo-rainlight";
const openRoles = new Set([
  "employee",
  "client",
  "designer3d",
  "graphicDesigner",
  "sales",
]);
const roles = new Set([
  ...openRoles,
  "admin",
  "superAdmin",
  "manager",
  "teamLeader",
  "hr",
]);
const orgDefault = process.env.RAINLIGHT_ORG || "rainlight";
const fixedTestCode = "0000";
const ttl = 10 * 60_000,
  cooldown = 60_000;
const hash = (v) => createHash("sha256").update(v).digest("hex");
const mac = (handle, v) => createHmac("sha256", handle).update(v).digest("hex");
const equal = (a, b) =>
  typeof a === "string" &&
  typeof b === "string" &&
  a.length === b.length &&
  timingSafeEqual(Buffer.from(a), Buffer.from(b));
const validUser = (s) => /^[a-z0-9][a-z0-9_.-]{2,31}$/.test(s);
const lower = (s) => (typeof s === "string" ? s.trim().toLowerCase() : "");
class Problem extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}
function requireThat(ok, status, message) {
  if (!ok) throw new Problem(status, message);
}
const invalid = "Check your username or email and password.";
function checkedHandle(value) {
  requireThat(
    typeof value === "string" && /^[a-f0-9]{64}$/.test(value),
    400,
    "Start sign-in again.",
  );
  return value;
}
async function limit(key, max, windowMs) {
  const ref = db.collection("authRateLimits").doc(hash(key));
  await db.runTransaction(async (tx) => {
    const row = (await tx.get(ref)).data(),
      now = Date.now();
    const fresh = !row || now >= row.until;
    requireThat(
      fresh || row.count < max,
      429,
      "Too many requests. Please try again later.",
    );
    tx.set(ref, {
      count: fresh ? 1 : row.count + 1,
      until: fresh ? now + windowMs : row.until,
      expiresAt: Timestamp.fromMillis(now + windowMs),
    });
  });
}
async function emailCode(email, code) {
  const host = local ? "127.0.0.1" : process.env.SMTP_HOST;
  const user = process.env.SMTP_USER,
    pass = process.env.SMTP_PASSWORD;
  requireThat(
    host && (local || (process.env.SMTP_FROM && user && pass)),
    503,
    "Email delivery is unavailable. Please try again later.",
  );
  const port = local ? 1025 : Number(process.env.SMTP_PORT || 587);
  const mail = nodemailer.createTransport({
    host,
    port,
    secure: !local && port === 465,
    requireTLS: !local && port !== 465,
    ...(local ? {} : { auth: { user, pass } }),
    connectionTimeout: 10000,
    socketTimeout: 15000,
  });
  await mail.sendMail({
    from: local
      ? "Rainlight <accounts@rainlight.example>"
      : process.env.SMTP_FROM,
    to: email,
    subject: "Your Rainlight verification code",
    text:
      "Your Rainlight verification code is " +
      code +
      ". It expires in 10 minutes. If you did not request this code, you can ignore this email.",
  });
}
async function passwordLogin(email, password) {
  const host = local
    ? "http://" +
      process.env.FIREBASE_AUTH_EMULATOR_HOST +
      "/identitytoolkit.googleapis.com"
    : "https://identitytoolkit.googleapis.com";
  const key = local ? "development-api-key" : process.env.FIREBASE_WEB_API_KEY;
  requireThat(key, 503, "Account sign-in is unavailable.");
  const response = await fetch(
    host + "/v1/accounts:signInWithPassword?key=" + encodeURIComponent(key),
    {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
      signal: AbortSignal.timeout(12000),
    },
  );
  if (!response.ok) {
    requireThat(
      response.status < 500,
      503,
      "Sign-in is temporarily unavailable.",
    );
    throw new Problem(401, invalid);
  }
  return (await response.json()).localId;
}
async function membership(uid) {
  const account = (await db.doc("accounts/" + uid).get()).data();
  const org = account?.org || orgDefault;
  const ref = db.doc("organizations/" + org + "/members/" + uid);
  return { account, member: (await ref.get()).data(), org, ref };
}
function invitationValid(invite, email, role) {
  return (
    invite &&
    invite.email === email &&
    invite.role === role &&
    invite.active === true &&
    (!invite.expiresAt || invite.expiresAt.toMillis() > Date.now())
  );
}
function checkRole(account, member, role, invite, email) {
  requireThat(role !== "outsideEmployee", 403, "Sign in with your mobile number.");
  if (account || member) {
    requireThat(
      member?.active && member.role === role,
      403,
      "Choose your assigned section, or contact your administrator.",
    );
  } else {
    const eligible =
      invitationValid(invite, email, role) ||
      (local ? openRoles.has(role) : role === "client");
    requireThat(
      eligible,
      403,
      "Your company administrator must assign this section to your email.",
    );
  }
}
async function begin(data, ip) {
  const register = data.mode === "register",
    identity = lower(data.identity),
    username = lower(data.username);
  const role = data.role,
    password = data.password;
  requireThat(
    ["register", "login"].includes(data.mode) &&
      roles.has(role) &&
      identity.length > 0 &&
      identity.length <= 254 &&
      typeof password === "string" &&
      password.length > 0 &&
      password.length <= 256,
    400,
    "Enter your section and credentials.",
  );
  if (register)
    requireThat(
      validUser(username) &&
        /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(identity) &&
        password.length >= 8,
      400,
      "Enter a valid email, a 3–32 character username and a password of at least 8 characters.",
    );
  await limit("ip:" + ip, 80, 3600000);
  const fixture = localFixtures ? await findLocalAlias(db, identity) : null;
  if (localFixtures && register) {
    const reservedUsername = await findLocalAlias(db, username);
    requireThat(!fixture && !reservedUsername, 409, "This test account is ready. Choose Sign in.");
  }
  const identityKey = fixture ? fixture.primaryAlias || identity : identity;
  await limit("identity:" + identityKey + (fixture ? ":" + role : ""), 16, 900000);
  let email = identity;
  let fixtureUid;
  if (fixture) {
    await verifyLocalPin(fixture, password, requireThat);
    fixtureUid = fixture.roles[role];
    requireThat(typeof fixtureUid === "string", 403, "Choose your assigned section, or contact your administrator.");
    email = (await auth.getUser(fixtureUid)).email;
  } else if (!identity.includes("@")) {
    requireThat(validUser(identity), 401, invalid);
    const owner = (await db.doc("accountUsernames/" + identity).get()).data();
    requireThat(owner, 401, invalid);
    email = (await auth.getUser(owner.uid)).email;
  }
  let uid;
  if (register) {
    const invite = (
      await db.doc("accountInvitations/" + hash(email)).get()
    ).data();
    checkRole(null, null, role, invite, email);
    const taken = (await db.doc("accountUsernames/" + username).get()).exists;
    requireThat(
      !taken,
      409,
      "This username is already in use. Sign in or choose another.",
    );
    try {
      uid = (await auth.createUser({ email, password })).uid;
    } catch (e) {
      if (e.code !== "auth/email-already-exists") throw e;
      uid = await passwordLogin(email, password);
    }
  } else {
    uid = fixtureUid || await passwordLogin(email, password);
  }
  const { account, member } = await membership(uid);
  if (register)
    requireThat(!account, 409, "Your account already exists. Choose Sign in.");
  const invite = (
    await db.doc("accountInvitations/" + hash(email)).get()
  ).data();
  checkRole(account, member, role, invite, email);
  const handle = randomBytes(32).toString("hex"),
    id = hash(handle);
  const payload = {
    uid,
    email,
    role,
    username: register ? username : account?.username || "",
    state: "pending",
    fixedTest: fixture?.fixedCode === true,
    attempts: 0,
    deadline: Date.now() + ttl,
    expiresAt: Timestamp.fromMillis(Date.now() + 2 * ttl),
  };
  const ref = db.doc("accountChallenges/" + id);
  const code = payload.fixedTest ? fixedTestCode : String(randomInt(1000000)).padStart(6, "0");
  const ownerRef = db.doc("accountChallengeOwners/" + uid);
  await db.runTransaction(async (tx) => {
    const owner = (await tx.get(ownerRef)).data();
    requireThat(
      payload.fixedTest || !owner || Date.now() >= owner.nextSend,
      429,
      "Wait one minute before requesting another code.",
    );
    tx.set(ownerRef, { id, nextSend: Date.now() + cooldown });
    tx.create(ref, { ...payload, digest: mac(handle, code) });
  });
  if (payload.fixedTest) return { handle, codeLength: 4, resendAfter: 0 };
  try {
    await emailCode(email, code);
  } catch (e) {
    await expireFailedSend(ref, ownerRef, id);
    throw new Problem(503, "Could not deliver the code. Please try again.");
  }
  return { handle, email, resendAfter: 60 };
}
async function expireFailedSend(ref, ownerRef, id) {
  await db.runTransaction(async (tx) => {
    const owner = (await tx.get(ownerRef)).data();
    if (owner?.id === id) {
      tx.delete(ref);
      tx.delete(ownerRef);
    }
  });
}
async function resend(data) {
  const handle = checkedHandle(data.handle),
    id = hash(handle),
    ref = db.doc("accountChallenges/" + id);
  const code = String(randomInt(1000000)).padStart(6, "0");
  const email = await db.runTransaction(async (tx) => {
    const row = (await tx.get(ref)).data();
    requireThat(
      row?.state === "pending" && row.deadline > Date.now(),
      410,
      "Code expired. Start sign-in again.",
    );
    if (row.fixedTest && localFixtures) return null;
    const ownerRef = db.doc("accountChallengeOwners/" + row.uid),
      owner = (await tx.get(ownerRef)).data();
    requireThat(
      owner?.id === id,
      410,
      "A newer code was requested. Start sign-in again.",
    );
    requireThat(
      Date.now() >= owner.nextSend,
      429,
      "Wait one minute before requesting another code.",
    );
    requireThat(
      (row.resends || 0) < 3 && row.attempts < 5,
      429,
      "Start sign-in again to request a new code.",
    );
    tx.update(ref, {
      digest: mac(handle, code),
      resends: (row.resends || 0) + 1,
      deadline: Date.now() + ttl,
      expiresAt: Timestamp.fromMillis(Date.now() + 2 * ttl),
    });
    tx.update(ownerRef, { nextSend: Date.now() + cooldown });
    return row.email;
  });
  if (email === null) return { resendAfter: 0 };
  try {
    await emailCode(email, code);
  } catch {
    throw new Problem(
      503,
      "Could not deliver the new code. Wait a minute and resend.",
    );
  }
  return { resendAfter: 60 };
}
async function verify(data) {
  const handle = checkedHandle(data.handle),
    id = hash(handle),
    ref = db.doc("accountChallenges/" + id);
  requireThat(
    typeof data.code === "string" && /^(\d{4}|\d{6})$/.test(data.code),
    400,
    "Enter the six-digit email code.",
  );
  const proof = mac(handle, "verified:" + data.code);
  const row = await db.runTransaction(async (tx) => {
    const r = (await tx.get(ref)).data();
    requireThat(
      r && ["pending", "verified"].includes(r.state) && r.deadline > Date.now(),
      410,
      "Code expired. Start sign-in again.",
    );
    requireThat(r.fixedTest && localFixtures ? data.code.length === 4 : data.code.length === 6,
      400, "Enter the verification code.");
    const owner = (
      await tx.get(db.doc("accountChallengeOwners/" + r.uid))
    ).data();
    requireThat(
      owner?.id === id && r.attempts < 5,
      410,
      "Start sign-in again to request a new code.",
    );
    if (!equal(r.digest, mac(handle, data.code))) {
      tx.update(ref, { attempts: r.attempts + 1 });
      return null;
    }
    if (r.state === "pending")
      tx.update(ref, {
        state: "verified",
        proof: hash(proof),
        deadline: Date.now() + ttl,
      });
    return r;
  });
  requireThat(row, 400, "Incorrect verification code.");
  const { account, member } = await membership(row.uid);
  const invite = (
    await db.doc("accountInvitations/" + hash(row.email)).get()
  ).data();
  checkRole(account, member, row.role, invite, row.email);
  return {
    proof,
    needsProfile: !account?.hasAvatar || !account?.username,
    username: account?.username || row.username || "",
    displayName: member?.name || "",
  };
}
async function avatarBytes(input) {
  requireThat(
    typeof input === "string" && input.length <= 1400000,
    400,
    "Choose a photo under 1 MB after resizing.",
  );
  try {
    const img = sharp(Buffer.from(input, "base64"), {
      limitInputPixels: 16000000,
    });
    const meta = await img.metadata();
    requireThat(
      ["jpeg", "png", "webp"].includes(meta.format),
      400,
      "Choose a JPEG, PNG or WebP photo.",
    );
    return await img
      .rotate()
      .resize(192, 192, { fit: "cover" })
      .jpeg({ quality: 85 })
      .toBuffer();
  } catch {
    throw new Problem(400, "Choose a readable JPEG, PNG or WebP photo.");
  }
}
async function finish(data) {
  const handle = checkedHandle(data.handle),
    id = hash(handle),
    ref = db.doc("accountChallenges/" + id);
  const validate = (r) =>
    requireThat(
      r?.state === "verified" &&
        r.deadline > Date.now() &&
        typeof data.proof === "string" &&
        equal(r.proof, hash(data.proof)),
      410,
      "Verification expired. Start sign-in again.",
    );
  const initial = (await ref.get()).data();
  validate(initial);
  const { uid, role, email } = initial;
  const accountRef = db.doc("accounts/" + uid),
    ownerRef = db.doc("accountChallengeOwners/" + uid);
  const user = await auth.getUser(uid);
  requireThat(
    !user.disabled && lower(user.email) === lower(email),
    403,
    "Your account has changed. Start sign-in again.",
  );
  const photo = data.photo ? await avatarBytes(data.photo) : null;
  if (!user.emailVerified) await auth.updateUser(uid, { emailVerified: true });
  const token = await auth.createCustomToken(uid, { rainlightVerified: true });
  await db.runTransaction(async (tx) => {
    const [challengeDoc, accountDoc, ownerDoc] = await Promise.all([
      tx.get(ref),
      tx.get(accountRef),
      tx.get(ownerRef),
    ]);
    validate(challengeDoc.data());
    requireThat(ownerDoc.data()?.id === id, 410, "Start sign-in again.");
    const account = accountDoc.data(),
      org = account?.org || orgDefault,
      memberRef = db.doc("organizations/" + org + "/members/" + uid);
    const inviteRef = db.doc("accountInvitations/" + hash(email));
    const invite = (await tx.get(inviteRef)).data();
    const member = (await tx.get(memberRef)).data();
    checkRole(account, member, role, invite, email);
    const username =
      account?.username || lower(data.username || initial.username);
    requireThat(
      validUser(username),
      400,
      "Choose a username with 3–32 letters, numbers, dots, dashes or underscores.",
    );
    const usernameRef = db.doc("accountUsernames/" + username),
      existing = (await tx.get(usernameRef)).data();
    requireThat(
      !existing || existing.uid === uid,
      409,
      "This username is taken. Choose another.",
    );
    const name =
      member?.name ||
      (typeof data.displayName === "string" ? data.displayName.trim() : "") ||
      username;
    requireThat(
      name.length <= 80 && (account?.hasAvatar || photo),
      400,
      "Add your name and profile photo.",
    );
    tx.set(usernameRef, { uid });
    tx.set(accountRef, { org, username, hasAvatar: true }, { merge: true });
    if (!member && invitationValid(invite, email, role)) tx.delete(inviteRef);
    if (!member)
      tx.create(memberRef, {
        name,
        email,
        role,
        department: role,
        active: true,
      });
    if (photo)
      tx.set(accountRef.collection("private").doc("avatar"), {
        bytes: photo,
        contentType: "image/jpeg",
      });
    tx.delete(ref);
    tx.delete(ownerRef);
  });
  return { token };
}
const outside = outsideAccess({ db, auth, requireThat, limit });
export const expireOutsideAccess = onSchedule("every 1 minutes", () => outside.cleanup());
async function localGuestVerify(data, ip) {
  await limit("localGuestVerify:" + ip, 40, 900000);
  const fixture = await resolveAlias(db, data.identity, data.pin, requireThat);
  requireThat(fixture.fixedCode === true && data.code === fixedTestCode, 400, "Incorrect verification code.");
  return outside.enterLocalFixture(fixture.guest);
}
async function localGuestDetails(data, ip) {
  await limit("localGuest:" + ip, 20, 900000);
  const fixture = await resolveAlias(db, data.identity, data.pin, requireThat);
  return { ...fixture.guest, ...(fixture.fixedCode === true ? {codeLength: 4} : {}) };
}
const actions = { begin, resend, verify, finish, ...(localFixtures ? {localGuestDetails, localGuestVerify} : {}), outsideGrant: outside.grant,
  outsideStart: outside.start, outsideEnter: outside.enter };
export const accountAccess = onRequest(
  { region: "us-central1", cors: true, maxInstances: 10 },
  async (req, res) => {
    res.set("Cache-Control", "no-store");
    if (req.method !== "POST") {
      res.status(405).end();
      return;
    }
    try {
      const data = req.body || {};
      const route = req.path.split("/").filter(Boolean).pop();
      const action = actions[route];
      requireThat(
        typeof action === "function" &&
          Object.hasOwn(actions, route),
        404,
        "Unknown account action.",
      );
      res.json(await action(data, req.ip || "unknown", req));
    } catch (e) {
      const known = e instanceof Problem;
      if (!known) console.error("Account request failed", e.code || e.name);
      res
        .status(known ? e.status : 503)
        .json({
          error: known
            ? e.message
            : "Account service unavailable. Please try again.",
        });
    }
  },
);
