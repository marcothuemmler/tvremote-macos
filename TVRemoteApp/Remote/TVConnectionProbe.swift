#if DEBUG
import Dispatch
import Network

enum TVConnectionProbe {
    nonisolated static func run(host: String, port: UInt16) {
        guard !host.isEmpty, port != 0, let endpointPort = NWEndpoint.Port(rawValue: port) else {
            print("[TVConnectionProbe] Discovery did not provide a host and port.")
            return
        }

        let queue = DispatchQueue(label: "TVRemoteApp.ConnectionProbe")
        let connection = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .tcp)
        print("[TVConnectionProbe] Connecting directly to \(host):\(port)")

        connection.stateUpdateHandler = { [weak connection] state in
            switch state {
            case .ready:
                print("[TVConnectionProbe] Direct TCP connection ready.")
                connection?.cancel()
            case .waiting(let error):
                print("[TVConnectionProbe] Waiting: \(error); reason: \(String(describing: connection?.currentPath?.unsatisfiedReason))")
            case .failed(let error):
                print("[TVConnectionProbe] Failed: \(error)")
                connection?.cancel()
            default:
                break
            }
        }

        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + .seconds(5)) {
            switch connection.state {
            case .setup, .preparing, .waiting:
                print("[TVConnectionProbe] Direct connection did not become ready within 5 seconds.")
                connection.cancel()
            default:
                break
            }
        }
    }
}
#endif
