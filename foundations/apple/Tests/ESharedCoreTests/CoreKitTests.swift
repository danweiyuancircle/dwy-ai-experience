import XCTest
@testable import ESharedCore

final class CoreKitTests: XCTestCase {
    func testByteCountCompact() {
        XCTAssertEqual(EByteCount.compact(UInt32(560)), "560B")
        XCTAssertEqual(EByteCount.compact(UInt32(200 * 1024)), "200K")
        XCTAssertEqual(EByteCount.compact(UInt64(0)), "0B")
    }

    func testTimeFormatMmss() {
        XCTAssertEqual(ETimeFormat.mmss(0), "00:00")
        XCTAssertEqual(ETimeFormat.mmss(65), "01:05")
        XCTAssertEqual(ETimeFormat.mmss(25 * 60), "25:00")
        XCTAssertEqual(ETimeFormat.mmss(-3), "00:00")
    }

    func testHexData() {
        XCTAssertEqual(Data(hexString: "0a0b")?.count, 2)
        XCTAssertNil(Data(hexString: "0a0"))
        XCTAssertNil(Data(hexString: "zz"))
    }
}
