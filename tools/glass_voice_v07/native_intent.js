// V07: voice selects the EXISTING menu, not a second model catalogue.
(function(){
  'use strict';
  const families={
    topstep:'topstep',chat:'chat',image:'image',video:'video',three:'3d',coding:'coding',website:'website',
    docs:'docs',data:'data',search:'search',agent:'agent',audio:'audio',avatar:'avatar',trade:'trade',
    imageEdit:'image',upscale:'image',background:'image',face:'image',ocr:'docs',lipSync:'video',
    transcription:'audio',presentation:'docs',workflow:'agent',model:'3d',deepThink:'chat',
    research:'search',design:'image',app:'coding'
  };
  const norm=s=>String(s||'').normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{M}\p{N}]+/gu,' ').trim().replace(/\s+/g,' ');
  const starts=(s,p)=>s===p||s.startsWith(p+' ');
  function catalogue(){
    return Array.from(document.querySelectorAll('.holo-popup[id]')).flatMap(p=>{
      const section=p.id.replace(/Popup$/,'');
      const mode=families[section];if(!mode)return [];
      return Array.from(p.querySelectorAll('.holo-item[onclick]')).flatMap(item=>{
        const m=/^selectPrompt\('([^']+)'\)$/.exec(item.getAttribute('onclick')||'');
        return m?[{section,mode,template:m[1],label:String(item.textContent||'').trim()}]:[];
      });
    });
  }
  // Prevent incidental mentions, questions about generation, or negative instructions
  // from switching an auto-send voice turn to an executable specialist.
  function cautious(s){
    return /\b(?:do not|dont|don t|never|not|no|without|mat|nahi|nahin|kaise|kyun|kya hai|what is|how to|how do|why|explain how|can you explain|what are|tell me how|only describe|prompt only|script only|meaning of)\b/i.test(s)||
      /मत|नहीं|बिना|कैसे|क्यों|क्या है|केवल विवरण|सिर्फ प्रॉम्प्ट/.test(s);
  }
  // Local aliases are high precision, not a generic translation or a new AI engine.
  const aliases=[
    ['three','Create 3D from image',/\b(?:photo|image|picture)\b.{0,45}\b3d\b.{0,20}\b(?:banao|banado|bana do|karo|create|generate)\b|(?:फोटो|तस्वीर|इमेज).{0,45}(?:3d|3डी|थ्री डी).{0,20}(?:बनाओ|बना दो|बनाइए|बनाना)/i],
    ['three','Generate a 3D model of',/\b3d(?: model)?\s+(?:banao|banado|bana do|karo)\b|(?:3d|3डी|थ्री डी).{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['video','Create video from image',/\b(?:photo|image|picture)\b.{0,35}\bvideo\b.{0,20}\b(?:banao|bana do|banado|karo)\b|(?:फोटो|तस्वीर|इमेज).{0,35}वीडियो.{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['video','Generate product ad video',/\b(?:product|advertising|ad)\b.{0,30}\bvideo\b.{0,20}\b(?:banao|banado|bana do)\b|(?:प्रोडक्ट|उत्पाद|विज्ञापन).{0,30}वीडियो.{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['video','Generate a video of',/\bvideo\s+(?:banao|bana do|banado)\b|वीडियो.{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['image','Create a poster for',/\bposter\b.{0,20}\b(?:banao|banado|bana do)\b|पोस्टर.{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['image','Generate a logo for',/\blogo\b.{0,20}\b(?:banao|banado|bana do)\b|लोगो.{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['image','Generate an image of',/\b(?:image|photo|picture)\s+(?:banao|bana do|banado)\b|(?:इमेज|तस्वीर|चित्र).{0,20}(?:बनाओ|बना दो|बनाइए)/i],
    ['background','Remove background from this image',/\bbackground\b.{0,20}\b(?:hatao|remove karo)\b|बैकग्राउंड.{0,20}(?:हटाओ|हटा दो)/i],
    ['ocr','Extract text from this image',/\b(?:ocr|invoice|receipt|label)\b.{0,30}\b(?:read|extract|padho|nikalo|padh kar)\b|(?:इनवॉइस|बिल|रसीद|लेबल).{0,30}(?:पढ़ो|निकालो|पढ़कर)/i],
    ['docs','Summarize this PDF',/\bpdf\b.{0,30}\b(?:summary|samjhao|samjha do|padho|padh kar)\b|पीडीएफ.{0,30}(?:समझाओ|सारांश|पढ़ो)/i],
    ['data','Analyze this Excel file',/\bexcel\b.{0,25}\b(?:analysis|analyze|samjhao|check karo)\b|एक्सेल.{0,25}(?:विश्लेषण|समझाओ|चेक करो)/i],
    ['website','Generate a website for',/\bwebsite\b.{0,25}\b(?:banao|banado|bana do)\b|वेबसाइट.{0,25}(?:बनाओ|बना दो|बनाइए)/i],
    ['app','Generate a mobile app for',/\b(?:android app|flutter app|mobile app|apk)\b.{0,25}\b(?:banao|banado|bana do)\b|(?:ऐप|एपीके).{0,25}(?:बनाओ|बना दो|बनाइए)/i],
    ['agent','Create a custom AI agent for',/\b(?:ai agent|custom agent)\b.{0,25}\b(?:banao|banado|bana do)\b|(?:एआई एजेंट|एजेंट).{0,25}(?:बनाओ|बना दो|बनाइए)/i],
    ['search','Live web search for',/\b(?:google|web|internet)\b.{0,20}\b(?:search|dhundo|dhundho)\b|(?:गूगल|इंटरनेट|वेब).{0,20}(?:सर्च|खोजो|ढूंढो)/i],
  ];
  function choose(text){
    const rows=catalogue();
    const s=norm(text).replace(/^(?:please |krishna |ebola )/,'');
    if(!s||cautious(s))return null;
    // Exact programmed prompt outranks UI label, then longest anchored template.
    // Single-word labels don't imply action. Duplicate exact prompts select one
    // existing family only if both share the same family.
    for(const pass of ['exact','prefix']){
      let hits=rows.map(row=>{
        const t=norm(row.template), l=norm(row.label);
        const score=pass==='exact'?(s===t?10000+t.length:(s===l&&l.includes(' ')?5000+l.length:0)):
          (t.includes(' ')&&starts(s,t)?t.length:0);
        return {row,score};
      }).filter(x=>x.score>0).sort((a,b)=>b.score-a.score);
      if(hits.length){
        const best=hits.filter(x=>x.score===hits[0].score);
        return best.every(x=>x.row.mode===best[0].row.mode)?best[0].row:null;
      }
    }
    for(const [section,template,pattern] of aliases){
      if(pattern.test(s)){
        const row=rows.find(r=>r.section===section&&norm(r.template)===norm(template));
        if(row)return row;
      }
    }
    return null;
  }
  // Explicit, non-destructive navigation only. User's literal spoken command
  // remains in the existing chat; NFT mint, trades and payment are not auto-executed.
  function navigation(text){
    const s=norm(text);
    if(cautious(s))return null;
    const routes=[
      [/^(?:open|show|kholo|खोलो|दिखाओ) (?:xr education|xreducation|xr classroom|एक्सआर एजुकेशन)$/, '/xreducation.php'],
      [/^(?:open|show|kholo|खोलो|दिखाओ) (?:ar vr marketplace|arvrmarketplace|3d marketplace)$/, '/arvrmarketplace.php'],
      [/^(?:open|show|kholo|खोलो|दिखाओ) (?:nft marketplace|nftmarketplace)$/, '/nftmarketplace.php'],
      [/^(?:open|show|kholo|खोलो|दिखाओ) (?:vr darshan|vrdarshan|वीआर दर्शन)$/, '/vrdarshan.php']
    ];
    return routes.find(([p])=>p.test(s))?.[1]||null;
  }
  window.AIONGlassIntentV7=Object.freeze({catalogue,choose,navigation});
})();
