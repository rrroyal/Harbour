//
//  CreateStackView.CreatorSection+ViewModifiers.swift
//  Harbour
//
//  Created by royal on 15/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

extension CreateStackView.CreatorSection {
	struct StyledSheetViewModifier: ViewModifier {
		let presentationDetents: Set<PresentationDetent>

		init(
			presentationDetents: Set<PresentationDetent> = [.medium, .large]
		) {
			self.presentationDetents = presentationDetents
		}

		func body(content: Content) -> some View {
			content
				.presentationDetents(presentationDetents)
				.presentationSizing(.fitted)
				.presentationDragIndicator(.hidden)
//				.presentationContentInteraction(.scrolls)
		}
	}
}

extension CreateStackView.CreatorSection {
	struct TextFieldViewModifier: ViewModifier {
		func body(content: Content) -> some View {
			content
				.autocorrectionDisabled()
				#if os(iOS)
				.textInputAutocapitalization(.never)
				#endif
				.fontDesign(.monospaced)
				.labelsHidden()
		}
	}
}

extension CreateStackView.CreatorSection {
	struct RequiredValueViewModifier: ViewModifier {
		let hasValue: Bool

		func body(content: Content) -> some View {
			content
				.overlay(alignment: .trailing) {
					ZStack {
						if !hasValue {
							Text(verbatim: "*")
								.font(.title3)
								.fontWeight(.semibold)
								.fontDesign(.monospaced)
								.foregroundStyle(.tertiary)
								.accessibilityHidden(true)
//								.transition(.opacity)
						}
					}
//					.opacity(hasValue ? 0 : 1)
					.allowsHitTesting(false)
//					.animation(.default, value: hasValue)
				}
				.accessibilityValue(Text("CreateStackView.CreatorSection.RequiredField"), isEnabled: !hasValue)
		}
	}
}
