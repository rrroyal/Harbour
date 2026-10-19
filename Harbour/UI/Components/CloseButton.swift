//
//  CloseButton.swift
//  Harbour
//
//  Created by royal on 16/09/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

struct CloseButton: View {
	@Environment(\.dismiss) private var _dismiss
	var style: Style
	var dismissAction: (() -> Void)?

	init(style: Style = .platformDefault, dismissAction: (() -> Void)? = nil) {
		self.style = style
		self.dismissAction = dismissAction
	}

	var body: some View {
		Group {
			if #available(iOS 26.0, macOS 26.0, *) {
				Button(role: .close) {
					dismissAction?() ?? _dismiss()
				}
			} else {
				Button {
					dismissAction?() ?? _dismiss()
				} label: {
					switch style {
					case .text:
						Text("Generic.Close")
					case .circleButton:
						Image(systemName: SFSymbol.xmark)
							.font(.caption)
							.fontWeight(.bold)
							.foregroundStyle(.secondary)
							.imageScale(.medium)
							.padding(6)
							.background(.quinary, in: Circle())
							.accessibilityLabel(Text("Generic.Close"))
							.accessibilityRemoveTraits(.isImage)
							.tint(.primary)
					}
				}
				.accessibilityLabel(Text("Generic.Close"))
				.accessibilityAddTraits(.isButton)
			}
		}
		.keyboardShortcut(.cancelAction)
	}
}

// MARK: - CloseButton+Style

extension CloseButton {
	enum Style {
		case text
		case circleButton

		static var platformDefault: Self {
			#if os(iOS)
			.circleButton
			#else
			.text
			#endif
		}
	}
}

// MARK: - Previews

#Preview {
	CloseButton(style: .circleButton)
		.padding(4)
		.background(Color.groupedBackground)
}

#Preview {
	CloseButton(style: .text)
		.padding(4)
		.background(Color.groupedBackground)
}
