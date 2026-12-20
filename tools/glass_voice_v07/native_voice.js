// EBOLA_NATIVE_GLASS_V07 — existing authenticated mainchatbar only.
(function(){
  'use strict';
  let turn=null, launch=false, transfer=null, draft=null;
  const ownerOK=o=>location.protocol==='https:' && location.pathname==='/dashboard.php' &&
      ['ebolascan.online','www.ebolascan.online'].includes(location.hostname) && location.port==='' &&
      typeof o==='string' && o.length>0 && o===String(PHP_USER_CODE);
  const idOK=i=>typeof i==='string' && /^glass_[a-f0-9]{32}$/.test(i);
  const prompt=()=>document.getElementById('prompt');
  const idle=()=>!isSending && !deliveryAwaitingAck && !aionVoiceRecognition && !aionVoiceConversationPending;
  const clean=()=>prompt() && !prompt().value.trim();
  const ready=o=>ownerOK(o) && idle() && !turn && !transfer && clean();
  function begin(o,i,meta){
    if(!ready(o)||!idOK(i)||selectedFiles.length||!meta||!/^glass_photo\.(?:jpeg|jpg|png|webp)$/.test(meta.name)||
       !Number.isSafeInteger(meta.size)||meta.size<1||meta.size>25*1024*1024) return false;
    transfer={o,i,meta,parts:[],size:0};return true;
  }
  function append(o,i,index,b64){
    if(!ownerOK(o)||!transfer||transfer.o!==o||transfer.i!==i||index!==transfer.parts.length||
       typeof b64!=='string'||b64.length>90000) return false;
    try {
      const raw=atob(b64); const bytes=Uint8Array.from(raw,c=>c.charCodeAt(0));
      if(!bytes.length||transfer.size+bytes.length>transfer.meta.size) return false;
      transfer.parts.push(bytes); transfer.size+=bytes.length;return true;
    }catch(_){return false;}
  }
  function finish(o,i){
    if(!ownerOK(o)||!transfer||transfer.o!==o||transfer.i!==i)return false;
    const t=transfer;transfer=null;
    if(t.size!==t.meta.size||!idle()||!clean()||selectedFiles.length)return false;
    const ext=t.meta.name.split('.').pop();
    const file=new File(t.parts,t.meta.name,{type:ext==='png'?'image/png':ext==='webp'?'image/webp':'image/jpeg'});
    addFiles([file]);if(!selectedFiles.includes(file))return false;
    draft=file;window.AIONWearablePendingSource='smart_glasses';window.AIONWearablePendingKind='image';
    return true;
  }
  function submit(o,i,text,locale){
    if(!ready(o)||!idOK(i)||typeof text!=='string'||!text.trim()||text.length>1800||
       typeof locale!=='string'||! /^[a-zA-Z]{2,3}(?:[-_][a-zA-Z0-9]{2,8}){0,3}$/.test(locale))return false;
    const intent=window.AIONGlassIntentV7?.choose(text)||null;
    const destination=window.AIONGlassIntentV7?.navigation(text)||null;
    turn={o,i,rid:null,result:null,locale,intent};
    if(destination && !selectedFiles.length){
      const opened=openTV(destination);
      complete(opened?'navigation':'failed','');
      return true;
    }
    aionVoiceConversationPending=true;aionVoiceLastLanguage=locale.replace(/_/g,'-');
    window.AIONWearablePendingSource='smart_glasses';
    window.AIONWearablePendingKind=selectedFiles.length?'attachment':'voice_text';
    // Keep analytics/model selection/read-only detection out of accidental generation.
    // Explicit creation still goes through the existing KRISHNA and billing gates.
    const safeMode=intent?.section==='model'||intent?.section==='transcription'||
        (intent?.section==='face'&&/^Detect faces/i.test(intent.template))?'chat':intent?.mode||'chat';
    setBrainMode(safeMode,intent?.template||'general_chat');
    if(intent)showToast('Glass → '+intent.section+' / '+intent.label);

    prompt().value=text.trim();prompt().dispatchEvent(new Event('input',{bubbles:true}));
    launch=true;
    try {
      Promise.resolve(sendToAI()).then(()=>{
        if(turn&&turn.i===i&&!turn.rid&&!turn.result) complete('failed','');
      },()=>{if(turn&&turn.i===i&&!turn.result)complete(turn.rid?'unknown':'failed','');});
    }catch(_){complete('failed','');}
    finally{launch=false;}
    return true;
  }
  function complete(status,reply,language){
    if(!turn||turn.result)return;
    turn.result={status, reply:reply||'',language:language||turn.locale};
    aionVoiceConversationPending=false;
    stopAllAionSounds();
  }
  function event(e){
    const d=e.data,frame=document.getElementById('tvframe');
    if(!turn||!turn.rid||!frame||e.origin!==location.origin||e.source!==frame.contentWindow||
       !d||d.request_id!==turn.rid)return false;
    if(d.type==='KRISHNA_VOICE_REPLY'&&typeof d.reply==='string'&&d.reply.trim()){
      complete('reply',d.reply.slice(0,12000),d.language);return true;
    }
    if(d.type==='KRISHNA_NATIVE_VOICE_RESULT'&&['failed','media'].includes(d.status)){
      complete(d.status,'',d.language);return true;
    }
    if(d.type==='KRISHNA_FINISHED'){complete('screen','');return true;}
    return false;
  }
  window.AIONNativeVoiceV3=Object.freeze({
    ready,begin,append,finish,submit,event,
    intent:()=>turn?.intent||null,
    active:()=>Boolean(turn&&!turn.result),
    blocksManual:()=>Boolean(turn&&!turn.result&&!launch),
    bind:rid=>{if(turn&&!turn.rid)turn.rid=rid;},
    take:(o,i)=>{
      if(!ownerOK(o)||!turn||turn.o!==o||turn.i!==i)return {status:'unknown'};
      if(!turn.result)return {status:'pending'};
      const result=turn.result;turn=null;draft=null;return result;
    },
    abortTransfer:(o,i)=>{if(ownerOK(o)&&transfer?.i===i){transfer=null;return true;}return false;}
  });
})();
