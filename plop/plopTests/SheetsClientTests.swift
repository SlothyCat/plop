import XCTest
@testable import plop

final class SheetsClientTests: XCTestCase {

    override func tearDown() { MockURLProtocol.handler = nil; super.tearDown() }

    private func client() -> SheetsClient {
        SheetsClient(token: "T", session: MockURLProtocol.session())
    }
    private func ok(_ json: String) -> (HTTPURLResponse, Data) {
        (HTTPURLResponse(url: URL(string: "https://x")!, statusCode: 200,
                         httpVersion: nil, headerFields: nil)!, Data(json.utf8))
    }
    private func status(_ code: Int, _ json: String = "{}") -> (HTTPURLResponse, Data) {
        (HTTPURLResponse(url: URL(string: "https://x")!, statusCode: code,
                         httpVersion: nil, headerFields: nil)!, Data(json.utf8))
    }

    /// Routes a request to a canned response by method + URL substring.
    private func route(_ request: URLRequest) throws -> (HTTPURLResponse, Data) {
        let url = request.url!.absoluteString
        let method = request.httpMethod!
        switch (method, url) {
        case ("GET", let u) where u.contains("/drive/v3/files?") && u.contains("folder"):
            return ok(#"{"files":[{"id":"FOLDER"}]}"#)
        case ("GET", let u) where u.contains("/drive/v3/files?"):
            return ok(#"{"files":[]}"#)
        case ("POST", let u) where u.hasSuffix("/v4/spreadsheets"):
            return ok(#"{"spreadsheetId":"SS","spreadsheetUrl":"https://docs.google.com/SS"}"#)
        case ("PATCH", _):
            return ok(#"{"id":"SS"}"#)
        case ("GET", let u) where u.contains("/v4/spreadsheets/SS?"):
            return ok(#"{"sheets":[]}"#)
        case ("POST", let u) where u.contains(":batchUpdate"):
            return ok(#"{}"#)
        case ("POST", let u) where u.contains(":clear"):
            return ok(#"{}"#)
        case ("PUT", let u) where u.contains("/values/"):
            return ok(#"{}"#)
        default:
            XCTFail("unexpected request \(method) \(url)"); return status(500)
        }
    }

    func test_upload_happyPath_returnsSpreadsheetURL() async throws {
        MockURLProtocol.handler = route
        let sheets = [MonthSheet(year: 2026, month: 6, values: [["June 2026"], ["x", "1"]])]
        let url = try await client().upload(monthSheets: sheets)
        XCTAssertEqual(url.absoluteString, "https://docs.google.com/SS")
    }

    func test_upload_mapsStorageFull() async {
        MockURLProtocol.handler = { _ in
            (HTTPURLResponse(url: URL(string: "https://x")!, statusCode: 403,
                             httpVersion: nil, headerFields: nil)!,
             Data(#"{"error":{"errors":[{"reason":"storageQuotaExceeded"}]}}"#.utf8))
        }
        let sheets = [MonthSheet(year: 2026, month: 6, values: [["x"]])]
        do {
            _ = try await client().upload(monthSheets: sheets)
            XCTFail("expected throw")
        } catch {
            XCTAssertEqual(error as? ExportError, .storageFull)
        }
    }

    // MARK: holiday

    /// Thread-safe request log ("METHOD url" plus the decoded body).
    private final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(line: String, body: String)] = []
        func add(_ r: URLRequest) {
            lock.lock(); defer { lock.unlock() }
            items.append(("\(r.httpMethod!) \(r.url!.absoluteString)", Log.body(r)))
        }
        var all: [(line: String, body: String)] { lock.lock(); defer { lock.unlock() }; return items }
        static func body(_ r: URLRequest) -> String {
            if let d = r.httpBody { return String(bytes: d, encoding: .utf8) ?? "" }
            guard let stream = r.httpBodyStream else { return "" }
            stream.open(); defer { stream.close() }
            var data = Data()
            var buf = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buf, maxLength: buf.count)
                if n <= 0 { break }
                data.append(buf, count: n)
            }
            return String(bytes: data, encoding: .utf8) ?? ""
        }
    }

    private let holidaySheet = HolidaySheet(spreadsheetName: "plop holiday – Japan (2026-03-01)",
                                            tabTitle: "Trip", values: [["Japan"]])

    func test_uploadHoliday_newSpreadsheet_createsNamedFileAndTab() async throws {
        let log = Log()
        MockURLProtocol.handler = { req in log.add(req); return try self.route(req) }
        let url = try await client().upload(holidaySheet: holidaySheet)
        XCTAssertEqual(url.absoluteString, "https://docs.google.com/SS")

        let items = log.all
        let create = try XCTUnwrap(items.first { $0.line.hasPrefix("POST") && $0.line.hasSuffix("/v4/spreadsheets") })
        XCTAssertTrue(create.body.contains("plop holiday – Japan (2026-03-01)"), create.body)
        let lines = items.map(\.line)
        let add = try XCTUnwrap(lines.firstIndex { $0.contains(":batchUpdate") })
        XCTAssertTrue(items[add].body.contains("\"title\":\"Trip\""), items[add].body)
        let clear = try XCTUnwrap(lines.firstIndex { $0.contains(":clear") })
        let put = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("PUT") })
        XCTAssertLessThan(add, clear)
        XCTAssertLessThan(clear, put)
    }

    func test_uploadHoliday_existingSpreadsheet_reusesIt() async throws {
        let log = Log()
        MockURLProtocol.handler = { req in
            log.add(req)
            let url = req.url!.absoluteString
            if req.httpMethod == "GET", url.contains("/drive/v3/files?"), !url.contains("folder") {
                return self.ok(#"{"files":[{"id":"SS"}]}"#)
            }
            if req.httpMethod == "GET", url.contains("/v4/spreadsheets/SS?") {
                return self.ok(#"{"sheets":[{"properties":{"title":"Trip"}}]}"#)
            }
            return try self.route(req)
        }
        let url = try await client().upload(holidaySheet: holidaySheet)
        XCTAssertEqual(url.absoluteString, "https://docs.google.com/spreadsheets/d/SS")

        let lines = log.all.map(\.line)
        XCTAssertFalse(lines.contains { $0.hasPrefix("POST") && $0.hasSuffix("/v4/spreadsheets") }, "\(lines)")
        XCTAssertFalse(lines.contains { $0.hasPrefix("PATCH") }, "\(lines)")
        XCTAssertFalse(lines.contains { $0.contains(":batchUpdate") }, "\(lines)")
        XCTAssertEqual(lines.filter { $0.contains(":clear") }.count, 1)
        let puts = lines.filter { $0.hasPrefix("PUT") }
        XCTAssertEqual(puts.count, 1)
        XCTAssertTrue(puts[0].contains("Trip"), puts[0])
    }
}
