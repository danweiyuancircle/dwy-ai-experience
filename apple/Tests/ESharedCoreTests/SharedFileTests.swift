import XCTest
@testable import ESharedCore

final class SharedFileTests: XCTestCase {
    func testWriteLoadsLazilyIntoIsolatedFileWithoutPathTraversal() async throws {
        let loads = LoadCounter()
        let file = ESharedFile(fileName: "../logs.zip") {
            await loads.increment()
            return Data("payload".utf8)
        }
        let loadedBeforeShare = await loads.value
        XCTAssertEqual(loadedBeforeShare, 0, "创建分享项时不能生成内容")

        let first = try await file.write()
        let second = try await file.write()
        XCTAssertEqual(first.lastPathComponent, "logs.zip")
        XCTAssertEqual(try Data(contentsOf: first), Data("payload".utf8))
        XCTAssertNotEqual(first.deletingLastPathComponent(), second.deletingLastPathComponent(), "每次分享写入独立目录")
        XCTAssertTrue(first.path.hasPrefix(FileManager.default.temporaryDirectory.path))
        let loadedAfterShare = await loads.value
        XCTAssertEqual(loadedAfterShare, 2)
    }

    func testLoadFailurePropagatesSoSystemCancelsShare() async {
        struct Failure: Error {}
        let file = ESharedFile(fileName: "a.txt") { throw Failure() }
        do {
            _ = try await file.write()
            XCTFail("加载失败必须抛出")
        } catch {
            XCTAssertTrue(error is Failure)
        }
    }
}

private actor LoadCounter {
    private(set) var value = 0
    func increment() { value += 1 }
}
