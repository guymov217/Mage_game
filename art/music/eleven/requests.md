# ElevenLabs Music requests (Ordan)

Every request to ElevenLabs for Ordan's music, in order. The key is added by the session's network proxy
(`xi-api-key`) and is never printed or stored. Plan tier: not readable (the key lacks `user_read`), but the
API answers that the account is on the free tier. Shipping any ElevenLabs music requires a PAID plan, which Guy
has not confirmed.

| # | Date (UTC) | Endpoint | Body (no secrets) | Status | Response | Credits |
|---|---|---|---|---|---|---|
| 1 | 2026-12-17 | POST https://api.elevenlabs.io/v1/music/plan | a short test prompt (API shape check) | 402 | `{"detail":{"type":"payment_required","code":"paid_plan_required","message":"Music API is not available for free users. Please upgrade to a paid plan to use the API.","status":"limited_access"}}` | none |
| 2 | 2026-12-17 | GET https://api.elevenlabs.io/v1/user/subscription | (none) | 401 | the key lacks the `user_read` permission; tier not readable | none |
| 3 | 2026-12-17 07:43 | POST https://api.elevenlabs.io/v1/music/plan | `{"prompt":"short test: solo plucked dulcimer, D dorian, 10 seconds, instrumental","music_length_ms":10000}` | 402 | `{"detail":{"type":"payment_required","code":"paid_plan_required","message":"Music API is not available for free users. Please upgrade to a paid plan to use the API.","status":"limited_access","request_id":"49c5e561f61497238c9702da0082441d"}}` | none |

## Status: BLOCKED

Request 3 re-checked access before producing the ElevenLabs set (main theme A and B, courtyard battle, library
battle, win and lose stings). The music API is closed to free accounts, so nothing was generated, no audio file
exists in this folder, and no credits were spent.

To unblock: Guy upgrades the ElevenLabs account to a paid plan (any paid tier that includes the Music API and
commercial use) and says so. Then the pieces are generated once each from the exact bodies in
`tools/music/elevenlabs/*.json` (see `docs/style/music_brief.md` section 7), and each request is logged here.

### Plan changes after the first critic round (no requests made)

- The win and lose stings are now one pair per map, in that map's key and tempo (`sting_win_<map>.json`,
  `sting_lose_<map>.json`): the earlier shared pair (D dorian, 75 BPM) would have been out of key and tempo on the
  library (G dorian, 96 BPM) and most other maps.
- After generation, every loop is trimmed and folded to exact bars (courtyard 90000, library 120000 samples per
  bar), then put through the same seam test, 1-4 kHz masking test and pitch-set check as our own version.
