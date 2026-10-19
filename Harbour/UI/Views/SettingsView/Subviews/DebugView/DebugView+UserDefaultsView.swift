//
//  DebugView+UserDefaultsView.swift
//  Harbour
//
//  Created by royal on 12/09/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

// MARK: - DebugView+UserDefaultsView

extension DebugView {
	struct UserDefaultsView: View {
		@State private var searchText = ""
		@State private var allValues: [String: Any] = [:]

		private var values: [String: Any] {
			if searchText.isReallyEmpty {
				return allValues
			} else {
				return allValues
					.filter {
						$0.key.localizedCaseInsensitiveContains(searchText) || String(describing: $0.value).localizedCaseInsensitiveContains(searchText)
					}
			}
		}

		var body: some View {
			let values = values

			Form {
				ForEach(values.localizedSorted(by: \.key), id: \.key) { key, value in
					LabeledContent {
						Text(String(describing: value))
//							.multilineTextAlignment(.trailing)
					} label: {
						Text(key)
					}
					.textSelection(.enabled)
					.font(.callout)
					.fontDesign(.monospaced)
					#if DEBUG
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							Haptics.generateIfEnabled(.heavy)
							Preferences.userDefaults?.removeObject(forKey: key)
							loadValues()
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
						.tint(.red)
					}
					#endif
				}
			}
			.searchable(text: $searchText)
			.overlay {
				if values.isEmpty {
					ContentUnavailableView("Generic.Empty", systemImage: SFSymbol.xmark)
				}
			}
			.navigationTitle("DebugView.UserDefaultsView.Title")
			.animation(.default, value: values.count)
			.task {
				loadValues()
			}
		}

		private func loadValues() {
			allValues = Preferences.userDefaults?.dictionaryRepresentation() ?? [:]
		}
	}
}

// MARK: - Previews

#Preview {
	DebugView.UserDefaultsView()
}
