const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname,'../lib/ebola_member_workspace.dart'),'utf8');
function script(name) {
  const m = source.match(new RegExp("const "+name+" = r'''([\\s\\S]*?)'''"));
  assert.ok(m, name);
  return m[1];
}
const chat = script('ebolaOpenChatScript'), gallery = script('ebolaOpenGalleryScript');
function setup({host='ebolascan.online',pathname='/dashboard.php',frameHost=host,
  framePath='/krishna.php',available=true,buttonReady=true,port=''}={}) {
  let opened = 0, clicks = 0;
  const dialog = {open:false};
  const button = {onclick: () => {},click:()=>{clicks++;dialog.open=true;}};
  if (!buttonReady) button.onclick = null;
  const frame = {contentWindow:{location:{origin:'https://'+frameHost,pathname:framePath}},
    contentDocument:{getElementById:k=>k==='ebVaultDialog'?dialog:k==='ebVaultOpen'?button:null}};
  return {ctx:{location:{protocol:'https:',hostname:host,origin:'https://'+host,pathname,port},
    document:{getElementById:k=>k==='mainChatbar'&&available?{}:k==='tvframe'?frame:null},
    window:{openTV:p=>{assert.equal(p,'/krishna.php');opened++;return true;}}},
    opened:()=>opened,clicks:()=>clicks};
}
let t=setup();
assert.equal(vm.runInNewContext(chat,t.ctx),true);
assert.equal(t.opened(),1);
assert.equal(vm.runInNewContext(gallery,t.ctx),true);
assert.equal(vm.runInNewContext(gallery,t.ctx),true);
assert.equal(t.clicks(),1);
for(const opts of [{host:'evil.example'},{pathname:'/login.php'},{port:'444'}]) {
  t=setup(opts);assert.equal(vm.runInNewContext(chat,t.ctx),false);
  assert.equal(vm.runInNewContext(gallery,t.ctx),false);assert.equal(t.clicks(),0);
}
for(const opts of [{frameHost:'evil.example'},{framePath:'/login.php'},{buttonReady:false}]) {
  t=setup(opts);assert.equal(vm.runInNewContext(gallery,t.ctx),false);
  assert.equal(t.clicks(),0);
}
t=setup({available:false});assert.equal(vm.runInNewContext(chat,t.ctx),false);
console.log('PASS existing chat and gallery controls, same-origin checks, no duplicate gallery action');
