import ServiceManagement
import SwiftUI

/// The window that opens from the menu-bar icon.
struct MenuContent: View {
    @Bindable var alert: AlertController
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                PulseMark(color: alert.statusColor, waiting: alert.isArmed)
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(alert.title)
                        .font(.headline)
                        .foregroundStyle(Brand.text)
                    if let caption = alert.caption {
                        Text(caption)
                            .font(.subheadline)
                            .foregroundStyle(Brand.muted)
                    }
                }
            }

            message
            actions

            Divider()
            Toggle("Open BackOnline at login", isOn: $openAtLogin)
                .onChange(of: openAtLogin) { _, on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                }
            Button("Quit BackOnline") { NSApp.terminate(nil) }
                .buttonStyle(.link)
        }
        .padding(16)
        .frame(width: 320)
        .tint(Brand.primary)
        // The user may have allowed notifications in System Settings since the menu last opened
        .onAppear { alert.refreshNotificationPermission() }
    }

    @ViewBuilder private var message: some View {
        VStack(alignment: .leading, spacing: 6) {
            if alert.isRinging {
                Text(verbatim: alert.backLine)
            } else if alert.notice == .missed && !alert.isArmed {
                Text(verbatim: Platform.missedText).foregroundStyle(Brand.amber)
            } else if alert.isArmed {
                Text("✓ Done. You can stop checking now.")
                    .font(.headline)
                    .foregroundStyle(Brand.green)
                TimelineView(.periodic(from: .now, by: 8)) { context in
                    Text(verbatim: alert.waitingLine(at: context.date))
                }
                Text(alert.ringMode ? "Your Mac will ring when the internet is back." :
                        "You will get a notification when the internet is back.")
                Text("Keep the lid open. Your Mac stays awake while BackOnline waits.")
                    .foregroundStyle(Brand.amber)
            } else if alert.isOnline {
                Text("When the internet goes down, open this menu and click “Notify me when it is back”.")
            } else if alert.notificationsBlocked && alert.connection.status != .checking {
                Text("Notifications are off. Allow them so we can tell you when the internet is back.")
                    .foregroundStyle(Brand.amber)
            } else if alert.connection.status != .checking {
                if alert.connection.status == .signInNeeded {
                    Text("This Wi-Fi asks you to sign in. Open your web browser to sign in.")
                }
                Text("Stop checking. We will tell you.").font(.headline).foregroundStyle(Brand.text)
                Text("No false alerts. We wait until the internet really works.")
            }
        }
        .font(.callout)
        .foregroundStyle(Brand.muted)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var actions: some View {
        if alert.isRinging {
            wideButton("Stop the sound", prominent: true) { alert.stopRinging() }
        } else if alert.isArmed {
            wideButton("Stop waiting", prominent: false) { alert.cancel() }
        } else if !alert.isOnline && alert.notificationsBlocked && alert.connection.status != .checking {
            wideButton("Allow notifications", prominent: true) { Platform.openNotificationSettings() }
        } else if !alert.isOnline && alert.connection.status != .checking {
            wideButton("Notify me when it is back", prominent: true) { alert.arm() }
            Picker("Alert style", selection: $alert.ringMode) {
                Text("🔔 Ring").tag(true)
                Text("🔕 Notification").tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(alert.ringMode ? "Rings until you stop it, up to 1 minute." : "You will get a normal notification.")
                .font(.caption)
                .foregroundStyle(Brand.muted)
        }
    }

    private func wideButton(_ title: LocalizedStringKey, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity, minHeight: 28)
        }
        .controlSize(.large)
        .buttonStyle(prominent ? AnyPrimitiveButtonStyle(.borderedProminent) : AnyPrimitiveButtonStyle(.bordered))
    }
}

/// Lets one helper pick between two button styles.
private struct AnyPrimitiveButtonStyle: PrimitiveButtonStyle {
    private let make: (Configuration) -> AnyView

    init<S: PrimitiveButtonStyle>(_ style: S) {
        make = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        make(configuration)
    }
}
