const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../lib/ebola_spatial_bridge.dart'), 'utf8').split("r'''")[1].split("'''")[0].trim();
function fixture(overrides = {}) {
  const fields = {fileInput:{disabled:false}, prompt:{value:''}, ws29Prompt:{value:''}, scanConsent:{checked:true}};
  const state = {photo:null,model:null,job:null,submitting:false,sourceEpoch:0};
  const AION = {files:[]};
  let count = 0;
  const ctx = {
    window:{}, location:{protocol:'https:',hostname:'ebolascan.online',port:'',pathname:'/3dworkspace.php'},
    OWNER:'EBOLA000001', state, AION, ws29:{simple:true}, ws30:{}, ws31:{pending:false}, q23:{recording:false},
    mgLocked:()=>false, document:{getElementById:id=>fields[id]}, File, atob,
    uploadKind:'product',pendingUploadKind:'product',
    previewFiles:files=>{count++; state.photo=files[0]; AION.files=files; state.sourceEpoch++;},
    ...overrides
  };
  vm.createContext(ctx);
  const call = (method, args) => vm.runInContext(source+'('+JSON.stringify(method)+','+JSON.stringify(args)+')',ctx);
  return {ctx,fields,state,call,count:()=>count};
}
const base = ['EBOLA000001','test'];
function begin(f, size=3){return f.call('begin',[...base,'image/png',size]);}
function append(f, seq=0, value='YWJj'){return f.call('append',[...base,seq,value]);}
function finish(f){return f.call('finish',base);}
let passed=0;
function test(name, fn){fn();passed++; console.log('PASS',name);}
test('one image exact byte selection, no automatic generation',()=>{
  const f=fixture();assert.equal(begin(f),true);assert.equal(append(f),true);assert.equal(finish(f),true);
  assert.equal(f.count(),1);assert.equal(f.state.photo.size,3);assert.equal(f.state.photo.type,'image/png');
  assert.equal(f.ctx.uploadKind,'other');assert.equal(f.fields.scanConsent.checked,false);
  assert.equal(finish(f),false);assert.equal(f.count(),1);
});
test('wrong owner denied',()=>{const f=fixture({OWNER:'EBOLA000002'});assert.equal(begin(f),false);});
test('guest denied',()=>{assert.equal(begin(fixture({OWNER:''})),false);});
test('wrong page denied',()=>{const f=fixture();f.ctx.location.pathname='/krishna.php';assert.equal(begin(f),false);});
test('wrong origin denied',()=>{const f=fixture();f.ctx.location.hostname='example.org';assert.equal(begin(f),false);});
test('HTTP denied',()=>{const f=fixture();f.ctx.location.protocol='http:';assert.equal(begin(f),false);});
test('invalid MIME and size denied',()=>{const f=fixture();assert.equal(f.call('begin',[...base,'video/mp4',3]),false);assert.equal(begin(f,6291457),false);assert.equal(begin(f,0),false);});
test('busy operation denied',()=>{assert.equal(begin(fixture({mgLocked:()=>true})),false);});
test('old photo and prompt protected',()=>{let f=fixture();f.state.photo={};assert.equal(begin(f),false);f=fixture();f.fields.ws29Prompt.value='my draft';assert.equal(begin(f),false);});
test('loaded model protected',()=>{const f=fixture();f.state.model={};assert.equal(begin(f),false);});
test('wrong sequence aborts',()=>{const f=fixture();assert.equal(begin(f),true);assert.equal(append(f,1),false);assert.equal(finish(f),false);});
test('truncated data rejected',()=>{const f=fixture();assert.equal(begin(f,4),true);assert.equal(append(f),true);assert.equal(finish(f),false);});
test('overlength data rejected',()=>{const f=fixture();assert.equal(begin(f,2),true);assert.equal(append(f),false);assert.equal(finish(f),false);});
test('source epoch change cancels transfer',()=>{const f=fixture();assert.equal(begin(f),true);f.state.sourceEpoch++;assert.equal(append(f),false);});
test('abort never selects image',()=>{const f=fixture();assert.equal(begin(f),true);assert.equal(f.call('abort',base),true);assert.equal(append(f),false);assert.equal(f.count(),0);});
test('draft added mid-transfer blocks completion',()=>{const f=fixture();assert.equal(begin(f),true);assert.equal(append(f),true);f.fields.prompt.value='new draft';assert.equal(finish(f),false);assert.equal(f.count(),0);});
test('account change mid-transfer blocks completion',()=>{const f=fixture();assert.equal(begin(f),true);assert.equal(append(f),true);f.ctx.OWNER='EBOLA000002';assert.equal(finish(f),false);assert.equal(f.count(),0);});
test('multiple chunks preserve byte length',()=>{const f=fixture();assert.equal(begin(f,6),true);assert.equal(append(f),true);assert.equal(append(f,1,'ZGVm'),true);assert.equal(finish(f),true);assert.equal(f.state.photo.size,6);});
console.log(passed+' bridge tests passed. No network or wallet operation.');
