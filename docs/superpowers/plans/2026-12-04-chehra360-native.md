# CHEHRA360 native pilot implementation plan

Goal: open official native face-scanning UI directly from the existing EBOLAVERSE Health tab. Preserve the existing glasses stack.
- [ ] Add native SDK pinned to 3.1.18, camera permission and minSdk 26 (preserve higher floors).
- [ ] Add explicit consent and private mobile SDK key/token entry, no persisted credential, native view only after successful init.
- [ ] Retain SDK positioning/quality warnings and final-results UI; no invented readings, no claims of diabetes diagnosis.
- [ ] Deinitialize on leaving/backgrounding, don't start in background.
- [ ] Test host preparation, app connection, and consent gate; then CI compilation and a real Android scan remain release gates.
