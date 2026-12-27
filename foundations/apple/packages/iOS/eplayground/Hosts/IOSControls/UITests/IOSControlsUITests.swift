import XCTest

final class IOSControlsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testFeedbackChannelsAndCopyDismissal() {
        app.terminate()
        app.launchArguments = ["--feedback-preview", "-AppleLanguages", "(en)"]
        app.launch()
        let entry = app.buttons["Contact us"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()
        let rows = ["email", "discord", "qqGroup", "wechat"].map { app.buttons["feedback." + $0] }
        XCTAssertTrue(rows[0].waitForExistence(timeout: 3))
        for (row, action) in zip(rows, ["Write email", "Open", "Copy", "Copy"]) {
            XCTAssertTrue(row.isHittable)
            XCTAssertTrue(row.label.contains(action))
        }
        for (first, second) in zip(rows, rows.dropFirst()) {
            XCTAssertLessThan(first.frame.midY, second.frame.midY)
        }
        rows[2].tap()
        XCTAssertTrue(rows[2].waitForNonExistence(timeout: 3))
        entry.tap()
        XCTAssertTrue(rows[3].waitForExistence(timeout: 3))
    }

    func testTextInputUpdatesVisibleBindingWithoutTrimming() {
        let field = app.textFields["showcase.name"]
        reveal(field)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        field.typeText("  sample  ")
        XCTAssertEqual(field.value as? String, "  sample  ")
        let boundValue = app.staticTexts["showcase.nameValue"]
        XCTAssertTrue(boundValue.waitForExistence(timeout: 3))
        XCTAssertEqual(boundValue.label, "  sample  ")
    }

    func testSegmentSelectionWritesBinding() {
        let control = app.descendants(matching: .any).matching(identifier: "showcase.segment").firstMatch
        reveal(control)
        let second = control.buttons.element(boundBy: 1)
        XCTAssertGreaterThanOrEqual(second.frame.height, 44)
        XCTAssertEqual(second.frame.width, control.buttons.element(boundBy: 0).frame.width, accuracy: 1)
        second.tap()
        XCTAssertTrue(second.isSelected)
        XCTAssertEqual(app.staticTexts["showcase.segmentValue"].value as? String, "1")
        control.buttons.element(boundBy: 0).tap()
        XCTAssertEqual(app.staticTexts["showcase.segmentValue"].value as? String, "0")
    }

    func testFullWidthPrimaryActionEdgesEachTriggerOnce() {
        let button = app.buttons["showcase.primary"]
        reveal(button)
        XCTAssertGreaterThan(button.frame.width, app.frame.width * 0.65)
        button.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.5)).tap()
        let count = app.staticTexts["showcase.actionCount"]
        XCTAssertEqual(count.value as? String, "1")
        button.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertEqual(count.value as? String, "2")
        XCTAssertTrue(button.isEnabled)
    }

    func testMixedActionsFollowSceneThemeAndRemainInteractive() {
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        var standardHeight: CGFloat = 0
        for alternate in [false, true] {
            app.launch()
            if alternate {
                app.switches["showcase.alternateBrand"].tap()
            }
            let icon = app.buttons["showcase.addItem"]
            let menu = app.buttons["showcase.moreActions"]
            let text = app.buttons["showcase.retryAction"]
            reveal(icon)
            XCTAssertEqual(menu.label, "More actions")
            XCTAssertGreaterThanOrEqual(icon.frame.width, 44)
            XCTAssertGreaterThanOrEqual(menu.frame.width, 44)
            XCTAssertGreaterThanOrEqual(icon.frame.height, 44)
            for sibling in [menu, text] {
                XCTAssertEqual(sibling.frame.height, icon.frame.height, accuracy: 1)
                XCTAssertEqual(sibling.frame.midY, icon.frame.midY, accuracy: 1)
            }
            if alternate {
                XCTAssertGreaterThan(icon.frame.height, standardHeight)
            } else {
                standardHeight = icon.frame.height
            }
            let capture = XCTAttachment(screenshot: app.screenshot())
            capture.name = alternate ? "mixed-actions-alternate" : "mixed-actions-standard"
            capture.lifetime = .keepAlways
            add(capture)
            icon.tap()
            text.tap()
            XCTAssertEqual(app.staticTexts["showcase.actionCount"].value as? String, "2")
            menu.tap()
            let item = app.buttons["showcase.firstMenuAction"]
            XCTAssertTrue(item.waitForExistence(timeout: 3))
            item.tap()
            XCTAssertTrue(item.waitForNonExistence(timeout: 3))
            app.terminate()
        }
    }

    func testFeedbackToastsDismissWithoutActions() {
        app.terminate()
        for dark in [false, true] {
            app.launchArguments = ["--feedback-preview", "-AppleLanguages", "(zh-Hans)"]
            if dark { app.launchArguments.append("--feedback-dark") }
            app.launch()
            let copy = app.buttons["showcase.copyToast"]
            XCTAssertTrue(copy.waitForExistence(timeout: 5))
            copy.tap()
            let toast = app.descendants(matching: .any)["toast"].firstMatch
            XCTAssertTrue(toast.exists, app.debugDescription)
            let copied = XCTAttachment(screenshot: app.screenshot())
            copied.name = dark ? "feedback-toast-dark" : "feedback-toast-light"
            copied.lifetime = .keepAlways
            add(copied)
            XCTAssertTrue(toast.waitForNonExistence(timeout: 3))

            app.buttons["showcase.errorToast"].tap()
            XCTAssertTrue(toast.exists, app.debugDescription)
            XCTAssertEqual(toast.descendants(matching: .button).count, 0)
            XCTAssertTrue(toast.waitForNonExistence(timeout: 3))
            app.terminate()
        }
    }

    func testAlertDismissesAndCanReopenWithLocalizedText() {
        for (language, title, dismiss) in [("en", "Information", "Got it"), ("zh-Hans", "提示", "知道了")] {
            launchDialogs(language: language)
            for _ in 0..<2 {
                app.buttons["showcase.alert"].tap()
                let alert = app.alerts.firstMatch
                XCTAssertTrue(alert.waitForExistence(timeout: 3))
                XCTAssertTrue(alert.staticTexts[title].exists)
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "alert-\(language)"
                attachment.lifetime = .keepAlways
                add(attachment)
                alert.buttons[dismiss].tap()
                XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
                XCTAssertEqual(app.staticTexts["showcase.alertPresented"].value as? String, "false")
            }
        }
    }

    func testConfirmCancelDoesNotPerformActionAndConfirmRunsOnce() {
        launchDialogs()
        let trigger = app.buttons["showcase.confirm"]
        let count = app.staticTexts["showcase.confirmCount"]
        trigger.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertEqual(count.value as? String, "0")
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        XCTAssertEqual(count.value as? String, "0")
        trigger.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "destructive-confirm"
        attachment.lifetime = .keepAlways
        add(attachment)
        alert.buttons["Delete"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        XCTAssertEqual(count.value as? String, "1")
        XCTAssertEqual(app.staticTexts["showcase.confirmPresented"].value as? String, "false")
        trigger.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        alert.buttons["Delete"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        XCTAssertEqual(count.value as? String, "2")
    }

    func testErrorAlertPreservesRawMessageAndClearsBindingOnDismiss() {
        launchDialogs()
        let state = app.staticTexts["showcase.errorPresent"]
        XCTAssertEqual(state.value as? String, "false")
        for _ in 0..<2 {
            app.buttons["showcase.errorAlert"].tap()
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 3))
            XCTAssertTrue(alert.staticTexts["server.error.key"].exists)
            alert.buttons["Got it"].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
            XCTAssertEqual(state.value as? String, "false")
        }
    }

    private func launchDialogs(language: String = "en") {
        app.terminate()
        app.launchArguments = ["--dialogs-preview", "-AppleLanguages", "(\(language))"]
        app.launch()
        XCTAssertTrue(app.buttons["showcase.alert"].waitForExistence(timeout: 5))
    }

    private func reveal(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let scrollView = app.scrollViews.firstMatch
        for _ in 0..<12 {
            if element.exists && element.isHittable { return }
            scrollView.swipeUp()
        }
        XCTFail("Showcase element did not become hittable: \(element.identifier)", file: file, line: line)
    }
}
