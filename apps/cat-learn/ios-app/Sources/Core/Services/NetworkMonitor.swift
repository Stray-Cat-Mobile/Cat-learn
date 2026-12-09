// Port of src/hooks/useOnlineStatus.ts and src/components/OfflineIndicator.tsx
// Evidence: apps/Cat-learn/src/hooks/useOnlineStatus.ts

import Foundation
import Combine
#if canImport(Network)
import Network
#endif

public final class NetworkMonitor: ObservableObject {
    @Published public var isOnline: Bool = true

    #if canImport(Network)
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.rebuild.catlearn.network")
    #endif

    public init() {
        #if canImport(Network)
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            DispatchQueue.main.async {
                self?.isOnline = online
            }
        }
        monitor.start(queue: queue)
        #endif
    }

    deinit {
        #if canImport(Network)
        monitor.cancel()
        #endif
    }
}
