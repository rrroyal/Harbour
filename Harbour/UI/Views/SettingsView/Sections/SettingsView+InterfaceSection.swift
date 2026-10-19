//
//  SettingsView+InterfaceSection.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI
import TipKit

extension SettingsView {
	struct InterfaceSection: View {
		@EnvironmentObject private var preferences: Preferences

		var body: some View {
			#if os(iOS) || targetEnvironment(macCatalyst)
			NormalizedSection {
				// Enable Haptics
				#if os(iOS) && !targetEnvironment(macCatalyst)
				ToggleOption(
					"SettingsView.Interface.EnableHaptics.Title",
					description: "SettingsView.Interface.EnableHaptics.Description",
					iconSymbolName: "waveform",
					isOn: $preferences.enableHaptics
				)
//				.symbolVariant(preferences.enableHaptics ? .none : .slash)
				.id(SettingsView.ViewID.interfaceHaptics)
				#endif

				// App Icon
				#if os(iOS) && !targetEnvironment(macCatalyst)
				Group {
					AppIconMenu()
						.id(SettingsView.ViewID.interfaceAppIcon)
				}
				#endif
			} header: {
				Text("SettingsView.Interface.Title")
			}
			#endif
		}
	}
}

// MARK: - SettingsView.InterfaceSection+AppIconMenu

#if os(iOS)
private extension SettingsView.InterfaceSection {
	struct AppIconMenu: View {
		@Environment(\.errorHandler) private var errorHandler
		@State private var currentIcon: AppIcon = .current

		private let tip = SettingsView.AppIconTip()

		var body: some View {
			Picker(selection: $currentIcon) {
				ForEach(AppIcon.allCases) { icon in
					Text(icon.name)
						.tag(icon)
				}
			} label: {
				HStack {
					SettingsView.OptionIcon(symbolName: "app.badge")

					Text("SettingsView.Interface.AppIcon.Title")
						.font(SettingsView.labelFontHeadline)
				}
			}
			.pickerStyle(.menu)
			.frame(minHeight: SettingsView.minimumCellHeight)
			.popoverTip(tip, arrowEdge: .bottom)
			.tipViewStyle(NoCloseButtonTipViewStyle())
			.onChange(of: currentIcon) { oldIcon, newIcon in
				// Reverting after a failure changes the selection back to the current icon, which needs no update.
				guard newIcon != AppIcon.current else { return }
				Task {
					do {
						try await AppIcon.setIcon(newIcon)
					} catch {
						currentIcon = oldIcon
						errorHandler(error)
					}
				}
			}
			.onDisappear {
				SettingsView.AppIconTip.shouldShow = false
			}
		}
	}
}
#endif

// MARK: - SettingsView+AppIconTip

extension SettingsView {
	struct AppIconTip: Tip {
		let id = "appicon"

		let title = Text("SettingsView.AppIconTip.Title")
//		let image: Image? = Image(systemName: "app.badge")

		@Parameter(.transient)
		static var shouldShow: Bool = false

		var rules: [Rule] {
			#Rule(Self.$shouldShow) { $0 }
		}

		var options: [any TipOption] {
			IgnoresDisplayFrequency(true)
		}
	}
}

// MARK: - Previews

/*
#Preview {
	SettingsView.InterfaceSection()
}
*/
