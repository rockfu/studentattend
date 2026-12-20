import SwiftUI
import UIKit

struct TestCardField: UIViewRepresentable {
    @Binding var text: String
    var onFocusChange: (Bool) -> Void
    var onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onFocusChange: onFocusChange, onSubmit: onSubmit)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.placeholder = "輸入 10 位 EM 卡號"
        field.keyboardType = .numberPad
        field.borderStyle = .roundedRect
        field.font = .monospacedDigitSystemFont(ofSize: 22, weight: .regular)
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .done
        field.accessibilityLabel = "測試卡號輸入"
        field.accessibilityIdentifier = "test-card-field"
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)

        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        let submit = UIBarButtonItem(title: "確認卡號", style: .done, target: context.coordinator, action: #selector(Coordinator.submitFromAccessory))
        submit.accessibilityIdentifier = "confirm-test-card"
        toolbar.items = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            submit
        ]
        field.inputAccessoryView = toolbar
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onFocusChange = onFocusChange
        context.coordinator.onSubmit = onSubmit
        if uiView.text != text {
            uiView.text = text
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        var onFocusChange: (Bool) -> Void
        var onSubmit: () -> Void

        init(text: Binding<String>, onFocusChange: @escaping (Bool) -> Void, onSubmit: @escaping () -> Void) {
            self.text = text
            self.onFocusChange = onFocusChange
            self.onSubmit = onSubmit
        }

        @objc func editingChanged(_ field: UITextField) {
            let digits = (field.text ?? "").filter(\.isNumber)
            field.text = digits
            text.wrappedValue = digits
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            onFocusChange(true)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            onFocusChange(false)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            submitFromAccessory()
            return true
        }

        @objc func submitFromAccessory() {
            onSubmit()
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }
}
