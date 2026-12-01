import Foundation
import Network

/// The test's log for a computer on the same network, as Nuvio's plugin pages are: the app's
/// answers per path come from `answer`. One request per connection, then it closes.
final class LogServer {
    private var listener: NWListener?
    /// The content type and body for a path, or nil (404). Called on the main queue.
    private let answer: (String) -> (String, Data)?

    init(answer: @escaping (String) -> (String, Data)?) {
        self.answer = answer
    }

    func start(port: UInt16) throws {
        guard let port = NWEndpoint.Port(rawValue: port) else { return }
        let listener = try NWListener(using: .tcp, on: port)
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        listener.start(queue: .main)
        self.listener = listener
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, _, _ in
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let target = request.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let path = String(target.split(separator: "?").first ?? "/")
            let found = self?.answer(path)
            let (type, body) = found ?? ("text/plain; charset=utf-8", Data("not found\n".utf8))
            var head = "HTTP/1.1 \(found == nil ? "404 Not Found" : "200 OK")\r\n"
            head += "Content-Type: \(type)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n"
            if path.hasSuffix(".txt") || path.hasSuffix(".json") {
                head += "Content-Disposition: inline; filename=\"\(path.dropFirst())\"\r\n"
            }
            head += "\r\n"
            connection.send(content: Data(head.utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }

    /// The Apple TV's IPv4 address on the local network: the first of its en interfaces that has one.
    static func localAddress() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        var found: [(name: String, address: String)] = []
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: entry.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                found.append((name, String(cString: host)))
            }
        }
        return found.sorted { $0.name < $1.name }.first?.address
    }
}

/// Text made safe for HTML.
func htmlEscaped(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
}
