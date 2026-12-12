// Provision an isolated fixture on loopback. Read name, alias and PIN from stdin.
import {readFileSync} from "node:fs";
import {execFileSync} from "node:child_process";
import {createRequire} from "node:module";
import {aliasKey,pinVerifier} from "../functions/local_alias.mjs";
const require=createRequire(new URL("../functions/package.json",import.meta.url));
process.env.FIRESTORE_EMULATOR_HOST="127.0.0.1:18080";
process.env.FIREBASE_AUTH_EMULATOR_HOST="127.0.0.1:19099";
const {initializeApp,deleteApp}=require("firebase-admin/app");
const app=initializeApp({projectId:"demo-rainlight"});
const db=require("firebase-admin/firestore").getFirestore(app), auth=require("firebase-admin/auth").getAuth(app);
const {name,alias,pin,mobile,minutes,alternateAliases=[],fixedCode=false}=JSON.parse(readFileSync(0,"utf8").replace(/^\uFEFF/,""));
if (!/^[a-z][a-z0-9_.-]{2,31}$/.test(name) || !/^[^\s@]+@[^\s@]+$/.test(alias) ||
    !Array.isArray(alternateAliases) || alternateAliases.some(a=>typeof a!=="string" || !/^[a-z0-9_.@+-]{3,128}$/i.test(a)) ||
    !/^\d{4,8}$/.test(pin) || !/^\+[1-9]\d{7,14}$/.test(mobile) || !Number.isSafeInteger(minutes) || minutes<1)
  throw Error("Provide name, local sign-in alias, test PIN, synthetic mobile and duration in minutes.");
const key=aliasKey(alias), suffix=key.slice(0,12), org="qa-"+suffix;
const members=db.collection("organizations/"+org+"/members"), ids={};
const args=process.platform==="win32"?["/d","/c","dart","tool/seed_data.dart"]:["tool/seed_data.dart"];
const seed=JSON.parse(execFileSync(process.platform==="win32"?"cmd.exe":"dart",args,{cwd:new URL("../",import.meta.url),encoding:"utf8"}));
const logo=await require("sharp")(readFileSync(new URL("../assets/brand/logo.png",import.meta.url))).resize({height:160}).jpeg().toBuffer();
async function post(url,body,bearer) {
  const res=await fetch(url,{method:"POST",headers:{"Content-Type":"application/json",...(bearer?{Authorization:"Bearer "+bearer}:{})},body:JSON.stringify(body)});
  const result=await res.json(); if(!res.ok)throw Error("Fixture provisioning failed: "+(result.error?.message||result.error));return result;
}
try {
  for (const m of seed.members.filter(m=>m.role!=="outsideEmployee")) {
    const uid="qa_"+suffix+"_"+m.role, email=m.role.toLowerCase()+"."+suffix+"@rainlight.example";
    const username="qa_"+suffix+"_"+m.role.toLowerCase(), acct=db.doc("accounts/"+uid);
    const prior=(await acct.get()).data();
    if(prior && prior.org!==org) throw Error("Fixture account conflict.");
    let user;try{user=await auth.getUser(uid);}catch(e){if(e.code!=="auth/user-not-found")throw e;}
    if(user && user.email!==email)throw Error("Fixture Auth conflict.");
    if(!user)await auth.createUser({uid,displayName:name,email,emailVerified:true});
    const batch=db.batch();
    batch.set(acct,{org,username,hasAvatar:true});
    batch.set(acct.collection("private").doc("avatar"),{bytes:logo,contentType:"image/jpeg"});
    batch.set(members.doc(uid),{name,email,role:m.role,department:m.department,active:true});
    await batch.commit(); ids[m.role]=uid;
  }
  const guest={username:name,mobile};
  const verifier=await pinVerifier(pin);
  const aliasRefs=[...new Set([alias,...alternateAliases].map(aliasKey))].map(id=>db.doc("localRoleAliases/"+id));
  await db.runTransaction(async tx=>{
    for(const ref of aliasRefs){
      const previous=(await tx.get(ref)).data();
      if(previous && previous.roles?.manager!==ids.manager) throw Error("Local alias belongs to another fixture.");
    }
    for(const ref of aliasRefs)tx.set(ref,{...verifier,roles:ids,guest,fixedCode:fixedCode === true,primaryAlias:alias.trim().toLowerCase()});
  });
  // Issue the sample shift through the same authenticated manager endpoint the Flutter app uses.
  const lookup=(await db.doc("outsideLookup/"+aliasKey(name+":"+mobile)).get()).data();
  let grant=lookup && (await db.doc("outsideGrants/"+lookup.grant).get()).data();
  if(grant && grant.org!==org && grant.expiresAt.toMillis()>Date.now())throw Error("Guest pair belongs to another test workspace.");
  if(!grant || grant.expiresAt.toMillis()<=Date.now()){
    const session=await post("http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=test",
      {token:await auth.createCustomToken(ids.manager,{rainlightVerified:true}),returnSecureToken:true});
    const issued=await post("http://127.0.0.1:15001/demo-rainlight/us-central1/accountAccess/outsideGrant",{...guest,minutes},session.idToken);
    grant={uid:issued.uid,expiresAt:{toDate:()=>new Date(issued.expiresAt)}};
  }
  ids.outsideEmployee=grant.uid;
  const records=db.collection("organizations/"+org+"/records");
  for(const {id,owner,readers,assignees,...fields} of seed.records){
    const ref=records.doc(id);
    if(!(await ref.get()).exists)await ref.set({...fields,owner:ids[owner],readers:readers.map(r=>ids[r]),assignees:assignees.map(r=>ids[r])});
  }
  const brief=records.doc("call-"+grant.uid);
  if(!(await brief.get()).exists){
    const now=new Date().toISOString();
    await brief.set({kind:"task",owner:ids.manager,readers:[ids.manager,grant.uid],assignees:[grant.uid],
      title:"Check the event entrance",projectId:"",status:"assigned",revision:1,created:now,updated:now,
      fields:{notes:"Meet the crew lead at the entrance for the event briefing.",titleAr:"تفقّد مدخل الفعالية",
        notesAr:"قابل قائد الفريق عند المدخل لحضور الإحاطة الخاصة بالفعالية.",priority:"Normal"}});
  }
  console.log("Local fixture ready for 11 sections. Guest access ends "+grant.expiresAt.toDate().toISOString()+".");
}finally{await deleteApp(app);}

