//
//  ClearableTextField.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/2/23.
//

import Foundation
import SwiftUI
import UIKit

struct ExpandableTextEditor: View {
    @Binding var content: String
    @State private var height: CGFloat = .zero
    public var placeholder: String = "Placeholder"

    struct ViewHeightKey: PreferenceKey {
        typealias Value = CGFloat
        static var defaultValue = CGFloat.zero
        static func reduce(value: inout Value, nextValue: () -> Value) {
            value += nextValue()
        }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            TextField(self.placeholder, text: self.$content, axis: .vertical)
                .textCase(nil)
                .padding(.zero)
//                .border(.blue)

//            Text(self.content)
//                .padding(.zero)
            ////                .border(.red)
//                .opacity(0)
        }
    }

//    Option #2: the more glitchier way. It works for the most part, but there is some weird
//              padding behavior that I couldn't figure out (when the editor element is focused and
//              user starts typing in it).
//    var body: some View {
//        ZStack(alignment: .leading) {
//            TextEditor(text: self.$content)
//                .frame(minHeight: 35)
//                .fixedSize(horizontal: false, vertical: true)
//                .scrollDismissesKeyboard(.interactively)
//                .padding(.zero)
//                .border(.blue)
//
//            // To fix the height issues:
//            Text(self.content)
//                .opacity(0)
//                .fixedSize()
//                .allowsHitTesting(false)
//                .padding([.top, .bottom], 15)
//                .border(.red)
//        }
//    }
}

// Some other solution I found online: (you can google it to find the original stack overflow lol)
// struct MLBTextEditor: View {
//    var title: String
//    var text: Binding<String>
//    var placeHolder: String
//
//    @FocusState private var detailIsFocused: Bool
//
//    init(title: String, text: Binding<String>, placeholder: String) {
//        UITextView.appearance().backgroundColor = .clear
//        self.title = title
//        self.text = text
//        self.placeHolder = placeholder
//    }
//
//    var body: some View {
//        VStack(alignment: .leading, spacing: 7) {
//            if !title.isEmpty {
//                Text(title)
////                    .font(.custom(Nunito.Medium.rawValue, size: 13))
//            }
//
//            ZStack(alignment: .topLeading) {
//                if text.wrappedValue.isEmpty {
//                    Text(placeHolder)
//                        .padding(.all)
//                        .foregroundColor(.gray)
////                        .font(.custom(Roboto.Regular.rawValue, size: 14))
//                }
//
//                TextEditor(text: text)
////                    .font(.custom(Roboto.Regular.rawValue, size: 14))
//                    .padding(15)
//                    .focused($detailIsFocused)
//                    .opacity(text.wrappedValue.isEmpty ? 0.25 : 1)
//                    .foregroundColor(self.text.wrappedValue == placeHolder ? .gray : .primary)
//                    // this onchange method is use to close the keyboard
//                    .onChange(of: text.wrappedValue) { _ in
//                        if !text.wrappedValue.filter({ $0.isNewline }).isEmpty {
//                            detailIsFocused = false
//                        }
//                    }
//            }
//            .onTapGesture {
//                if text.wrappedValue.isEmpty {
//                    text.wrappedValue = " "
//                }
//            }
//
//            .overlay(
//                RoundedRectangle(cornerRadius: 5)
//                    .stroke(.gray, lineWidth: 1)
//            )
//        }
//    }
// }
