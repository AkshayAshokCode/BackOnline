# App Store listing: English (U.S.)

Paste each block into App Store Connect. The name, subtitle and category are shared by iPhone and Mac
(App Information). The rest is set on each platform's version page (iOS App 1.0.0, macOS App 1.0.0).

## App Information (shared)

### Name (30 max)

Same name as on Google Play. If App Store Connect says it is taken, use `BackOnline: Internet Is Back`.

```
BackOnline: Wi-Fi Down Alert
```

### Subtitle (30 max)

```
Know when the internet is back
```

### Category

- Primary: **Utilities**
- Secondary: **Productivity**

### Content rights

"Does your app contain, show, or access third-party content?" → **No**

### Age rating

Answer **None / No** to every question → rated **4+**.

## iOS version page

### Promotional text (170 max, can be changed any time without review)

```
Internet down? Tap once and stop checking. BackOnline rings the moment the internet really works again, even on silent, and tells you how long it was down.
```

### Description (4000 max)

```
Internet down? Stop checking your phone every few minutes.

BackOnline watches your internet connection and tells you the moment it works again. Tap one button and do something else. When the internet is back, your iPhone rings, or shows a notification if you prefer.

WHEN TO USE IT
• An internet outage at home or at work
• Wi-Fi says it is connected, but nothing loads
• The router is restarting, or the power is out
• A broadband or fiber outage, and your internet provider (ISP) is fixing it

HOW IT WORKS
1. When the internet goes down, open BackOnline and tap "Notify me when it is back".
2. Leave BackOnline open on the screen and do something else. Plug in your phone: the screen stays on while you wait.
3. When the internet really works again, your iPhone rings, even on silent, and tells you how long it was down: "Back after 42 minutes".

FEATURES
• One tap, no setup, no account
• Alarm or notification: choose how you want to be told
• No false alerts: it waits until the internet really works, not just until Wi-Fi connects
• Watches your Wi-Fi internet, even when your iPhone switches to mobile data during a power cut
• Tells you when a Wi-Fi network asks you to sign in
• Stops by itself after 12 hours

GOOD TO KNOW
iPhone pauses apps that are not on the screen. BackOnline can only watch while it is open, so keep it on the screen while you wait. If you leave the app, BackOnline sends a notification to remind you.

ALSO ON MAC
BackOnline for Mac lives in your menu bar and watches the internet in the background. Get it free from the Mac App Store.

PRIVATE BY DESIGN
• No account, no ads, no tracking
• BackOnline only checks whether the internet works. It never sees what you do online.
• It does not read your Wi-Fi name or your location.

BackOnline does not make your internet faster and cannot fix an outage. It tells you when the internet is back, so you can stop checking.
```

### Keywords (100 max, commas, no spaces)

Words from the name and subtitle (Wi-Fi, down, alert, internet, back) are already searched, so they are not repeated.

```
outage,offline,connection,router,isp,broadband,fiber,alarm,notify,monitor,network,status,reconnect
```

### What's New (first version: leave empty, or)

```
First version for iPhone.
```

### URLs

- Support URL: `https://akshayashokcode.github.io/BackOnline/support.html`
- Marketing URL (optional): `https://github.com/AkshayAshokCode/BackOnline`
- Privacy Policy URL (App Privacy page): `https://akshayashokcode.github.io/BackOnline/play/privacy-policy.html`

### Copyright

```
2026 Akshay Ashok
```

### Screenshots: iPhone 6.9" display

Upload in this order from `store/screenshots/`: `iphone-1.png`, `iphone-2.png`, `iphone-3.png` (1320 × 2868).
App Store Connect scales them down for smaller iPhones, so no other sizes are needed.

## macOS version page

### Promotional text (170 max)

```
Internet down? Click once and stop checking. BackOnline waits in your menu bar and rings the moment the internet really works again.
```

### Description (4000 max)

```
Internet down? Stop checking your Mac every few minutes.

BackOnline lives in your menu bar and tells you the moment your internet works again. Click "Notify me when it is back" and do something else. When the internet is back, your Mac rings and shows a window, or sends a notification if you prefer.

WHEN TO USE IT
• An internet outage at home or at work
• Wi-Fi or Ethernet is connected, but nothing loads
• The router is restarting, or the power is out
• A broadband or fiber outage, and your internet provider (ISP) is fixing it

HOW IT WORKS
1. When the internet goes down, click the BackOnline icon in the menu bar and click "Notify me when it is back".
2. Do something else. BackOnline watches in the background and keeps your Mac awake while it waits.
3. When the internet really works again, your Mac rings and tells you how long it was down: "Back after 42 minutes".

FEATURES
• Lives in the menu bar: no Dock icon, no window in your way
• The menu bar icon changes colour when the internet is down
• Alarm or notification: choose how you want to be told
• No false alerts: it waits until the internet really works, not just until Wi-Fi connects
• Works with Wi-Fi and Ethernet
• Tells you when a Wi-Fi network asks you to sign in
• Keeps your Mac awake while it waits, and stops by itself after 12 hours
• Open at login, if you want

GOOD TO KNOW
Keep the lid open while you wait. A Mac with its lid closed goes to sleep and cannot check the internet.

ALSO ON IPHONE
Get BackOnline for iPhone free from the App Store.

PRIVATE BY DESIGN
• No account, no ads, no tracking
• BackOnline only checks whether the internet works. It never sees what you do online.

BackOnline does not make your internet faster and cannot fix an outage. It tells you when the internet is back, so you can stop checking.
```

### Keywords (100 max)

```
outage,offline,connection,router,isp,broadband,fiber,alarm,notify,menu bar,network,status,ethernet
```

### What's New

```
First version for Mac.
```

### URLs and copyright

Same as iOS.

### Screenshots: Mac

Upload `mac-1.png`, `mac-2.png`, `mac-3.png` from `store/screenshots/` (2880 × 1800).

## App Privacy (shared)

- Privacy Policy URL: `https://akshayashokcode.github.io/BackOnline/play/privacy-policy.html`
- "Do you or your third-party partners collect data from this app?" → **No, we do not collect data from this app**
- Result shown on the store: **Data Not Collected**

## App Review information (each version page)

- Sign-in required: **No**
- Contact: your name, phone number and email (only Apple sees these)
- Notes (iOS):

```
BackOnline alerts the user when their internet connection works again after an outage. No account is needed.

How to test:
1. Open BackOnline. Turn on Airplane Mode (or turn off Wi-Fi and mobile data). The app shows that it is not connected.
2. Tap "Notify me when it is back". Keep the app open on the screen.
3. Turn off Airplane Mode. Within about 15 seconds of the connection working, the phone rings with "The internet is back!". Tap "Stop the sound".

Notes:
- To check whether the internet really works (not only whether Wi-Fi is connected), the app loads Apple's connectivity page http://captive.apple.com/hotspot-detect.html, the same page iOS uses to detect Wi-Fi sign-in pages. It is plain HTTP on purpose: a Wi-Fi sign-in page can only replace HTTP responses. The App Transport Security exception covers only captive.apple.com and www.apple.com (fallback page).
- The app watches only while it is open. While waiting it keeps the screen on (idle timer disabled) and tells the user to plug in the phone. It uses no background modes.
- The alarm sound plays through the audio session only while the alert rings, for up to 60 seconds.
```

- Notes (macOS):

```
BackOnline is a menu bar app (no Dock icon). Click the BackOnline icon in the menu bar, next to the clock, to open it.

How to test:
1. Turn off Wi-Fi from Control Center (and unplug Ethernet). The menu shows that the Mac is not connected.
2. Click "Notify me when it is back".
3. Turn Wi-Fi back on. Within about 15 seconds of the connection working, the Mac rings and a window shows "The internet is back!". Click "Stop the sound".

Notes:
- To check whether the internet really works, the app loads Apple's connectivity page http://captive.apple.com/hotspot-detect.html. It is plain HTTP on purpose: a Wi-Fi sign-in page can only replace HTTP responses. The App Transport Security exception covers only captive.apple.com and www.apple.com.
- While waiting, the app holds a power assertion (PreventUserIdleSystemSleep) so the Mac does not sleep by itself. It is released when the wait ends.
- "Open BackOnline at login" uses SMAppService and is off until the user turns it on.
- "Quit BackOnline" is at the bottom of the menu.
```
