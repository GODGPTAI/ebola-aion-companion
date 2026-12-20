/// Local photo selection for the existing authenticated 3D Workspace V32.
const ebolaSpatialSelectionScript = r'''
((method, args) => {
  'use strict';
  const key = '__ebolaNativeSpatialTransferV1';
  const clear = () => { delete window[key]; };
  try {
    const owner = args[0], id = args[1];
    if (location.protocol !== 'https:' ||
        !['ebolascan.online','www.ebolascan.online'].includes(location.hostname) ||
        location.port || location.pathname !== '/3dworkspace.php' ||
        typeof OWNER !== 'string' || !OWNER || OWNER !== owner ||
        typeof id !== 'string' || !id) { clear(); return false; }
    if (method === 'abort') { if (window[key]?.id === id) clear(); return true; }
    // Never replace a draft, existing model or in-flight operation.
    const idle = () => typeof ws29 === 'object' && ws29.simple &&
      typeof ws30 === 'object' && typeof ws31 === 'object' &&
      typeof state === 'object' && typeof AION === 'object' &&
      typeof mgLocked === 'function' && typeof previewFiles === 'function' &&
      !mgLocked() && !q23.recording && !ws31.pending &&
      !state.photo && !state.model && !state.job && !state.submitting &&
      AION.files.length === 0 && !document.getElementById('fileInput').disabled &&
      !document.getElementById('prompt').value.trim() &&
      !document.getElementById('ws29Prompt').value.trim();
    if (!idle()) { clear(); return false; }
    if (method === 'begin') {
      const mime = args[2], size = args[3];
      if (!/^image\/(jpeg|png|webp)$/.test(mime) || !Number.isInteger(size) ||
          size < 1 || size > 6 * 1024 * 1024 || window[key]) return false;
      window[key] = {id, owner, mime, bytes: new Uint8Array(size), offset: 0, seq: 0,
        epoch: state.sourceEpoch};
      return true;
    }
    const t = window[key];
    if (!t || t.id !== id || t.owner !== owner || t.epoch !== state.sourceEpoch) {
      clear(); return false;
    }
    if (method === 'append') {
      if (args[2] !== t.seq || typeof args[3] !== 'string' ||
          args[3].length > 65536) { clear(); return false; }
      const binary = atob(args[3]);
      if (!binary.length || t.offset + binary.length > t.bytes.length) { clear(); return false; }
      for (let i = 0; i < binary.length; i++) t.bytes[t.offset+i] = binary.charCodeAt(i);
      t.offset += binary.length; t.seq++; return true;
    }
    if (method === 'finish') {
      if (t.offset !== t.bytes.length) { clear(); return false; }
      const ext = {'image/jpeg':'jpg','image/png':'png','image/webp':'webp'}[t.mime];
      const file = new File([t.bytes], 'glass_reference.' + ext, {type:t.mime});
      clear();
      // Existing simple-mode dropzone flow. Never opt in to provider OCR.
      uploadKind = 'other';
      pendingUploadKind = 'other';
      document.getElementById('scanConsent').checked = false;
      previewFiles([file]);
      return state.photo === file && AION.files.length === 1 && AION.files[0] === file;
    }
    clear(); return false;
  } catch (_) { clear(); return false; }
})
''';
