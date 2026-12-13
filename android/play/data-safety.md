# Google Play Data safety answers (Coral RPN for Android)

Checked December 12, 2026 against Google's ML Kit data disclosure
(https://developers.google.com/ml-kit/android-data-disclosure, last modified May 14, 2025; it covers the
GenAI APIs Coral uses for Gemini Nano too) and the ML Kit GenAI terms
and the merged manifest: Coral's own code makes no network requests (INTERNET and
ACCESS_NETWORK_STATE come from ML Kit), no ads, no account.

| Question | Answer |
| --- | --- |
| Does your app collect or share any of the required user data types? | Yes (ML Kit, in the Math Scanner and History explanations: text recognition and Gemini Nano) |
| Is all user data encrypted in transit? | Yes (ML Kit uses HTTPS) |
| Do you provide a way for users to request that their data is deleted? | No: the developer holds no user data; ML Kit's diagnostics go to Google |
| Data types: App info and performance → Diagnostics | Collected, not shared. Processed ephemerally: no. Required (can't be turned off while using the scanner or Explain). Purpose: Analytics |
| Data types: Device or other IDs | Collected, not shared. Required for the scanner and Explain (GenAI lists user, device or other identifiers). Purpose: Analytics |
| Photos and videos | Not collected: recognition runs on the device and photos never leave it |
| App activity (prompts, explanations) | Not collected: Gemini Nano runs on the device; Google says ML Kit doesn't send input or output |
| Everything else (location, personal info, financial, messages, contacts, other app activity, web browsing, files, audio, calendar, health) | Not collected |

Notes
- "Shared" means sent to a third party; Google acting for the app through ML Kit counts as collection, and
  Google says it doesn't pass the data on.
- Android Auto Backup stores calculator state in the user's own Google account, out of the developer's
  reach. Confirm in the form's help that this needs no declaration.
- ML Kit GenAI also sends the configured languages for diagnostics; no Play data type matches it beyond
  App info and performance.
- Privacy policy URL: https://coralrpn.com/privacy (section 4 covers ML Kit).
- Content rating (IARC): utility app, no violence, sexual content, gambling, user interaction or data sharing
  between users; expect Everyone.
