import AVFoundation
import SwiftUI

/// One huge status, one big button, almost nothing else — the same screen as on Android.
struct PhoneHome: View {
    @Bindable var alert: AlertController

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    Text("BackOnline")
                        .font(.headline)
                        .foregroundStyle(Brand.primary)

                    Spacer(minLength: 24)
                    PulseMark(color: alert.statusColor, waiting: alert.isArmed)
                        .frame(width: 220, height: 220)
                    Text(alert.title)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(Brand.text)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 20)
                    if let caption = alert.caption {
                        Text(caption)
                            .font(.subheadline)
                            .foregroundStyle(Brand.muted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                    }

                    Spacer(minLength: 24)
                    Message(alert: alert)
                    Spacer(minLength: 24)
                    Actions(alert: alert)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
        .background(Brand.background.ignoresSafeArea())
    }
}

private struct Message: View {
    let alert: AlertController
    @State private var volume = AVAudioSession.sharedInstance().outputVolume

    var body: some View {
        VStack(spacing: 8) {
            if alert.isRinging {
                Line(alert.backLine)
            } else if let testAt = alert.testAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Heading("Test alarm in \(max(1, Int(testAt.timeIntervalSince(context.date).rounded(.up)))) seconds",
                            color: Brand.green)
                }
                Line("Lock your phone now. It rings on the lock screen, even on silent.")
            } else if alert.notice == .missed && !alert.isArmed {
                Line(Platform.missedText, color: Brand.amber)
            } else if alert.isArmed {
                Heading("✓ Done. You can stop checking now.", color: Brand.green)
                TimelineView(.periodic(from: .now, by: 8)) { context in
                    Line(alert.waitingLine(at: context.date))
                        .contentTransition(.opacity)
                        .animation(.easeInOut, value: context.date)
                }
                Line(alert.ringMode ? "Your phone will ring when the internet is back." :
                        "You will get a notification when the internet is back.")
                Line("You can lock your phone. BackOnline keeps watching.")
                Line("Do not swipe BackOnline away in the app switcher: that stops the wait.")
            } else if alert.isOnline {
                Line("Open BackOnline when the internet goes down.")
            } else if alert.notificationsBlocked && alert.connection.status != .checking {
                Line("Notifications are off. Allow them so we can tell you when the internet is back.",
                     color: Brand.amber)
            } else if alert.connection.status != .checking {
                if alert.connection.status == .signInNeeded {
                    Line("This Wi-Fi asks you to sign in. Open Settings, tap Wi-Fi, then tap the network to sign in.")
                }
                Heading("Stop checking. We will tell you.", color: Brand.text)
                Line("Put your phone down. We will watch your connection for you.")
                Line("No false alerts. We wait until the internet really works.")
            }

            // The alarm follows the phone's volume
            if alert.ringMode && !alert.isOnline && !alert.isRinging && volume < 0.3 {
                Line("Your volume is low. Turn it up so you can hear the alarm.", color: Brand.amber)
            }
        }
        .onReceive(AVAudioSession.sharedInstance().publisher(for: \.outputVolume)) { volume = $0 }
    }
}

private struct Actions: View {
    @Bindable var alert: AlertController

    var body: some View {
        VStack(spacing: 10) {
            if alert.isRinging {
                PrimaryButton("Stop the sound") { alert.stopRinging() }
            } else if alert.isArmed {
                Button { alert.cancel() } label: {
                    Text("Stop waiting").font(.headline).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 16))
            } else if alert.isOnline {
                // Not a button: a calm green confirmation, as on Android
                Text("✓  You are online")
                    .font(.headline)
                    .foregroundStyle(Brand.green)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Brand.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 16))
            } else if alert.notificationsBlocked && alert.connection.status != .checking {
                PrimaryButton("Allow notifications") { Platform.openNotificationSettings() }
            } else if alert.connection.status != .checking {
                PrimaryButton("Notify me when it is back") { alert.arm() }
                Picker("Alert style", selection: $alert.ringMode) {
                    Text("🔔  Ring").tag(true)
                    Text("🔕  Notification").tag(false)
                }
                .pickerStyle(.segmented)
                Text(alert.ringMode ? "Rings until you stop it, up to 1 minute. It rings even on silent." :
                        "You will get a normal notification.")
                    .font(.footnote)
                    .foregroundStyle(Brand.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if alert.isTesting {
                TextButton("Cancel the test") { alert.cancelTest() }
            } else if !alert.isArmed && !alert.isRinging && alert.connection.status != .checking {
                // Lets the user (and App Review) hear the alarm without waiting for an outage
                TextButton("🔔 Test the alarm") { alert.testAlarm() }
            }
        }
    }
}

private struct PrimaryButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).font(.headline).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 56)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
    }
}

/// A plain text button with a full 44 pt tap area (Apple's minimum)
private struct TextButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}

private struct Heading: View {
    let text: LocalizedStringKey
    let color: Color

    init(_ text: LocalizedStringKey, color: Color) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text).font(.headline).foregroundStyle(color).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Line: View {
    let text: Text
    let color: Color

    init(_ key: LocalizedStringKey, color: Color = Brand.muted) {
        text = Text(key)
        self.color = color
    }

    /// Already-localized text built in code
    @_disfavoredOverload
    init(_ string: String, color: Color = Brand.muted) {
        text = Text(verbatim: string)
        self.color = color
    }

    var body: some View {
        // Wrap, never cut: the screen is pinned to the window height, so SwiftUI would otherwise
        // shorten a line to "…" when space runs out (seen on 390-393 pt wide iPhones)
        text.font(.body).foregroundStyle(color).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}
