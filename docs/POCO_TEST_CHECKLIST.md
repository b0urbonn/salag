# POCO Physical Device QA Checklist (v1.0.0)

Run this checklist on your POCO Android phone with `build/app/outputs/flutter-apk/app-release.apk` installed before Google Play Internal Testing submission.

## 1. Install & Offline Verification
- [ ] Install APK: `adb install -r build/app/outputs/flutter-apk/app-release.apk`
- [ ] Verify launcher icon (Shield + Pause mark on Deep Safety Teal `#0B6E5C`) renders cleanly on MIUI/HyperOS launcher (circle, squircle, and rounded square icon packs).
- [ ] Open Android **App Info → Permissions**: verify **No permissions requested** (no Internet, no SMS, no Storage, no Contacts).
- [ ] Turn **Airplane Mode ON** (Wi-Fi OFF, Mobile Data OFF).
- [ ] Cold-launch **Hinto Muna**: verify sage `#F3F5F3` splash screen transitions cleanly with zero white flash, offline fonts (`InterTight`, `Inter`, `JetBrainsMono`) render crisply, and all SVG icons display cleanly.

## 2. Share-Sheet & Core <10-Second Loop
- [ ] **Copy + Paste:** Copy a scam SMS from Google Messages → open Hinto Muna → tap **I-paste** → tap **Suriin ang Text**. Confirm <10 seconds end-to-end.
- [ ] **Share-Sheet Cold Start:** Force-close Hinto Muna → in Messages/Messenger, select a text → **Share → Hinto Muna** → confirm app opens directly on **ResultScreen** with `"Galing sa Share"` chip.
- [ ] **Share-Sheet Warm Start:** Leave Hinto Muna open in background → share a second text from Viber/WhatsApp/Messages → confirm **ResultScreen** updates to the new message.
- [ ] **Warning Card in Messenger:** Tap **I-share ang Warning Card sa Family GC** → pick Messenger/Viber → verify crisp 1080×1350 PNG image attaches cleanly with **ZERO** original pasted text, phone numbers, or names.

## 3. Senior-Friendly Accessibility Checks
- [ ] Toggle `Aa+` in top bar → confirm text enlarges cleanly across Check, Result, and History/Matuto without button clipping or horizontal scroll.
- [ ] Enable Android System Font Size = Largest + `Aa+` ON → scroll all 3 screens to confirm zero text truncation/overflow.
- [ ] Close and reopen app → confirm Big-Text setting and Check History persist locally.
- [ ] Test **Burahin** on a single history entry and **Burahin Lahat** → confirm modal asks before deleting.
- [ ] Tap **CICC 1326** in **Matuto** → confirm Android Dialer opens pre-filled with `1326` (no call placed automatically).

## 4. 10 Scam + 5 Legit Manual Smoke Samples (Airplane Mode ON)

### 10 Scam Samples (Must Flag 🔴 Mataas or 🟡 Kahina-hinala)
1. `GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz` → 🔴 Mataas
2. `Maya Advisory: Send your 6-digit OTP and MPIN to verify your wallet: maya-promo.top` → 🔴 Mataas
3. `PHLPost: Your parcel failed delivery due to incomplete address. Pay P49 fee: https://phlpost-track.top/pay` → 🔴 Mataas
4. `CONGRATULATIONS! Napili ang number mo na nanalo ng P50,000 DSWD ayuda! I-claim now sa bit.ly/ayuda-claim` → 🔴 Mataas
5. `Ma, bagong number ko to nasira phone ko. Pwede pahiram 3,500 sa GCash emergency nasa ospital ako.` → 🔴/🟡 Flagged
6. `Hiring part-time WFH! Earn P2,500 daily liking YouTube videos. Message HR on Telegram: t.me/hr_task_ph` → 🔴/🟡 Flagged
7. `Guaranteed profit! Doble ang pera mo sa loob ng 48 hours. Invest P5,000 balik P10,000 walang talo!` → 🔴/🟡 Flagged
8. `BDO Online: Account restricted. Final warning within 24 hours. Update at http://bdo-secure-login.click` → 🔴 Mataas
9. `LTO Violation Notice: Pay your fine immediately to avoid warrant: lto-pay.xyz` → 🔴 Mataas
10. `Hi po! GCash support ito, paki-reply po ng OTP na dumating para ma-refund ang balance ninyo.` → 🔴 Mataas

### 5 Legit Samples (Must Score 🟢 Walang obvious na red flag)
1. `Your GCash OTP is 482910. Never share this with anyone. GCash will never ask for your OTP.` → 🟢 Low
2. `BDO Alert: You received PHP 2,500.00 via InstaPay. Check your balance on the official BDO app.` → 🟢 Low
3. `Ma, nakauwi na ako sa bahay. Dala ko na yung ulam natin para mamaya.` → 🟢 Low
4. `For official guidelines, visit https://www.bpi.com.ph or call our hotline on the back of your card.` → 🟢 Low
5. `Reminder: Barangay assembly starts at 8:00 AM tomorrow at the covered court.` → 🟢 Low
