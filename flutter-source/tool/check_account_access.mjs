// Exercises only the loopback emulators and the local test inbox.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { setTimeout as pause } from "node:timers/promises";
import { createRequire } from "node:module";

const require = createRequire(
  new URL("../functions/package.json", import.meta.url),
);
const sharp = require("sharp");
const base = "http://127.0.0.1:15001/demo-rainlight/us-central1/accountAccess/";
const identity =
  "http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:";
const documents =
  "http://127.0.0.1:18080/v1/projects/demo-rainlight/databases/(default)/documents/";
const inbox = "http://127.0.0.1:1080/email";
const password = randomBytes(18).toString("hex");
async function post(url, body) {
  const r = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  const text = await r.text();
  let data;
  try {
    data = JSON.parse(text);
  } catch {
    data = { error: text.slice(0, 200) };
  }
  return { status: r.status, data };
}
async function call(path, body, status = 200) {
  const r = await post(base + path, body);
  assert.equal(
    r.status,
    status,
    path + " " + r.status + " " + (r.data.error || ""),
  );
  return r.data;
}
async function delivered(email, skipId = "") {
  for (let i = 0; i < 40; i++) {
    const list = await (await fetch(inbox)).json();
    const m = list.find(
      (m) => m.id !== skipId && m.to.some((to) => to.address === email),
    );
    if (m) {
      const message = await (await fetch(inbox + "/" + m.id)).json();
      return { id: m.id, code: message.text.match(/code is (\d{6})/)[1] };
    }
    await pause(200);
  }
  throw Error("Mail was not captured");
}
async function read(path, token) {
  return fetch(documents + path, {
    headers: { Authorization: "Bearer " + token },
  });
}
const png = (
  await sharp({
    create: { width: 30, height: 30, channels: 3, background: "#001142" },
  })
    .png()
    .toBuffer()
).toString("base64");
for (const role of ["designer3d", "graphicDesigner"]) {
  const username = "rl_" + randomBytes(5).toString("hex"),
    email = username + "@rainlight.example";
  const login = { mode: "login", identity: username, password, role };
  const first = await call("begin", {
    mode: "register",
    identity: email,
    username,
    password,
    role,
  });
  await call("resend", { handle: first.handle }, 429);
  const mail = await delivered(email);
  const raw = await post(identity + "signInWithPassword?key=test", {
    email,
    password,
    returnSecureToken: true,
  });
  assert.equal(raw.status, 200);
  assert.equal(
    (await read("accounts/" + raw.data.localId, raw.data.idToken)).status,
    403,
  );
  const wrong = mail.code === "000000" ? "000001" : "000000";
  await call("verify", { handle: first.handle, code: wrong }, 400);
  const verified = await call("verify", {
    handle: first.handle,
    code: mail.code,
  });
  assert.equal(verified.needsProfile, true);
  const payload = {
    handle: first.handle,
    proof: verified.proof,
    displayName: "Local Test Designer",
    username,
  };
  await call("finish", payload, 400);
  const result = await call("finish", { ...payload, photo: png });
  await call("finish", { ...payload, photo: png }, 410);
  const session = await post(identity + "signInWithCustomToken?key=test", {
    token: result.token,
    returnSecureToken: true,
  });
  assert.equal(session.status, 200);
  const uid = raw.data.localId,
    token = session.data.idToken;
  const profile = await (
    await read("organizations/rainlight/members/" + uid, token)
  ).json();
  assert.equal(profile.fields.role.stringValue, role);
  assert.ok(
    (await (await read("accounts/" + uid + "/private/avatar", token)).json())
      .fields.bytes.bytesValue,
  );
  const refresh = await fetch(
    "http://127.0.0.1:19099/securetoken.googleapis.com/v1/token?key=test",
    {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "refresh_token",
        refresh_token: session.data.refreshToken,
      }),
    },
  );
  const refreshed = await refresh.json();
  assert.equal(refresh.status, 200);
  assert.equal((await read("accounts/" + uid, refreshed.id_token)).status, 200);
  await call("begin", { ...login, role: "superAdmin" }, 403);
  const again = await call("begin", login);
  const msg = await delivered(email, mail.id);
  const check = await call("verify", { handle: again.handle, code: msg.code });
  assert.equal(check.needsProfile, false);
  await call("finish", { handle: again.handle, proof: check.proof });
  console.log(
    role +
      ": registration, real SMTP capture, photo, separate section, session refresh and username sign-in passed.",
  );
}
