//
//  EnvironmentSection.swift
//  Harbour
//
//  Created by royal on 24/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

// MARK: - EnvironmentSection

extension CreateStackView {
	struct EnvironmentSection: View {
		@Binding var stackEnvironment: [KeyValueEntry]
		@Binding var environmentEditorMode: AddOrEdit<KeyValueEntry>?

		var body: some View {
			let environmentSorted = stackEnvironment.sorted()

			NormalizedSection {
				ForEach(environmentSorted) { entry in
					Button {
						environmentEditorMode = .edit(entry)
					} label: {
						LabeledContent {
							Text(entry.value)
								.multilineTextAlignment(.trailing)
						} label: {
							Text(entry.key)
						}
						.fullWidth(alignment: .leading)
					}
					.fontDesign(.monospaced)
//					.contextMenu {
//						Button(role: .destructive) {
//							Haptics.generateIfEnabled(.light)
//							viewModel.stackEnvironment.removeAll { $0 == entry }
//						} label: {
//							Label("Generic.Remove", systemImage: SFSymbol.remove)
//						}
//						.labelStyle(.titleAndIcon)
//						.tint(.red)
//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							Haptics.generateIfEnabled(.light)
							stackEnvironment.removeAll { $0 == entry }
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					environmentEditorMode = .add
				} label: {
					Label("CreateStackView.AddEnvironmentValue", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
			} header: {
				Text("CreateStackView.EnvironmentSection.Header")
			} footer: {
				let randomKey = stackEnvironment.randomElement()?.key
				let loc: LocalizedStringResource = if let randomKey {
					"CreateStackView.EnvironmentSection.FooterWithKey \(randomKey)"
				} else {
					"CreateStackView.EnvironmentSection.Footer"
				}
				Text(loc)
					.contentTransition(.opacity)
					.animation(.default, value: randomKey)
			}
			.animation(.default, value: environmentSorted)
		}
	}
}
