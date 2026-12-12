// Exercises only the local Rainlight emulators.
import assert from "node:assert/strict";
import {randomBytes, randomInt} from "node:crypto";
import {createRequire} from "node:module";
import {outsideAccess} from "../functions/outside_access.mjs";
const require = createRequire(new URL("../functions/package.json", import.meta.url));
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:18080";
process.env.FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:19099";
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const instance = initializeApp({projectId:"demo-rainlight"});
const auth = require("firebase-admin/auth").getAuth(instance), db = getFirestore(instance);
const base = "http://127.0.0.1:15001/demo-rainlight/us-central1/accountAccess/";
const authHost = "http://127.0.0.1:19099";
const identity = authHost + "/identitytoolkit.googleapis.com/v1/accounts:";
const docs = "http://127.0.0.1:18080/v1/projects/demo-rainlight/databases/(default)/documents/";
async function post(url, data, expected, bearer) {
  const res = await fetch(url,{method:"POST",headers:{"Content-Type":"application/json",
    ...(bearer ? {Authorization:"Bearer " + bearer} : {})},body:JSON.stringify(data)});
  const body = await res.json();
  assert.equal(res.status, expected, url.split("/").pop() + " " + (typeof body.error === "string" ? body.error : body.error?.message || ""));
  return body;
}
async function custom(token) {
  return post(identity+"signInWithCustomToken?key=test",{token,returnSecureToken:true},200);
}
async function read(path,token,expected){
  const r = await fetch(docs+path,{headers:{Authorization:"Bearer "+token}});
  assert.equal(r.status,expected,path);
}
const id = randomBytes(6).toString("hex"), username="crew"+id, mobile="+1555"+randomInt(1000000,10000000);
const manager="test_manager_"+id, org="crew_test_"+id;
const managerAcct=db.doc("accounts/"+manager), members=db.collection("organizations/"+org+"/members");
const grant={username,mobile,minutes:75};
try {
  await managerAcct.set({org});
  await members.doc(manager).set({active:true,role:"manager",name:"Test Manager"});
  const managerToken=(await custom(await auth.createCustomToken(manager,{rainlightVerified:true}))).idToken;
  await post(base+"outsideGrant",grant,401);
  await post(base+"outsideStart",{username,mobile},403);
  await post(base+"outsideGrant",{...grant,minutes:0},400,managerToken);
  const assigned=await post(base+"outsideGrant",grant,200,managerToken);
  assert.ok(Math.abs(Date.parse(assigned.expiresAt)-Date.now()-75*60000)<10000);
  await post(base+"outsideGrant",grant,409,managerToken);
  await post(base+"outsideStart",{username,mobile},200);
  const challenge=await post(identity+"sendVerificationCode?key=test",{phoneNumber:mobile},200);
  const inbox=await (await fetch(authHost+"/emulator/v1/projects/demo-rainlight/verificationCodes")).json();
  const code=inbox.verificationCodes.find(v=>v.sessionInfo===challenge.sessionInfo).code;
  const phone=await post(identity+"signInWithPhoneNumber?key=test",{sessionInfo:challenge.sessionInfo,code},200);
  await post(base+"outsideEnter",{username,mobile:"+15550102030"},403,phone.idToken);
  await post(base+"outsideEnter",grant,403,managerToken);
  await read("accounts/"+assigned.uid,phone.idToken,403);
  const exchanged=await post(base+"outsideEnter",grant,200,phone.idToken);
  const workspace=await custom(exchanged.token);
  assert.equal(JSON.parse(Buffer.from(workspace.idToken.split(".")[1],"base64url")).sub,assigned.uid);
  const token=workspace.idToken, record="organizations/"+org+"/records/";
  for(const [key,data] of Object.entries({own:{kind:"task",readers:[assigned.uid]},unshared:{kind:"task",readers:[manager]},finance:{kind:"invoice",readers:[assigned.uid]}}))
    await db.doc(record+key).set(data);
  await read(record+"own",token,200);
  await read(record+"unshared",token,403);
  await read(record+"finance",token,403);
  await read("organizations/"+org+"/members/"+manager,token,403);
  await post(base+"outsideGrant",grant,403,token);
  const member=members.doc(assigned.uid), grantId=(await member.get()).get("outsideGrant");
  const ref=db.doc("outsideGrants/"+grantId), index=db.doc("outsideLookup/"+(await ref.get()).get("lookup"));
  const past={expiresAt:Timestamp.fromMillis(Date.now()-1000)};
  const batch=db.batch();for(const doc of [member,ref,index])batch.update(doc,past);await batch.commit();
  await read(record+"own",token,403);
  await read("accounts/"+assigned.uid,token,403);
  await post(base+"outsideStart",grant,403);
  await post(base+"outsideEnter",grant,403,phone.idToken);
  const next=await post(base+"outsideGrant",grant,200,managerToken);
  assert.notEqual(next.uid,assigned.uid);
  await outsideAccess({db,auth}).cleanup();
  assert.equal((await member.get()).exists,false);
  assert.equal((await ref.get()).exists,false);
  assert.equal((await db.doc("accounts/"+assigned.uid).get()).exists,false);
  await assert.rejects(auth.getUser(assigned.uid),e=>e.code==="auth/user-not-found");
  assert.equal((await members.doc(next.uid).get()).exists,true);
  await read("accounts/"+next.uid,token,403);
  const nextGrant=db.doc("outsideGrants/"+(await members.doc(next.uid).get()).get("outsideGrant"));
  await nextGrant.update(past);await outsideAccess({db,auth}).cleanup();
  await assert.rejects(auth.getUser(phone.localId),e=>e.code==="auth/user-not-found");
  console.log("Verified manager duration, SMS identity, assignment-only reads, server expiry, cleanup and isolated rehire.");
} finally {
  await db.recursiveDelete(db.doc("organizations/"+org));
  await managerAcct.delete();
  await auth.deleteUser(manager).catch(()=>{});
  await deleteApp(instance);
}

