// Read the local fixture identity from stdin. Challenge codes stay on loopback.
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const c=JSON.parse(readFileSync(0,"utf8").replace(/^\uFEFF/,""));
const base="http://127.0.0.1:15001/demo-rainlight/us-central1/accountAccess/";
const auth="http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:";
const docs="http://127.0.0.1:18080/v1/projects/demo-rainlight/databases/(default)/documents/";
async function post(url,body,expected=200,token) {
  const r=await fetch(url,{method:"POST",headers:{"Content-Type":"application/json",...(token?{Authorization:"Bearer "+token}:{})},body:JSON.stringify(body)});
  const data=await r.json();assert.equal(r.status,expected,url.split("/").pop()+" "+(data.error?.message||data.error||""));return data;
}
async function access(token,role) {
  const session=await post(auth+"signInWithCustomToken?key=test",{token,returnSecureToken:true});
  const uid=JSON.parse(Buffer.from(session.idToken.split(".")[1],"base64url")).sub;
  const get=async path=>{
    const result=await fetch(docs+path,{headers:{Authorization:"Bearer "+session.idToken}});
    assert.equal(result.status,200);return (await result.json()).fields;
  };
  const account=await get("accounts/"+uid);
  const member=await get("organizations/"+account.org.stringValue+"/members/"+uid);
  assert.equal(member.role.stringValue,role);assert.equal(member.name.stringValue,c.name);
  if(role==="outsideEmployee")assert.ok(Date.parse(member.expiresAt.timestampValue)>Date.now());
  else assert.equal(account.hasAvatar.booleanValue,true);
  return uid;
}
const roles=["superAdmin","admin","manager","teamLeader","employee","client","designer3d","graphicDesigner","sales","hr"];
const used=new Set();
for(const role of roles) {
  const identity = role === "manager" ? c.alternateAliases?.[0] || c.alias : c.alias;
  const body={mode:"login",role,identity,password:c.pin};
  if(role===roles[0]) await post(base+"begin",{...body,password:"incorrect"},401);
  const {handle,email,codeLength}=await post(base+"begin",body);
  let code;
  if (c.fixedCode === true) {
    assert.equal(codeLength, 4);
    if (role === roles[0]) await post(base+"verify",{handle,code:"0001"},400);
    code = "0000";
  } else {
    const msgs=await (await fetch("http://127.0.0.1:1080/email")).json();
    const msg=msgs.filter(m=>m.to?.some(t=>t.address.toLowerCase()===email.toLowerCase())).sort((a,b)=>Date.parse(b.time)-Date.parse(a.time))[0];
    assert.ok(msg,"Expected captured email");
    const mail=await (await fetch("http://127.0.0.1:1080/email/"+msg.id)).json();
    code=mail.text.match(/code is (\d{6})/)[1];
  }
  const proof=await post(base+"verify",{handle,code});
  const result=await post(base+"finish",{handle,proof:proof.proof});
  used.add(await access(result.token,role));
}
if (c.alternateAliases?.length) {
  await post(base+"begin",{mode:"register",role:"employee",identity:c.alias,username:c.name,password:c.pin},409);
}
const guest=await post(base+"localGuestDetails",{identity:c.alias,pin:c.pin});
await post(base+"outsideStart",guest);
let result;
if(c.fixedCode === true) {
  const payload={identity:c.alternateAliases?.[0] || c.alias,pin:c.pin};
  assert.equal(guest.codeLength,4);
  await post(base+"localGuestVerify",{...payload,code:"0001"},400);
  result=await post(base+"localGuestVerify",{...payload,code:"0000"});
} else {
  const sms=await post(auth+"sendVerificationCode?key=test",{phoneNumber:guest.mobile});
  const inbox=await (await fetch("http://127.0.0.1:19099/emulator/v1/projects/demo-rainlight/verificationCodes")).json();
  const code=inbox.verificationCodes.find(m=>m.sessionInfo===sms.sessionInfo).code;
  const verified=await post(auth+"signInWithPhoneNumber?key=test",{sessionInfo:sms.sessionInfo,code});
  result=await post(base+"outsideEnter",guest,200,verified.idToken);
}
used.add(await access(result.token,"outsideEmployee"));
assert.equal(used.size,11);
console.log("Verified all 11 role sessions, profile names, " +
  (c.fixedCode === true ? "the fixed test code" : "email and SMS codes") + ", and the crew deadline.");

