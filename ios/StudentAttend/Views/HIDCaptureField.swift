import SwiftUI
import UIKit

/// Captures HID keyboard-wedge input (card number + Return) without a second text field,
/// so the on-screen test field can keep focus when tapped.
struct HIDCaptureField: UIViewControllerRepresentable {
    var isActive: Bool
    var onSubmit: (String) -> Void

    func makeUIViewController(context: Context) -> HIDCaptureViewController {
        let controller = HIDCaptureViewController()
        controller.onSubmit = onSubmit
        controller.isCaptureActive = isActive
        return controller
    }

    func updateUIViewController(_ controller: HIDCaptureViewController, context: Context) {
        controller.onSubmit = onSubmit
        let wasActive = controller.isCaptureActive
        controller.isCaptureActive = isActive
        if isActive && !wasActive {
            controller.refreshFirstResponder()
        } else if !isActive {
            controller.refreshFirstResponder()
        }
    }
}

final class HIDCaptureViewController: UIViewController {
    var onSubmit: ((String) -> Void)?
    var isCaptureActive = true
    private var buffer = ""

    override var canBecomeFirstResponder: Bool { isCaptureActive }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshFirstResponder()
    }

    func refreshFirstResponder() {
        if isCaptureActive {
            if !isFirstResponder {
                becomeFirstResponder()
            }
        } else if isFirstResponder {
            resignFirstResponder()
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard isCaptureActive else {
            super.pressesBegan(presses, with: event)
            return
        }

        var handled = false
        for press in presses {
            guard let key = press.key else { continue }
            if key.keyCode == .keyboardReturnOrEnter || key.keyCode == .keypadEnter {
                submit()
                handled = true
                continue
            }
            let characters = key.charactersIgnoringModifiers
            if !characters.isEmpty {
                buffer.append(characters)
                handled = true
            }
        }

        if !handled {
            super.pressesBegan(presses, with: event)
        }
    }

    private func submit() {
        let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        buffer = ""
        guard !value.isEmpty else { return }
        onSubmit?(value)
    }
}
