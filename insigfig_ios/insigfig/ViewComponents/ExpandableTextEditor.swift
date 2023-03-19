//
//  ClearableTextField.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/2/23.
//

import Foundation
import SwiftUI
import UIKit

// struct ClearableTextView: UIViewRepresentable {
//    @Binding var text: String
//
//    func makeUIView(context: Context) -> UIStackView {
//        let stackView = UIStackView()
//        stackView.axis = .vertical
//        stackView.alignment = .leading
//        stackView.distribution = .fill
//
//        let textField = UITextView()
//        textField.delegate = context.coordinator
//        textField.isSelectable = true
//        textField.textContainer.lineBreakMode = .byCharWrapping
//
//        // Resize the field to match the height needed for the text
//        textField.translatesAutoresizingMaskIntoConstraints = false
//        textField.sizeToFit()
//        textField.isScrollEnabled = false
//
//        stackView.addArrangedSubview(textField)
//        stackView.translatesAutoresizingMaskIntoConstraints = false
//        stackView.sizeToFit()
//        let constraints = [
//            textField.centerXAnchor.constraint(equalTo: stackView.centerXAnchor),
//            textField.centerYAnchor.constraint(equalTo: stackView.centerYAnchor),
//            textField.widthAnchor.constraint(equalTo: stackView.widthAnchor),
//            textField.heightAnchor.constraint(equalTo: stackView.heightAnchor),
//        ]
////        NSLayoutConstraint.activate(constraints)
////        // Layout for Stack View
////        [stackView.centerXAnchor constraintEqualToAnchor: self.view.centerXAnchor].active = true
////        [stackView.centerYAnchor constraintEqualToAnchor: self.view.centerYAnchor].active = true
////        stackView.anc
//        return stackView
//    }
//
//    func updateUIView(_ uiView: UIStackView, context: Context) {
//        (uiView.arrangedSubviews[0] as! UITextView).text = self.text
//    }
//
//    // The coordinator will sync the state of the UIKit TextField with the parent binding
//    func makeCoordinator() -> Coordinator {
//        Coordinator(self.$text)
//    }
//
//    class Coordinator: NSObject, UITextViewDelegate {
//        var text: Binding<String>
//
//        init(_ text: Binding<String>) {
//            self.text = text
//        }
//
//        func textViewDidChange(_ textView: UITextView) {
//            self.text.wrappedValue = textView.text
//        }
//    }
// }
//
// struct ViewHeightKey: PreferenceKey {
//    typealias Value = CGFloat
//    static var defaultValue = CGFloat.zero
//    static func reduce(value: inout Value, nextValue: () -> Value) {
//        value += nextValue()
//    }
// }

struct ExpandableTextEditor: View {
    @Binding var content: String
    @State private var height = CGFloat()

//    init(content: Binding<String?>) {
//        self._content = Binding(content, "")
//    }

    var body: some View {
//        You can also try this as an alternative:
        TextEditor(text: self.$content)
            .lineSpacing(0)
            .fixedSize(horizontal: false, vertical: true)
            .scrollDisabled(true)
            .scrollDismissesKeyboard(.interactively)
            .layoutPriority(100)

//        GeometryReader { _ in
//            TextEditor(text: self.$content)
//                .scrollDisabled(true)
//                .fixedSize(horizontal: false, vertical: true)
//                .background(GeometryReader {
//                    Color.clear
//                        .preference(key: ViewHeightKey.self, value: $0.frame(in: .local).size.height)
//                })
//        }
//        .scrollDismissesKeyboard(.interactively)
//        .frame(height: self.height, alignment: .center)
//        .onPreferenceChange(ViewHeightKey.self) { value in
//            self.height = value
//        }
    }
}
