# Publishing BackOnline on the App Store and the Mac App Store

iPhone and Mac are **one app record** in App Store Connect. Both builds use the bundle ID
`com.akshayAshokCode.backonline`, so it is one product page per store, with one name, and a later
in-app purchase would work on both (universal purchase).

Text to paste: [listing-en.md](listing-en.md). Screenshots: [screenshots/](screenshots/).

## 1. Before you start (once)

1. Push this repo, so these pages are live (GitHub Pages):
   - Privacy policy: https://akshayashokcode.github.io/BackOnline/play/privacy-policy.html (now covers iPhone and Mac)
   - Support: https://akshayashokcode.github.io/BackOnline/support.html
2. [App Store Connect](https://appstoreconnect.apple.com) → **Business**: accept any agreement that is
   waiting. Free apps need only the standard agreement; no bank or tax forms.
3. **Business → EU Digital Services Act**: set your trader status, or the app is not offered in the
   27 EU countries.
   - *Trader* (you earn money from your apps): your address, phone and email are shown on the
     EU App Store.
   - *Not a trader* (a free hobby app with no income): nothing is shown.
   It is your own legal decision; Apple's form explains both.

## 2. Create the app record

App Store Connect → **Apps → + → New App**

| Field | Value |
|---|---|
| Platforms | tick **iOS** and **macOS** |
| Name | `BackOnline: Wi-Fi Down Alert` |
| Primary language | English (U.S.) |
| Bundle ID | `com.akshayAshokCode.backonline` (Xcode registered it already) |
| SKU | `backonline-apple` (anything; only you see it) |
| User access | Full access |

## 3. Upload the builds

### A ready-made iPhone package

`apple/build/export/BackOnline-iOS/BackOnline.ipa` (version 1.0.0, build 1) is already signed for the
App Store. To upload it, install Apple's free **Transporter** app from the Mac App Store, sign in
with your Apple Account, drag the `.ipa` in, and click **Deliver**. The folder is not in git, so
rebuild it with the terminal commands below after any change.

### With Xcode (simplest)

1. Open `apple/BackOnline.xcodeproj`.
2. Scheme **BackOnline-iOS**, destination **Any iOS Device (arm64)** → **Product → Archive**.
3. In the Organizer window: **Distribute App → App Store Connect → Distribute**. Xcode creates the
   distribution certificate the first time.
4. Scheme **BackOnline-macOS**, destination **Any Mac** → **Product → Archive** → **Distribute App →
   App Store Connect → Distribute**. Xcode also creates the Mac installer certificate.

### Or from the terminal (in `apple/`)

```bash
xcodegen
for s in BackOnline-iOS BackOnline-macOS; do
  dest=$([ $s = BackOnline-iOS ] && echo "generic/platform=iOS" || echo "generic/platform=macOS")
  xcodebuild archive -scheme $s -destination "$dest" -archivePath build/archives/$s.xcarchive -allowProvisioningUpdates
  xcodebuild -exportArchive -archivePath build/archives/$s.xcarchive -exportOptionsPlist store/ExportOptions.plist \
    -exportPath build/export/$s -allowProvisioningUpdates
done
```

Processing takes 5 to 30 minutes. Apple emails you if a build has a problem.

**Every new upload needs a higher build number.** Raise `CURRENT_PROJECT_VERSION` (and
`MARKETING_VERSION` for a new version) in `project.yml`, then run `xcodegen`.

### Test on your iPhone first (recommended)

App Store Connect → **TestFlight**: the iOS build appears there. Install the **TestFlight** app on your
iPhone and test the store build on a real outage, with the phone locked. Also check that a phone call
during the wait does not stop it.

## 4. App Information (shared by iPhone and Mac)

From [listing-en.md](listing-en.md): subtitle, category (Utilities / Productivity), content rights
(**No**), age rating (all **None/No** → **4+**).

## 5. Pricing and Availability

- Price: **Free**
- Availability: all countries (after step 1.3 for the EU)
- **iPhone and iPad Apps on Apple Silicon Macs**: untick. The native Mac app is better.
- **Apple Vision Pro**: untick. Not tested there.

## 6. App Privacy

- Privacy Policy URL: see the listing
- Data collection: **No, we do not collect data from this app** → the store shows **Data Not Collected**.

The privacy manifest (`Resources/PrivacyInfo.xcprivacy`) is in both builds already, and export
compliance is answered in Info.plist (`ITSAppUsesNonExemptEncryption = NO`), so Apple will not ask.

## 7. Version pages

**iOS App → 1.0.0** and **macOS App → 1.0.0**, each:

1. Screenshots: iPhone from `store/screenshots/iphone-6.3/` (1206 × 2622), Mac from `store/screenshots/`.
2. Promotional text, description, keywords, support URL, marketing URL, copyright: from the listing.
3. **Build**: pick the uploaded build.
4. **App Review Information**: sign-in not required, your contact details, and the review notes from
   the listing. **iOS: attach a screen recording** (App Review Information → Attachment) of a real
   iPhone: tap "Test the alarm", lock the phone, and the alarm plays on the lock screen. Developers
   rejected under 2.5.4 report that reviewers "could not locate" the audio feature, and that a
   recording helped. Record with Control Center → Screen Recording, microphone on so the sound is in it. The notes matter: they explain why the app loads `http://captive.apple.com` and what
   the Mac's keep-awake does.
5. Version release: **Manually release this version** if you want to choose the launch day, or
   **Automatically**.

## 8. Submit

**Add for Review** on the iOS version, then on the macOS version, then **Submit for Review**. Both can
go in one submission. Review usually takes 1 to 2 days.

## Most likely questions from App Review

- **Guideline 2.5.4 (background audio)**: the most likely question. Apple allows background audio
  for apps that play audible content. Reply that BackOnline is an alarm: it must play a loud, looping
  alarm at an unknown time with the phone locked, which a notification cannot do; the audio session is
  active only between "Notify me when it is back" and the alarm (12 hours at most), and mixes with
  other audio. If Apple still says no, the fallback is to remove `UIBackgroundModes` and go back to
  "keep it open on the screen" (the version in git history before this change); the rest of the app
  stays the same.
- **Guideline 4.2 (minimum functionality)**: the review notes show the full flow. If needed, reply
  that it detects real internet loss (not only Wi-Fi loss), recognises Wi-Fi sign-in pages, and rings
  when the connection really works.
- **Mac: "no window at launch"**: menu bar apps are allowed. The notes say where the icon is.

## Updating the screenshots

1. iPhone: boot an **iPhone 17 Pro Max** simulator (light mode, status bar set to 9:41), run the
   Debug build and save screenshots with `xcrun simctl io <device> screenshot`:
   - `iphone-offline`: launch arguments `-fakeOutageSeconds 600 -noPermissionPrompt YES`
   - `iphone-armed`: add `-autoArm YES`
   - `iphone-ringing`: `-fakeOutageSeconds 10 -autoArm YES -fakeWaitedMinutes 42`, screenshot after ~22 s
2. Mac: run the Debug app with `-storeSnapshots YES -fakeOutageSeconds 14 -noPermissionPrompt YES`
   (then again with `-autoArm YES -fakeWaitedMinutes 42`). The PNGs land in
   `~/Library/Containers/com.akshayAshokCode.backonline/Data/Documents/`.
3. Copy the raw captures to `build/shots-raw/` and run `swift tools/store-shots.swift`.

All of these launch arguments exist only in Debug builds.
