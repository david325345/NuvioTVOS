import XCTest
@testable import NuvioTV

final class InAppDownloadTests: XCTestCase {
    private let torrent = "0123456789abcdef0123456789abcdef01234567"

    private func stream(url: String? = nil, hash: String? = nil) -> NuvioStream {
        NuvioStream(url: url, name: "A", description: nil, addonName: "B", infoHash: hash, filename: "Film.mkv")
    }

    func testNuvioDownloadsOnlyWhatTvOSCant() {
        let usenet = stream(url: UsenetStreamSpec(nzbURL: URL(string: "https://example.com/a.nzb")!).url.absoluteString)
        for debrid in [true, false] {
            for p2p in [true, false] {
                XCTAssertEqual(DownloadLink.way(for: stream(url: "https://example.com/film.mkv"), hasDebrid: debrid, hasP2P: p2p), .system)
                XCTAssertEqual(DownloadLink.way(for: usenet, hasDebrid: debrid, hasP2P: p2p), .inApp)
                XCTAssertNil(DownloadLink.way(for: stream(url: "https://example.com/live/index.m3u8"), hasDebrid: debrid, hasP2P: p2p))
            }
        }
        XCTAssertEqual(DownloadLink.way(for: stream(hash: torrent), hasDebrid: true, hasP2P: true), .system, "debrid goes on while the Apple TV sleeps")
        XCTAssertEqual(DownloadLink.way(for: stream(hash: torrent), hasDebrid: false, hasP2P: true), .inApp)
        XCTAssertNil(DownloadLink.way(for: stream(hash: torrent), hasDebrid: false, hasP2P: false))
        XCTAssertNil(DownloadLink.obstacle(for: usenet))
    }

    // MARK: Going on from what is here

    private func write(_ film: Data, over here: Data?, known: Int64) async throws -> (file: Data, from: Int64) {
        let part = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).partial")
        defer { try? FileManager.default.removeItem(at: part) }
        try here?.write(to: part)
        let first = Box<Int64>(-1)
        try await InAppDownload.write(Int64(film.count), into: part, expecting: known, pace: DownloadPace(), progress: { _, _ in }) { offset in
            if first.value < 0 { first.value = offset }
            return film[Int(offset)..<min(film.count, Int(offset) + 700)]
        }
        return (try Data(contentsOf: part), first.value)
    }

    func testADownloadGoesOnFromWhereItStopped() async throws {
        let film = Data((0..<10_000).map { UInt8(truncatingIfNeeded: $0 * 7) })
        let whole = try await write(film, over: nil, known: 0)
        XCTAssertEqual(whole.file, film)
        let rest = try await write(film, over: film.prefix(4_321), known: 10_000)
        XCTAssertEqual(rest.file, film)
        XCTAssertEqual(rest.from, 4_321)
        let other = try await write(film, over: Data(count: 4_321), known: 9_999)
        XCTAssertEqual(other.file, film, "a part of another file is of no use")
        XCTAssertEqual(other.from, 0)
        let longer = try await write(film, over: Data(count: 12_000), known: 10_000)
        XCTAssertEqual(longer.file, film)
    }

    func testAReleaseThatEndsEarlyIsNotAFilm() async throws {
        let part = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).partial")
        defer { try? FileManager.default.removeItem(at: part) }
        do {
            try await InAppDownload.write(100, into: part, expecting: 0, pace: DownloadPace(), progress: { _, _ in }) { $0 == 0 ? Data(count: 60) : Data() }
            XCTFail("it was taken for whole")
        } catch { XCTAssertEqual(error as? InAppDownload.Problem, .damaged) }
        XCTAssertEqual(DownloadFiles.size(part), 60, "what is here stays for the next time")
    }

    func testADownloadLeavesTheSourceListSomeConnections() {
        XCTAssertEqual([1, 2, 8, 20, 50].map(InAppDownload.connections), [1, 1, 4, 12, 42])
    }

    // MARK: The speed limit

    func testTheLimitHolds() async throws {
        let pace = DownloadPace()
        let clock = ContinuousClock()
        let free = try await clock.measure { for _ in 0..<50 { try await pace.wait(for: 1_000_000) } }
        XCTAssertLessThan(free, .milliseconds(200), "without a limit nothing waits")
        await pace.set(10_000_000)
        let limited = try await clock.measure { for _ in 0..<20 { try await pace.wait(for: 1_000_000) } }
        // 20 MB at 10 MB/s, less the second it may catch up.
        XCTAssertGreaterThan(limited, .milliseconds(900))
        XCTAssertLessThan(limited, .milliseconds(2_500))
    }
}

private final class Box<Value>: @unchecked Sendable {
    var value: Value
    init(_ value: Value) { self.value = value }
}
