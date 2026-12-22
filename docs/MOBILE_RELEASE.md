# Mobile Release Guide (iOS App Store + Google Play)

The native apps are thin Capacitor shells that load `https://verbatim.squaredthought.com` (`server.url` in `capacitor.config.ts`).

> **Web changes do NOT need a store release.** Deploying to Vercel updates the app for everyone instantly.
> Only ship a new store build when something native changes: Capacitor plugins/versions, icons/splash, permissions, `capacitor.config.ts`, Info.plist / AndroidManifest, entitlements.

---

## 0. One-time machine setup

Xcode currently lives in `~/Downloads/Xcode.app` and `xcode-select` points at the Command Line Tools, so `xcodebuild` / `npx cap` iOS commands fail from the terminal.

```bash
mv ~/Downloads/Xcode.app /Applications/
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
xcodebuild -version   # should print the Xcode version
```

For Android CLI builds, use Android Studio's bundled JDK:

```bash
# add to ~/.zshrc
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
export ANDROID_HOME="$HOME/Library/Android/sdk"
```

---

## 1. iOS — shipping an update to the App Store

### 1.1 Sync native project
```bash
git checkout main && git pull
pnpm install
npx cap sync ios
```

### 1.2 Bump version + build number
Open Xcode: `npx cap open ios` → select the **App** project → **App** target → **General** → **Identity**.

| Field | Rule | Example |
|---|---|---|
| **Version** (`MARKETING_VERSION`) | Must be **higher than the version live on the App Store** | `1.0` live → `1.0.1` (or `1.1`) |
| **Build** (`CURRENT_PROJECT_VERSION`) | Must be **higher than any build ever uploaded for that version**. Easiest: always increment. | last uploaded `4` → `5` |

Check what's already uploaded: App Store Connect → Verbatim → **TestFlight** tab lists every build number.

### 1.3 Archive — use the script, not Product → Archive
```bash
pnpm ios:archive            # archives, then opens it in Xcode Organizer
pnpm ios:archive --upload   # or: archive + upload in one step (skip 1.4)
```
Why: ~90% of the binary is the RevenueCat SDK, a Swift package. The script compiles every target, packages included, with `-Osize`, which makes the binary ~1.1 MB smaller. Xcode's **Product → Archive** can't apply this to packages and still works as a fallback (choose **Any iOS Device (arm64)** first).

Signing is Automatic (team `4HJGF8HQK2`). Xcode must be signed in to your Apple ID (Xcode → Settings → Accounts).

### 1.4 Upload
1. Organizer (opened by the script) → select the new archive → **Distribute App**.
2. Choose **App Store Connect** → **Upload** → keep defaults (upload symbols ✓, automatic signing ✓) → **Upload**.
3. Wait for the "processing complete" email (5–30 min). Encryption compliance is pre-answered (`ITSAppUsesNonExemptEncryption = false` in Info.plist).

### 1.5 Submit for review
1. [App Store Connect](https://appstoreconnect.apple.com) → **Apps → Verbatim**.
2. Sidebar, next to **iOS App**, click **+** → enter the new version number (e.g. `1.0.1`).
3. **What's New in This Version**: e.g. "Smaller download size and performance improvements."
4. **Build** section → **+ Add Build** → pick the build you just uploaded.
5. **App Review Information**: make sure the demo account credentials still work.
6. **Version Release**: choose *Manually release* or *Automatically release*.
7. **Add for Review** → **Submit to App Review**. Reviews typically take 24–48 h.

### 1.6 Verify the size reduction
App Store Connect → **TestFlight** → click the build → **Build Metadata** → **App File Sizes** shows download/install size per device.

---

## 2. Google Play — first-time setup

### 2.1 Developer account
1. Sign up at <https://play.google.com/console/signup> ($25 one-time).
2. Choose **Organization** (requires a D-U-N-S number for Squared Thought) or **Personal**.
   - ⚠️ **Personal accounts created after Nov 2023 must run a Closed test with ≥12 opted-in testers for 14 consecutive days before they can publish to Production.** Organization accounts skip this. If you have a D-U-N-S number, use Organization.
3. Complete identity verification (can take a few days).

### 2.2 Create the app
Play Console → **Create app**:
- App name: `Verbatim` · Default language: English (US) · **App** · **Free** (subscriptions still allowed; free→paid can't be changed later)
- Accept the declarations → **Create app**.

### 2.3 Signing key (already exists — BACK IT UP)
- Upload keystore: `../verbatim-release.keystore` (one level above the repo), alias `verbatim`.
- Store it plus both passwords in your password manager. If lost, you must contact Google support to reset the upload key.
- Play App Signing is on by default: Google holds the real app-signing key; your keystore is just the *upload* key.

### 2.4 Set version
`android/app/build.gradle`:
```gradle
versionCode 1        // integer, +1 for every upload to Play (any track)
versionName "1.0"    // user-visible
```

### 2.5 Build the release bundle (.aab)
```bash
pnpm install
npx cap sync android
cd android
export VERBATIM_STORE_PASSWORD='…'
export VERBATIM_KEY_PASSWORD='…'
./gradlew clean bundleRelease
# → android/app/build/outputs/bundle/release/app-release.aab
```
(Android Studio alternative: **Build → Generate Signed App Bundle / APK** → Android App Bundle → choose the keystore.)

### 2.6 Smoke-test the release build on a real device FIRST
Release builds now use R8 code shrinking (`minifyEnabled true`), which only runs in release, so test a release APK before uploading:
```bash
./gradlew assembleRelease
adb install -r app/build/outputs/apk/release/app-release.apk
```
Check: email login · Google sign-in (returns to the app) · voice recording (mic permission) · camera/photo import · reminders/local notifications · haptics · subscribe screen loads offerings · deep link from a password-reset email.

### 2.7 Complete "Set up your app" (Play Console Dashboard)
| Task | What to enter |
|---|---|
| Privacy policy | `https://verbatim.squaredthought.com/privacy` |
| App access | "All or some functionality is restricted" → provide a demo email + password (same as Apple review account) |
| Ads | No |
| Content rating | Complete questionnaire (Education / reference; no violence etc.) → likely "Everyone" |
| Target audience | 13+ or 18+ (avoid selecting under-13 — triggers Families policy requirements) |
| News app | No |
| Data safety | Collected: **Email, Name, User IDs** (account) · **Other user-generated content** (memorization text) · **Voice/sound recordings** · **App interactions** (PostHog) · **Crash logs / diagnostics** (Sentry) · **Purchase history** (RevenueCat). All encrypted in transit: Yes. Users can request deletion: Yes. Not sold / not shared for ads. |
| Account deletion | Required: URL where users can request deletion, e.g. `https://verbatim.squaredthought.com/account` (must be reachable — note it's auth-gated; consider a public page describing how to delete, or a support email) |
| Advertising ID | No (app doesn't use it) |
| Government / Financial / Health | No |
| App category | Education · contact email |

### 2.8 Store listing (Grow → Store presence → Main store listing)
- **App name** (≤30 chars), **Short description** (≤80), **Full description** (≤4000) — reuse App Store copy.
- **App icon** 512×512 PNG, ≤1 MB:
  ```bash
  sips -z 512 512 ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png --out play-icon-512.png
  ```
- **Feature graphic** 1024×500 PNG/JPG (required).
- **Phone screenshots**: 2–8, 9:16, min 1080 px short side recommended (use an emulator or Android phone; iPhone screenshots are fine content-wise if resized to a valid ratio).

### 2.9 Upload to Internal testing first
1. **Test and release → Testing → Internal testing → Create new release**.
2. Upload `app-release.aab`, add release notes → **Save → Review → Start rollout**.
3. **Testers** tab → create an email list → copy the opt-in link → install via Play Store on your phone.

### 2.10 App Links (OAuth + password-reset links open the app)
The manifest now has an `autoVerify` intent filter for `/auth/callback*` and `/auth/reset-password*`. Android verifies it against `/.well-known/assetlinks.json`, which reads fingerprints from an env var.
1. Play Console → **Test and release → App integrity → App signing**. Copy:
   - **App signing key certificate** SHA-256
   - **Upload key certificate** SHA-256 (so locally-installed release APKs verify too)
2. Vercel → Project → Settings → Environment Variables (Production):
   `ANDROID_SHA256_CERT_FINGERPRINTS=AA:BB:…,CC:DD:…` → **Redeploy**.
3. Verify: open `https://verbatim.squaredthought.com/.well-known/assetlinks.json` (both fingerprints listed), then on a device with the Play-installed app:
   ```bash
   adb shell pm verify-app-links --re-verify com.squaredthought.verbatim
   adb shell pm get-app-links com.squaredthought.verbatim   # should say "verified"
   ```

### 2.11 Subscriptions (Google Play Billing via RevenueCat)
Play policy requires Google Play Billing for digital subscriptions in the Android app (the app already uses RevenueCat on native and Stripe only on web ✓).
1. **Create products** (requires an AAB already uploaded to any track — step 2.9): Play Console → **Monetize with Play → Products → Subscriptions** → create subscriptions + base plans. Use the same product IDs as iOS where possible. Set **Payments profile** first if prompted.
2. **Service account for RevenueCat**: follow RevenueCat's "Google Play service credentials" guide — create a Google Cloud service account, download its JSON key, then Play Console → **Users and permissions → Invite** the service account email with *View app information*, *View financial data*, *Manage orders and subscriptions*. (Credentials can take up to 36 h to become valid.)
3. **RevenueCat dashboard** → Project → **Apps → + New → Google Play**: package `com.squaredthought.verbatim`, upload the service account JSON.
4. Set up **Real-time developer notifications** (RevenueCat shows the Pub/Sub topic to paste into Play Console → Monetize → Monetization setup).
5. RevenueCat → **Products**: import the Play subscriptions; attach them to the same **Entitlements** and **Offerings** as iOS.
6. Copy the Android **public API key** (`goog_…`) → Vercel env `NEXT_PUBLIC_REVENUECAT_ANDROID_API_KEY` → **Redeploy**. (It's currently unset — `lib/capacitor.ts` will fail to configure Purchases on Android until it is.) Add it to `.env.local` too.
7. Play Console → **Settings → License testing** → add your Gmail so test purchases are free; test subscribe + restore on the internal-testing build.

### 2.12 Go to Production
- **Organization account**: Test and release → **Production → Create new release** → add the same AAB (or promote from Internal testing) → release notes → **Review release → Start rollout to Production**. Optionally use a staged rollout (e.g. 20%).
- **Personal account**: first run **Closed testing** with ≥12 testers opted in for 14 straight days → Dashboard → **Apply for production** → after approval, do the above.
- First review of a new app usually takes 1–7 days.

**Policy note:** Play rejects apps that are "just a website in a WebView" (minimum functionality / webview spam). Verbatim's native features — local notifications, haptics, voice recording, in-app subscriptions, native sign-in — are your argument; mention them in the review notes if it's flagged.

### 2.13 Shipping Android updates later
1. Increment `versionCode` (required) and `versionName`.
2. `npx cap sync android && cd android && ./gradlew bundleRelease`
3. Play Console → Production → **Create new release** → upload → notes → rollout.

---

## 3. Size notes (Dec 2026 refactor)

**iOS**
- Asset catalog was compiling 52 icons (Watch, Mac, iPad, iPhone) because `ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS = YES`. Now a single 1024 opaque icon (Xcode generates device sizes), flag set to `NO`, duplicate splash images and empty `AppIcon 2.appiconset` removed. `Assets.car`: 972 KB → 576 KB; compressed bundle ~3.76 MB → ~3.37 MB.
- Link-map breakdown of the ~5.9 MB binary: **RevenueCat 5.3 MB**, PurchasesHybridCommon 144 KB, RevenueCat Capacitor bridge 79 KB, all Capacitor plugins combined ~200 KB, app code 11 KB.
- `scripts/ios-archive.sh` compiles everything with `-Osize`, so the binary is 5.9 → 4.8 MB. A project-level `SWIFT_OPTIMIZATION_LEVEL` does NOT reach SPM packages (tested); only a command-line override does.
- Remaining big lever: replace RevenueCat's native SDK with a small custom StoreKit 2 plugin (~50 KB) that sends transactions to RevenueCat's REST API from the server. Would save ~5 MB more, but it's a substantial payments refactor.

**Android**
- Release builds now use R8 (`minifyEnabled true`, `shrinkResources true`, `proguard-android-optimize.txt`). Dex went from ~18 MB (unshrunk) → ~4.8 MB. Always smoke-test release builds (step 2.6).
