import {createHash, randomBytes, scrypt, timingSafeEqual} from "node:crypto";
import {promisify} from "node:util";
const derive = promisify(scrypt);
export const aliasKey = alias => createHash("sha256").update(alias.trim().toLowerCase()).digest("hex");
export async function pinVerifier(pin) {
  const salt=randomBytes(16).toString("hex");
  return { salt, digest: (await derive(pin,salt,32)).toString("hex") };
}
export async function findLocalAlias(db, alias) {
  if (typeof alias !== "string" || alias.length > 128 || !alias.trim()) return;
  return (await db.doc("localRoleAliases/"+aliasKey(alias)).get()).data();
}

export async function verifyLocalPin(row, pin, requireThat) {
  requireThat(typeof pin === "string" && pin.length <= 128, 401,
    "Check your username or email and password.");
  const value=await derive(pin,row?.salt || "rainlight-local-test",32);
  requireThat(row && timingSafeEqual(value,Buffer.from(row.digest,"hex")),401,
    "Check your username or email and password.");
  return row;
}

export async function resolveAlias(db, alias, pin, requireThat) {
  return verifyLocalPin(await findLocalAlias(db, alias), pin, requireThat);
}

