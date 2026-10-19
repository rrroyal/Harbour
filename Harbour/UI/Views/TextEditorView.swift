//
//  TextEditorView.swift
//  Harbour
//
//  Created by royal on 17/08/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

// MARK: - TextEditorView

struct TextEditorView: View {
	@Environment(\.dismiss) private var dismiss
	@Binding private var backingText: String
	@State private var text: String
	@State private var selection: TextSelection?
	@ScaledMetric(relativeTo: .body) private var fontSize: Double = 12
	@FocusState private var textFieldFocused: Bool
	private let navigationTitle: String

	init(text: Binding<String>, navigationTitle: String) {
		self._text = .init(initialValue: text.wrappedValue)
		self._backingText = text
		self.navigationTitle = navigationTitle
	}

	var body: some View {
		NavigationStack {
			TextEditor(text: $text, selection: $selection)
				.font(.system(size: fontSize))
				.fontDesign(.monospaced)
				#if os(iOS)
				.keyboardType(.alphabet)
				.textInputAutocapitalization(.never)
				#endif
				.autocorrectionDisabled()
//				.textSelectionAffinity(.downstream)
				.focused($textFieldFocused)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
				.toolbar {
					toolbarContent
				}
				.addingCloseButton(hasChanges: text != backingText)
				.navigationTitle(navigationTitle)
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
		}
		#if os(iOS)
		.onAppear {
			selection = .init(insertionPoint: text.endIndex)
			textFieldFocused = true
		}
		#endif
	}
}

// MARK: - TextEditorView+Actions

private extension TextEditorView {
	func insertAtCursor(_ char: Character) {
		guard let selection, case .selection(let range) = selection.indices else {
			return
		}

		self.text.insert(char, at: range.lowerBound)

		let indexBefore = text.index(range.lowerBound, offsetBy: 1)
		self.selection = .init(insertionPoint: indexBefore)
	}
}

// MARK: - Subviews

private extension TextEditorView {
	var doneToolbarButton: some ToolbarContent {
		ToolbarItem(placement: .confirmationAction) {
			Button {
//				Haptics.generateIfEnabled(.selectionChanged)
				backingText = text
				dismiss()
			} label: {
				Label("Generic.Done", systemImage: SFSymbol.checkmark)
			}
//			.buttonStyle(.borderedProminent)
			.buttonBorderShape(.circle)
			.tint(.accentColor)
		}
	}

	#if os(iOS)
	@ContentBuilder
	var keyboardToolbarContent: some ToolbarContent {
		if #available(iOS 26.0, *) {
			ToolbarItemGroup(placement: .keyboard) {
				Button {
					insertAtCursor("\t")
				} label: {
					Label(String("⇥"), systemImage: "arrow.right.to.line")
						.accessibilityLabel("TextEditorView.InsertTab")
				}

				Spacer()

				Button {
					textFieldFocused = false
				} label: {
					Label("Generic.DismissKeyboard", systemImage: "keyboard.chevron.compact.down")
				}
			}
		} else {
			ToolbarItem(placement: .keyboard) {
				HStack {
					Button {
						insertAtCursor("\t")
					} label: {
						Label(String("⇥"), systemImage: "arrow.right.to.line")
						.accessibilityLabel("TextEditorView.InsertTab")
					}

					Spacer()

					Button {
						textFieldFocused = false
					} label: {
						Label("Generic.DismissKeyboard", systemImage: "keyboard.chevron.compact.down")
					}
				}
				.font(.footnote)
				.labelStyle(.iconOnly)
				.padding(.horizontal, -10)
			}
		}
	}
	#endif

	@ContentBuilder
	var toolbarContent: some ToolbarContent {
		doneToolbarButton

		#if os(iOS)
		keyboardToolbarContent
		#endif
	}
}

// MARK: - Previews

#Preview {
	@Previewable @State var text: String = "Hello, world!"
	TextEditorView(text: $text, navigationTitle: "Text Editor")
}
