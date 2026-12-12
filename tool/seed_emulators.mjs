// Only the local demo project is reachable from this script.
import {execFileSync} from 'node:child_process';
const project='demo-rainlight', org='rainlight';
const dart=process.env.DART_EXECUTABLE || (process.platform==='win32'?'cmd.exe':'dart');
const args=process.platform==='win32' && !process.env.DART_EXECUTABLE ? ['/d','/c','dart','tool/seed_data.dart'] : ['tool/seed_data.dart'];
const {members,records}=JSON.parse(execFileSync(dart,args,{encoding:'utf8'}));
const base='http://127.0.0.1:18080/v1/projects/'+project+'/databases/(default)/documents/';
const headers={Authorization:'Bearer owner','Content-Type':'application/json'};
function val(x){if(x==null)return {nullValue:null};if(Array.isArray(x))return {arrayValue:{values:x.map(val)}};if(typeof x==='object')return {mapValue:{fields:fields(x)}};if(typeof x==='number')return {integerValue:String(x)};if(typeof x==='boolean')return {booleanValue:x};return {stringValue:x};}
function fields(x){return Object.fromEntries(Object.entries(x).map(([k,v])=>[k,val(v)]));}
async function put(path,data){const r=await fetch(base+path+'?currentDocument.exists=false',{method:'PATCH',headers,body:JSON.stringify({fields:fields(data)})});if(!r.ok && ![400,409,412].includes(r.status))throw Error(await r.text());if(!r.ok && !(await fetch(base+path,{headers})).ok)throw Error('Could not seed '+path);}
for(const {uid,...m} of members.filter(m=>m.role!=='outsideEmployee')){
 const r=await fetch('http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/projects/'+project+'/accounts',{method:'POST',headers,body:JSON.stringify({localId:uid,email:m.email,password:'RainlightDemo1!',displayName:m.name,emailVerified:true})});
 if(!r.ok && !/DUPLICATE|EXISTS/.test(await r.text()))throw Error('Could not seed Auth account '+uid);
 await put('accounts/'+uid,{org});await put('organizations/'+org+'/members/'+uid,{...m,active:true});
}
for(const {id,...d} of records)await put('organizations/'+org+'/records/'+id,d);
console.log('Ready: '+members.filter(m=>m.role!=='outsideEmployee').length+' Rainlight users and '+records.length+' example records.');
