# Release Checklist: Paid Google Play Launch (2026 Standards)
**Game:** *THE UNCLE: Family Stays*  
**Developer:** ABDUL MUEED LASHARY (Lashary Studio)  
**Distribution Model:** Paid Application (Premium, No In-App Purchases, No Advertisements)  
**Platform:** Google Play Store (Android) — Engine: Godot 4.7.2 GL Compatibility  

---

## Quick Reference Summary Table

| Category | Requirement | 2026 Target Spec | Status | Official Documentation Link |
|---|---|---|:---:|---|
| **Account** | Google Play Developer Account | Paid ($25), Verified Identity & Merchant Profile | [ ] | [Play Console Verification](https://support.google.com/googleplay/android-developer/answer/9920423) |
| **Testing** | 14-Day Closed Testing | 20 Opted-in Testers for 14 Consecutive Days | [ ] | [Closed Testing Rules](https://support.google.com/googleplay/android-developer/answer/14151465) |
| **Rating** | IARC Content Rating | Violence / Blood / Fear / Horror Questionnaire | [ ] | [Content Ratings Guide](https://support.google.com/googleplay/android-developer/answer/9878810) |
| **Privacy** | Privacy Policy & Data Safety | Public HTTPS URL; Zero Data Collection Declared | [ ] | [Privacy Policy Policy](https://support.google.com/googleplay/android-developer/answer/9859455) |
| **Target SDK**| Target API Level | Target API 35 (Android 15) / Min API 24 (Android 7.0) | [ ] | [Target SDK Requirements](https://developer.android.com/google/play/requirements/target-sdk) |
| **Package** | Play App Signing & Format | Android App Bundle (`.aab`) with 64-bit binaries | [ ] | [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756) |
| **Store Assets**| Graphical Assets | Icon (512x512), Feature Graphic (1024x500), 8 Screenshots | [ ] | [Store Graphic Specs](https://support.google.com/googleplay/android-developer/answer/9866151) |
| **Monetization**| Paid App Pricing | Base Price ($1.99 USD / ~PKR 550 PKR) | [ ] | [Pricing & Distribution](https://support.google.com/googleplay/android-developer/answer/1169947) |

---

## 1. Google Play Developer Account & Merchant Registration

### Step 1.1: Developer Account Verification
- [ ] **One-Time Registration Fee:** \$25 USD paid via credit/debit card.
- [ ] **Identity Verification (Mandatory since Nov 2023):**
  - **Individual Developer Account:** Must submit official government-issued photo ID (Pakistani CNIC / National Identity Card or Passport) and proof of address (utility bill or bank statement matching account name).
  - **Phone & Email Verification:** Verified 2-factor authentication mobile number and active developer support email.
  - **Public Developer Name:** "ABDUL MUEED LASHARY" or registered studio name "Lashary Studio".
- **Official Documentation:** [Verify your developer identity](https://support.google.com/googleplay/android-developer/answer/9920423)

### Step 1.2: Google Payments Merchant Profile (For Paid Apps)
- [ ] Link a Google Payments Merchant Profile to the Play Console to receive payouts from app sales.
- [ ] Add banking details (IBAN / SWIFT code for Pakistani bank account) for foreign exchange remittance.
- [ ] Complete W-8BEN tax form in the Google Payments profile to avoid maximum US withholding tax on global sales.
- **Official Documentation:** [Set up a payments profile](https://support.google.com/googleplay/android-developer/answer/7161426)

---

## 2. 14-Day Closed Testing Requirement (Personal Accounts)

Under Google Play's policy for personal developer accounts created after November 13, 2023, you cannot publish directly to Production:

- [ ] **Create Closed Testing Track:** In Play Console, navigate to `Testing > Closed testing`.
- [ ] **Recruit Testers:** Recruit at least **20 testers** who agree to opt in.
- [ ] **Distribute Opt-In Link:** Provide the web/Android opt-in link (`https://play.google.com/apps/testing/com.lasharystudio.theuncle`).
- [ ] **14-Day Duration:** All 20 testers must remain opted in continuously for **at least 14 days**.
- [ ] **Apply for Production Access:**
  - After 14 consecutive days of active testing, answer the Google Play questionnaire:
    - *How did you recruit your testers?*
    - *What feedback did testers give regarding bugs, controls, and performance?*
    - *What fixes did you implement based on tester feedback?*
- **Official Documentation:** [Closed testing requirements for new personal accounts](https://support.google.com/googleplay/android-developer/answer/14151465)

---

## 3. IARC Content Rating (Violence, Blood, & Fear)

*THE UNCLE* is a psychological horror game featuring realistic stalking, physical restraint, abduction themes, jumpscares, and blood stains on workbenches.

### Step 3.1: Questionnaire Answers
Navigate to `App content > Content ratings` and start the IARC questionnaire (Category: **Game**):
- [ ] **Violence:**
  - *Does the game contain violence against human characters?* -> **Yes**
  - *What is the nature of the violence?* -> Depictions of non-lethal blunt trauma (blow from behind), abduction, and physical menace.
  - *Is blood or gore present?* -> **Yes** (Blood splatters and stains on cellar workbench/floor, but no dismemberment or graphic decapitation).
- [ ] **Fear & Horror:**
  - *Does the game contain horror or fear-inducing themes, jumpscares, or claustrophobia?* -> **Yes** (Atmospheric terror, sudden visual/audio jumpscares, stalking).
- [ ] **Language / Sexual Content / Drugs:**
  - *Profanity / Sexual Content / Illegal Drugs / Gambling:* -> **No** (Clean dialogue, zero substance usage).
- [ ] **Expected Rating Output:**
  - **IARC:** 16+
  - **ESRB:** Teen (T) or Mature 17+ (M)
  - **PEGI:** 16 (Fear, Realistic Violence)
  - **Google Play:** Mature 15+ / 16+
- **Official Documentation:** [Content ratings on Google Play](https://support.google.com/googleplay/android-developer/answer/9878810)

---

## 4. Privacy Policy & Data Safety (Zero Data Collection)

Even though *THE UNCLE* is an offline, single-player, paid game that collects zero personal data, Google Play **strictly requires** a publicly accessible HTTPS Privacy Policy URL.

### Step 4.1: Public Privacy Policy URL
- [ ] Host the privacy policy on a reliable, permanent HTTPS domain (e.g. GitHub Pages or a developer portfolio website):
  - *Example URL:* `https://abdulmueedlashary.github.io/the-uncle/privacy-policy.html`
- [ ] **Required Policy Clauses:**
  1. Explicit statement that the game does NOT collect, store, or transmit any personal identifiable information (PII).
  2. No third-party analytics (No Firebase, No Unity Analytics, No Adjust).
  3. No advertising SDKs (No AdMob, No Unity Ads).
  4. Local save data (checkpoints, settings) is stored exclusively on the user's local device storage (`user://`) and is never uploaded.
  5. Developer contact email provided for privacy inquiries.

### Step 4.2: Data Safety Form Answers
Navigate to `App content > Data safety` in the Play Console:
- [ ] *Does your app collect or share any user data?* -> Select **"No"**.
- [ ] *Does your app use third-party libraries that collect data?* -> Select **"No"**.
- [ ] *Is user data encrypted in transit?* -> Not applicable (no data collected).
- **Official Documentation:** [Provide a privacy policy](https://support.google.com/googleplay/android-developer/answer/9859455) and [Data Safety Section guide](https://support.google.com/googleplay/android-developer/answer/10787469)

---

## 5. Target API Level & Architecture Requirements (2026)

### Step 5.1: Android Version & API Standards
- [ ] **Target SDK Version:** Target **API Level 35 (Android 15)** or **API Level 34 (Android 14)**. Google Play rejects new apps targeting older API levels.
- [ ] **Minimum SDK Version:** `minSdkVersion = 24` (Android 7.0 Nougat) to cover >98% of active Android devices globally.
- [ ] **64-bit Architecture:** Mandatory. APK/AAB must include `arm64-v8a` native binaries (Godot 4.7 exports 64-bit by default).

### Step 5.2: Godot 4.7 Android Export Preset (`export_presets.cfg`)
Ensure your Godot Android export preset is configured as follows:
```ini
[preset.0.options]
custom_template/release=""
custom_template/debug=""
package/unique_name="com.lasharystudio.theuncle"
package/name="THE UNCLE"
package/signed=true
version/code=100
version/name="1.0.0"
architectures/arm64-v8a=true
architectures/armeabi-v7a=false
permissions/access_network_state=false
permissions/internet=false
permissions/read_external_storage=false
permissions/write_external_storage=false
```
*Note: Because THE UNCLE is completely offline, ensure neither `INTERNET` nor `ACCESS_NETWORK_STATE` permissions are requested in AndroidManifest.xml.*
- **Official Documentation:** [Target API level requirements](https://developer.android.com/google/play/requirements/target-sdk)

---

## 6. App Bundle Signing & Build Artifacts

### Step 6.1: Play App Signing (Mandatory)
Google Play requires all new apps to use **Play App Signing**:
1. Google creates and manages the root app signing key.
2. The developer signs the release upload with a private **Upload Key**.

### Step 6.2: Generating the Release Keystore
Run keytool from your terminal to generate the upload keystore:
```bash
keytool -v -genkeypair -v -keystore theuncle-upload.keystore \
  -alias theuncle -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Abdul Mueed Lashary, O=Lashary Studio, C=PK"
```
- [ ] Store `theuncle-upload.keystore` and its password securely. **Never commit the keystore or password to version control.**
- [ ] Build the release artifact as an Android App Bundle (`.aab`):
  - Output path: `build/the-uncle-release.aab`
- **Official Documentation:** [Use Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756)

---

## 7. Store Listing Graphic Assets & Metadata

All store assets must conform exactly to Google Play's technical specifications:

### Step 7.1: Visual Assets Checklist
- [ ] **App Icon:**
  - Dimensions: **512 x 512 px**
  - Format: 32-bit PNG with alpha
  - Max file size: 1 MB
  - Visual: Close-up of Uncle Nadeem's hollow eyes or the rusted brass cellar key over dark wood.
- [ ] **Feature Graphic:**
  - Dimensions: **1024 x 500 px**
  - Format: 24-bit PNG or JPEG (no alpha)
  - Max file size: 15 MB
  - Visual: Concept "The Two Plates" (Dining table under warm tungsten lamp with Uncle's silhouette in the doorway).
- [ ] **Phone Screenshots (At least 4, recommended 8):**
  - Dimensions: **1920 x 1080 px (16:9 Landscape)**
  - Format: 24-bit PNG / JPEG (no transparency)
  - Content: Authentic in-game captures following `docs/STORE_SCREENSHOTS_PLAN.md`.
- [ ] **Tablet Screenshots (Optional but Recommended):**
  - 7-inch & 10-inch landscape screenshots for tablet store optimization.
- **Official Documentation:** [Add preview assets to showcase your app](https://support.google.com/googleplay/android-developer/answer/9866151)

### Step 7.2: Text Metadata
- [ ] **App Title:** `THE UNCLE: Family Stays` (24 / 30 characters max).
- [ ] **Short Description:** (Max 80 characters):
  ```text
  One rainy night at your uncle's house. Uncover the secret beneath the floor.
  ```
  *(75 / 80 characters)*
- [ ] **Urdu Short Description:**
  ```text
  چچا کے گھر ایک خوفناک رات۔ فرش کے نیچے چھپے سیاہ راز کو تلاش کریں۔
  ```
- [ ] **Full Description:** (Max 4000 characters): Detailed overview covering PS1 retro aesthetic, psychological slow-burn horror, full English and Urdu voiceover, zero advertisements, and atmospheric middle-class Pakistani setting.

---

## 8. Pricing in PKR & USD (Paid Release Strategy)

Because *THE UNCLE* is a premium paid game with no ads or microtransactions, pricing must be set before release.

### Step 8.1: Setting Base Prices
In Play Console, navigate to `Monetize > Products > App pricing`:
- [ ] **App Type:** Select **"Paid"**.  
  *(Warning: Once an app is published as Paid, you can run promotional sales or discounts, but you cannot permanently change it to a Free app without creating a new package).*
- [ ] **Default Base Currency:** **\$1.99 USD** (International baseline for a 30–40 min indie horror experience).
- [ ] **Pakistani Market Pricing (PKR):**
  - Google Play allows purchasing in Pakistan via Easypaisa, JazzCash, and local debit cards linked to Google accounts.
  - Recommended localized price: **PKR 499 – PKR 550** (adjusted for purchasing power parity while remaining an accessible impulse buy).
- [ ] **Tax & Deductions:**
  - Google Play service fee: 15% (for the first \$1M USD earned per year on Google Play's Tier 1 developer tier).
  - Local sales tax / GST is automatically handled by Google in jurisdictions where Google is the merchant of record.
- **Official Documentation:** [Set up prices and distribution](https://support.google.com/googleplay/android-developer/answer/1169947) and [Paid app pricing tiers](https://support.google.com/googleplay/android-developer/answer/138412)

---

## 9. Final Pre-Submission Validation Checklist

Before pressing "Send for Review":
- [ ] **Debug Symbols:** Upload native debug symbols (`libgodot_android.so.sym`) alongside the `.aab` for readable Android crash stack traces.
- [ ] **Android Back Button / Gesture:** Confirm Android swipe-to-go-back gesture smoothly brings up the in-game pause menu rather than force-killing the app.
- [ ] **Battery & Thermal Throttling:** Confirm target frame rate is capped at 30 or 60 FPS in Godot project settings to avoid overheating mid-range phones.
- [ ] **Orientation Lock:** Verify `display/window/handheld/orientation` is locked to `sensor_landscape` in `project.godot`.
- [ ] **Touch Control Scaling:** Test virtual joystick and interaction buttons across both 16:9 and 20:9 ultrawide phone displays to prevent HUD clipping.
