//
//  SettingsView+ConnectionSection.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonFoundation
import CommonHaptics
import KeychainKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - SettingsView+ConnectionSection

extension SettingsView {
	struct ConnectionSection: View {
		var body: some View {
			NormalizedSection {
				ConnectionMenu()
					.id(SettingsView.ViewID.connectionMenu)
			} header: {
				Text("SettingsView.Connection.Title")
			}
		}
	}
}

// MARK: - SettingsView.ConnectionSection+Components

private extension SettingsView.ConnectionSection {
	struct ConnectionMenu: View {
		@Environment(\.errorHandler) private var errorHandler
		@Environment(SettingsView.ViewModel.self) var viewModel

		private var serverURLLabel: String? {
			guard let url = viewModel.activeURL else { return nil }
			return formattedURL(url)
		}

		var body: some View {
			@Bindable var viewModel = viewModel
			let urls = viewModel.serverURLs.localizedSorted(by: \.absoluteString)

			Menu {
				ForEach(urls, id: \.absoluteString) { url in
					URLMenu(url: url)
						.environment(viewModel)
				}

				Divider()

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					viewModel.isSetupSheetPresented = true
				} label: {
					Label("Generic.Add", systemImage: SFSymbol.plus)
				}
			} label: {
				HStack {
//					SettingsView.OptionIcon(symbolName: "tag", color: .accentColor)
					Text(serverURLLabel ?? String(localized: "SettingsView.Connection.ConnectionMenu.NoServerSelectedPlaceholder"))
						.font(SettingsView.labelFontHeadline)
						#if os(macOS)
						.fontWeight(.regular)
						#endif
						.foregroundStyle(viewModel.activeURL != nil ? .primary : .secondary)
						.lineLimit(1)
						.animation(.default, value: viewModel.activeURL)

					#if os(iOS)
					Spacer()

					Image(systemName: SFSymbol.chevronDown)
						.fontWeight(.medium)
						.accessibilityHidden(true)
//						.foregroundStyle(.secondary)
					#endif
				}
			}
			.labelStyle(.titleAndIcon)
			.confirmationDialog(
				"SettingsView.Connection.RemoveEndpointAlert.Title",
				isPresented: $viewModel.isRemoveEndpointAlertPresented,
				titleVisibility: .visible,
				presenting: viewModel.endpointToRemove
			) { url in
				Button("SettingsView.Connection.RemoveEndpointAlert.Remove", role: .destructive) {
					Haptics.generateIfEnabled(.heavy)
					do {
						try viewModel.removeServer(url)
					} catch {
						errorHandler(error)
					}
					viewModel.endpointToRemove = nil
				}
				.tint(.red)

				Button("Generic.Cancel", role: .cancel) { }
			} message: { url in
				Text("SettingsView.Connection.RemoveEndpointAlert.Message URL:\(formattedURL(url))")
			}
			.animation(.default, value: viewModel.activeURL)
		}
	}

	struct URLMenu: View {
		@Environment(SettingsView.ViewModel.self) private var viewModel
		@Environment(\.errorHandler) private var errorHandler
		@Environment(\.presentIndicator) private var presentIndicator
		var url: URL

		private var isActive: Bool {
			viewModel.activeURL == url
		}

		var body: some View {
			Menu {
				Button {
					Haptics.generateIfEnabled(.light)
					Task {
						do {
							try await viewModel.switchPortainerServer(to: url)
						} catch {
							errorHandler(error)
						}
					}
				} label: {
					Label(
						isActive ? "SettingsView.Connection.ConnectionMenu.Server.InUse" : "SettingsView.Connection.ConnectionMenu.Server.Use",
						systemImage: SFSymbol.checkmark
					)
					.symbolVariant(isActive ? .circle.fill : .circle)
				}
				.disabled(isActive)

				Divider()

				Button(action: copyToken) {
					Label("SettingsView.Connection.ConnectionMenu.Server.CopyToken", systemImage: SFSymbol.copy)
				}

				Button(role: .destructive) {
					Haptics.generateIfEnabled(.warning)
					viewModel.endpointToRemove = url
					viewModel.isRemoveEndpointAlertPresented = true
				} label: {
					Label("Generic.Remove", systemImage: SFSymbol.remove)
				}
				.tint(.red)
			} label: {
				Label(formattedURL(url), systemImage: SFSymbol.checkmark)
					.labelStyle(.iconOptional(showIcon: viewModel.activeURL == url))
			}
		}

		/// Reads the token only when it's requested, and keeps it off Universal Clipboard.
		private func copyToken() {
			do {
				let token = try Keychain.shared.getString(for: url)
				Haptics.generateIfEnabled(.selectionChanged)
				#if os(macOS)
				NSPasteboard.general.clearContents()
				NSPasteboard.general.setString(token, forType: .string)
				#else
				UIPasteboard.general.setItems(
					[[UTType.utf8PlainText.identifier: token]],
					options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(120)]
				)
				#endif
				presentIndicator(.copied(nil))
			} catch {
				errorHandler(error)
			}
		}
	}
}

// MARK: - SettingsView.ConnectionSection+Actions

private extension SettingsView.ConnectionSection {
	static func formattedURL(_ url: URL) -> String {
		if let scheme = url.scheme {
			return url.absoluteString.replacing("\(scheme)://", with: "")
		}
		return url.absoluteString
	}
}

// MARK: - Previews

/*
#Preview {
	SettingsView.ConnectionSection()
}
*/
