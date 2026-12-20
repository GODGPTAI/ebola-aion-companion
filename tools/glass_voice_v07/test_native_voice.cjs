const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm');
const source=fs.readFileSync(__dirname+'/native_voice.js','utf8');
class FakeFile {constructor(parts,name,opts){this.parts=parts;this.name=name;this.type=opts.type;this.size=parts.reduce((n,p)=>n+p.byteLength,0);}}
const iframe={contentWindow:{}}, box={value:'',dispatchEvent(){}};
let sends=0;
const c={location:{protocol:'https:',pathname:'/dashboard.php',hostname:'ebolascan.online',port:'',origin:'https://ebolascan.online'},
 PHP_USER_CODE:'MEMBER1',document:{getElementById:i=>i==='prompt'?box:iframe},
 window:{}, selectedFiles:[],isSending:false,deliveryAwaitingAck:false,aionVoiceRecognition:null,aionVoiceConversationPending:false,
 aionVoiceLastLanguage:'', File:FakeFile,Uint8Array,atob,Event:class{},addFiles:f=>c.selectedFiles.push(...f),
 setBrainMode(){},stopAllAionSounds(){},sendToAI(){sends++;c.window.AIONNativeVoiceV3.bind('req_'+sends);box.value='';c.selectedFiles=[];return Promise.resolve();}};
vm.createContext(c); vm.runInContext(source,c);const b=c.window.AIONNativeVoiceV3;
const id='glass_'+'a'.repeat(32), id2='glass_'+'b'.repeat(32);
const event=(data,origin=c.location.origin,src=iframe.contentWindow)=>({data,origin,source:src});
assert.equal(b.ready('WRONG'),false);assert.equal(b.ready('MEMBER1'),true);
box.value='manual draft';assert.equal(b.submit('MEMBER1',id,'hello','hi-IN'),false);box.value='';
assert.equal(b.begin('MEMBER1',id,{name:'glass_photo.png',size:3}),true);
assert.equal(b.append('MEMBER1',id,1,'AQID'),false);
assert.equal(b.append('MEMBER1',id,0,'AQID'),true);
assert.equal(b.finish('MEMBER1',id),true);assert.equal(c.selectedFiles.length,1);assert.equal(sends,0);
assert.equal(b.submit('MEMBER1',id2,'explain this','hi-IN'),true);assert.equal(sends,1);
assert.equal(b.submit('MEMBER1',id,'duplicate','hi-IN'),false);
assert.equal(b.blocksManual(),true);
assert.equal(b.event(event({type:'KRISHNA_VOICE_REPLY',request_id:'wrong',reply:'bad'})),false);
assert.equal(b.event(event({type:'KRISHNA_VOICE_REPLY',request_id:'req_1',reply:'bad'},'https://elsewhere.invalid')),false);
assert.equal(b.event(event({type:'KRISHNA_VOICE_REPLY',request_id:'req_1',reply:'bad'},c.location.origin,{})),false);
assert.equal(b.take('MEMBER1',id2).status,'pending');
assert.equal(b.event(event({type:'KRISHNA_VOICE_REPLY',request_id:'req_1',reply:'सही उत्तर',language:'hi-IN'})),true);
assert.equal(b.take('MEMBER1',id2).reply,'सही उत्तर');
assert.equal(b.ready('MEMBER1'),true);
assert.equal(b.submit('MEMBER1',id,'follow-up','hi-IN'),true);assert.equal(sends,2);
assert.equal(b.event(event({type:'KRISHNA_FINISHED',request_id:'req_2'})),true);
assert.equal(b.take('MEMBER1',id).status,'screen');
assert.equal(b.ready('MEMBER1'),true);
c.location.pathname='/login.php';assert.equal(b.ready('MEMBER1'),false);
console.log('PASS native bridge: session, draft, attachment only, duplicate prevention, origin/source/id, completed real reply, follow-up, no synthetic reply');
