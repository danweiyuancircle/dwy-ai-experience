#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class MacSegmentedPickerTests: XCTestCase {
    private func height<V: View>(_ view: V) -> CGFloat {
        _ = NSApplication.shared
        return NSHostingView(rootView: view.labelsHidden().fixedSize()).fittingSize.height
    }

    func testSegmentedPickerUsesNativeSizesForThemeDensityAndExplicitOverride() {
        let choices = Group {
            Text("IP").tag(0)
            Text("Pair").tag(1).disabled(true)
        }
        let picker = EChoicePicker("Mode", selection: .constant(0), presentation: .segmented) { choices }
        let native = Picker("Mode", selection: .constant(0)) { choices }.pickerStyle(.segmented)
        for (density, size) in [(EControlTheme.Density.compact, ControlSize.regular),
                                (.standard, .large), (.comfortable, .extraLarge)] {
            let theme = EControlTheme.standard.applyingDensity(density)
            XCTAssertEqual(height(picker.eControlTheme(theme)), height(native.controlSize(size).eControlTheme(theme)), accuracy: 0.5)
        }
        var theme = EControlTheme.standard
        theme.actionHeight = 35
        XCTAssertEqual(height(picker.eControlTheme(theme)), height(native.controlSize(.large).eControlTheme(theme)), accuracy: 0.5)
        theme.actionControlSize = .small
        XCTAssertEqual(height(picker.eControlTheme(theme)), height(native.controlSize(.small).eControlTheme(theme)), accuracy: 0.5)
    }
}
#endif
