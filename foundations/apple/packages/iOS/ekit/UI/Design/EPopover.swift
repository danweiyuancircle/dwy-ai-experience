#if os(iOS)
import SwiftUI

/// A native popover attached to its trigger. Compact layouts use the system adaptation by default.
/// Read-only content relies on outside dismissal. Do not add a Close button.
/// Dismiss after a single choice. Keep multiple choices and sliders open while editing.
/// Use .eAlert for confirmation and ESheet for complex forms.
public struct EPopover<Trigger: View, Content: View>: View {
    @State private var isShowing = false
    private let isPresented: Binding<Bool>?
    private let attachmentAnchor: PopoverAttachmentAnchor
    private let arrowEdge: Edge?
    private let compactAdaptation: PresentationAdaptation
    private let trigger: (@escaping () -> Void) -> Trigger
    private let content: (@escaping () -> Void) -> Content

    /// Uses local presentation state by default. Supply `isPresented` when the caller also opens
    /// or closes the popover. Call the trigger's `show` action to open it, and the content's
    /// `dismiss` action when a selection should close it. Use `.popover` for `compactAdaptation`
    /// only when the content fits the compact layout.
    public init(
        isPresented: Binding<Bool>? = nil,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        compactAdaptation: PresentationAdaptation = .automatic,
        @ViewBuilder trigger: @escaping (_ show: @escaping () -> Void) -> Trigger,
        @ViewBuilder content: @escaping (_ dismiss: @escaping () -> Void) -> Content
    ) {
        self.isPresented = isPresented
        self.attachmentAnchor = attachmentAnchor
        self.arrowEdge = arrowEdge
        self.compactAdaptation = compactAdaptation
        self.trigger = trigger
        self.content = content
    }

    public var body: some View {
        let presentation = isPresented ?? $isShowing
        trigger { presentation.wrappedValue = true }
            .popover(isPresented: presentation, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge) {
                content { presentation.wrappedValue = false }
                    .presentationCompactAdaptation(compactAdaptation)
            }
    }
}

public extension EPopover where Trigger == EButton<EIcon> {
    /// Uses a themed icon button. `title` supplies its accessible name.
    init(
        _ title: LocalizedStringResource,
        systemImage: String,
        isPresented: Binding<Bool>? = nil,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        compactAdaptation: PresentationAdaptation = .automatic,
        @ViewBuilder content: @escaping (_ dismiss: @escaping () -> Void) -> Content
    ) {
        self.init(
            isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge,
            compactAdaptation: compactAdaptation,
            trigger: { EButton(title, systemImage: systemImage, iconOnly: true, action: $0) }, content: content
        )
    }
}
#endif
