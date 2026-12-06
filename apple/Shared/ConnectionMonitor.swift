import Foundation
import Network

enum InternetStatus {
    /// Before the first check finished
    case checking
    case online
    case noInternet
    case signInNeeded
    case disconnected
}

enum Medium {
    case wifi, ethernet, cellular

    var name: String {
        switch self {
        case .wifi: String(localized: "Wi-Fi")
        case .ethernet: String(localized: "Ethernet")
        case .cellular: String(localized: "Mobile data")
        }
    }
}

struct ConnectionState: Equatable {
    /// Status of the home connection (Wi-Fi or Ethernet), or of mobile data when there is no home connection
    var status: InternetStatus
    var medium: Medium?
    /// iPhone only: Wi-Fi is not connected, but mobile data has internet
    var mobileWorks = false

    static let checking = ConnectionState(status: .checking, medium: nil)
}

/**
 * Watches the connection.
 *
 * Like Android's rule (watch Wi-Fi when it is on), the home connection comes first: during a router
 * power cut the iPhone falls back to mobile data, and BackOnline must still see that the home
 * internet is down. So Wi-Fi and Ethernet are checked on their own, without mobile data.
 *
 * NWPathMonitor only says whether a network is connected, not whether the internet works (Android's
 * "validated"). Each check therefore loads Apple's connectivity page, the one iOS and macOS use to
 * detect Wi-Fi sign-in pages.
 */
@MainActor
final class ConnectionMonitor {
    var onChange: ((ConnectionState) -> Void)?
    private(set) var state = ConnectionState.checking

    /// While the user waits, check more often so the alert is not late
    var waiting = false {
        didSet { if waiting != oldValue { refresh() } }
    }

    private let homeMonitor = NWPathMonitor(prohibitedInterfaceTypes: [.cellular])
    private var homePath: NWPath?
    #if os(iOS)
    private let cellMonitor = NWPathMonitor(requiredInterfaceType: .cellular)
    private var cellPath: NWPath?
    #endif
    private var loop: Task<Void, Never>?

    func start() {
        homeMonitor.pathUpdateHandler = { [weak self] path in
            MainActor.assumeIsolated {
                self?.homePath = path
                self?.refresh()
            }
        }
        homeMonitor.start(queue: .main)
        #if os(iOS)
        cellMonitor.pathUpdateHandler = { [weak self] path in
            MainActor.assumeIsolated {
                self?.cellPath = path
                self?.refresh()
            }
        }
        cellMonitor.start(queue: .main)
        #endif
    }

    /// Checks again now, e.g. when a network changed, the app opened or the Mac woke.
    func refresh() {
        loop?.cancel()
        loop = Task { [weak self] in
            var firstCheck = true
            while !Task.isCancelled {
                guard let self else { return }
                let next = await self.check()
                if Task.isCancelled { return }
                if next != self.state {
                    self.state = next
                    self.onChange?(next)
                }
                try? await Task.sleep(for: .seconds(self.delay(after: next, firstCheck: firstCheck)))
                firstCheck = false
            }
        }
    }

    private func delay(after state: ConnectionState, firstCheck: Bool) -> TimeInterval {
        // Online: check now and then, to notice the internet dropping while Wi-Fi stays connected
        if state.status == .online { return 60 }
        // Nothing to check until a network connects (path changes restart the loop)
        if state.status == .disconnected && !state.mobileWorks { return 60 }
        // Just connected: addresses and DNS may need a few seconds
        if firstCheck { return 3 }
        return waiting ? 15 : 30
    }

    private func check() async -> ConnectionState {
        // The system has not reported the networks yet: no answer is better than a wrong one
        #if os(iOS)
        if homePath == nil || cellPath == nil { return .checking }
        #else
        if homePath == nil { return .checking }
        #endif
        if let path = homePath, path.status == .satisfied {
            let medium: Medium = path.usesInterfaceType(.wiredEthernet) ? .ethernet : .wifi
            return ConnectionState(status: await Probe.run(allowCellular: false), medium: medium)
        }
        #if os(iOS)
        if let path = cellPath, path.status == .satisfied {
            if await Probe.run(allowCellular: true) == .online {
                return ConnectionState(status: .disconnected, medium: nil, mobileWorks: true)
            }
            return ConnectionState(status: .noInternet, medium: .cellular)
        }
        #endif
        return ConnectionState(status: .disconnected, medium: nil)
    }
}

/// One internet check. Apple's page answers "Success"; a Wi-Fi sign-in page answers with something else.
enum Probe {
    private static let urls = [
        URL(string: "http://captive.apple.com/hotspot-detect.html")!,
        // A second Apple page, in case the first one is down
        URL(string: "http://www.apple.com/library/test/success.html")!,
    ]

    private static func session(allowCellular: Bool) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.allowsCellularAccess = allowCellular
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        return URLSession(configuration: config)
    }

    private static let homeSession = session(allowCellular: false)
    private static let anySession = session(allowCellular: true)

    #if DEBUG
    /// Testing without cutting the real internet: launch with `-fakeOutageSeconds 40`
    private static let fakeOutageUntil = Date().addingTimeInterval(UserDefaults.standard.double(forKey: "fakeOutageSeconds"))
    #endif

    static func run(allowCellular: Bool) async -> InternetStatus {
        #if DEBUG
        if Date() < fakeOutageUntil { return .noInternet }
        #endif
        let session = allowCellular ? anySession : homeSession
        var gotAnswer = false
        for url in urls {
            guard let (data, response) = try? await session.data(from: url),
                  let http = response as? HTTPURLResponse else { continue }
            if http.statusCode == 200 && String(decoding: data, as: UTF8.self).contains("Success") {
                return .online
            }
            gotAnswer = true
        }
        // Something answered, but not Apple: a sign-in page is in the way
        return gotAnswer ? .signInNeeded : .noInternet
    }
}
