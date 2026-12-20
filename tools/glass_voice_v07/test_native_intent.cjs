const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm');
const fixture=JSON.parse(fs.readFileSync(__dirname+'/catalogue_fixture.json','utf8'));
const group=Object.groupBy ? Object.groupBy(fixture,x=>x.section) :
 fixture.reduce((a,x)=>(a[x.section]??=[]).push(x)&&a,{});
const popups=Object.entries(group).map(([id,list])=>({id,querySelectorAll:()=>list.map(r=>({textContent:r.label,getAttribute:k=>k==='onclick'?r.action:null}))}));
const ctx={window:{},document:{querySelectorAll:()=>popups}};vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname+'/native_intent.js','utf8'),ctx);
const i=ctx.window.AIONGlassIntentV7;
assert.equal(i.catalogue().length,275);
let n=0;
for(const row of fixture){
 const matched=i.choose(row.prompt);
 assert.ok(matched,'No literal match '+row.prompt);
 assert.equal(matched.template,row.prompt);n++;
}
const tests=[
 ['Create 3D from image of a chair','three'],
 ['is photo ka 3d banao','three'],
 ['इस फोटो का 3डी बनाओ','three'],
 ['इस फोटो से वीडियो बनाओ','video'],
 ['is product ka video banao','video'],
 ['poster banao','image'],['website banao','website'],
 ['इस पीडीएफ को समझाओ','docs'],['Excel analyze karo','data'],
 ['Google search karo','search'],['AI agent banao','agent'],['android app banao','app']
];
for(const [q,section] of tests)assert.equal(i.choose(q)?.section,section,q);
for(const q of ['Hello how are you','Do not generate an image','3d mat banao','फोटो का 3डी मत बनाओ','How to create video from image','My friend said create video from image','What is a 3D model?'])assert.equal(i.choose(q),null,q);
assert.equal(i.navigation('open XR education'),'/xreducation.php');
assert.equal(i.navigation('open NFT marketplace'),'/nftmarketplace.php');
assert.equal(i.navigation('mint nft'),null);
console.log('PASS',n,'literal catalogue prompts,',tests.length,'voice aliases, negation / unrelated text, allowlisted navigation');
