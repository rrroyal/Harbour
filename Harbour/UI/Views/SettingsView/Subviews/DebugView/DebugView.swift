//
//  DebugView.swift
//  Harbour
//
//  Created by royal on 02/10/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import CommonOSLog
import CoreSpotlight
import KeychainKit
import OSLog
import PortainerKit
import SwiftData
import SwiftUI
import WidgetKit

// MARK: - DebugView

struct DebugView: View {
	nonisolated private static let logger = Logger(.debug)

	var body: some View {
		List {
			PortainerInfoSection()
			BackgroundSection()
			PersistenceSection()
			ActionQueueSection()
			#if DEBUG
			WidgetsSection()
			#endif
			OtherSection()
		}
		#if os(iOS)
		.listStyle(.insetGrouped)
		#elseif os(macOS)
		.listStyle(.inset)
		#endif
		.navigationTitle("DebugView.Title")
	}
}

private extension DebugView {
	struct ActionQueueSection: View {
		@Environment(AppState.self) private var appState

		var body: some View {
			Section("DebugView.ActionQueueSection.Title") {
				NavigationLink {
					ActionQueueView()
				} label: {
					LabeledContent("DebugView.ActionQueueSection.Open") {
						Text(appState.actionQueueSnapshots.count, format: .number)
					}
				}

				#if DEBUG
				Button("DebugView.ActionQueueSection.MockRequest.Submit") {
					Task {
						await appState.actionQueue.submitDebugRequest()
					}
				}
				#endif
			}
		}
	}
}

// MARK: - DebugView+PortainerInfoSection

private extension DebugView {
	struct PortainerInfoSection: View {
		@Environment(PortainerStore.self) private var portainerStore
		@State private var portainerSystemStatus: SystemStatus?
		@State private var portainerSystemVersion: SystemVersion?

		var body: some View {
			Section("DebugView.PortainerInfoSection.Title") {
				if let portainerSystemStatus {
					Group {
						LabeledContent(
							"DebugView.PortainerInfoSection.Status.Version",
							value: portainerSystemStatus.version
						)
						if let instanceID = portainerSystemStatus.instanceID, !instanceID.isEmpty {
							LabeledContent(
								"DebugView.PortainerInfoSection.Status.InstanceID",
								value: instanceID
							)
						}
					}
					.transition(.opacity)
				}

				if let portainerSystemVersion {
					Group {
						if let latestVersion = portainerSystemVersion.latestVersion, !latestVersion.isEmpty {
							LabeledContent(
								"DebugView.PortainerInfoSection.Version.LatestVersion",
								value: latestVersion
							)
						}

						LabeledContent(
							"DebugView.PortainerInfoSection.Version.ServerEdition",
							value: portainerSystemVersion.serverEdition
						)

						if let serverVersion = portainerSystemVersion.serverVersion, !serverVersion.isEmpty {
							LabeledContent(
								"DebugView.PortainerInfoSection.Version.ServerVersion",
								value: serverVersion
							)
						}

						if let build = portainerSystemVersion.build {
							LabeledContent("DebugView.PortainerInfoSection.Version.Build.BuildNumber") {
								Text(build.buildNumber)
									.fontDesign(.monospaced)
									.textSelection(.enabled)
							}
						}

						if portainerSystemVersion.updateAvailable == true {
							Group {
								if let url = URL(string: "https://docs.portainer.io/start/upgrade") {
									Link(destination: url) {
										Label("DebugView.PortainerInfoSection.Version.UpdateAvailable", systemImage: SFSymbol.external)
									}
								} else {
									Text("DebugView.PortainerInfoSection.Version.UpdateAvailable")
								}
							}
						}
					}
					.transition(.opacity)
				}
			}
			.animation(.default, value: portainerSystemStatus)
			.animation(.default, value: portainerSystemVersion)
			.task {
				async let _systemStatus = try? portainerStore.fetchSystemStatus()
				async let _systemVersion = try? portainerStore.fetchSystemVersion()

				let (systemStatus, systemVersion) = await (_systemStatus, _systemVersion)

				await MainActor.run {
					withAnimation {
						self.portainerSystemStatus = systemStatus
						self.portainerSystemVersion = systemVersion
					}
				}
			}
		}
	}
}

// MARK: - DebugView+BackgroundSection

private extension DebugView {
	struct BackgroundSection: View {
		@Environment(AppState.self) private var appState
		@EnvironmentObject private var preferences: Preferences

		private var lastBackgroundRefreshDateString: String? {
			if let lastBackgroundRefreshDate = preferences.lastBackgroundRefreshDate {
				return Date(timeIntervalSince1970: lastBackgroundRefreshDate).formatted(.dateTime)
			}
			return nil
		}

		var body: some View {
			Section("DebugView.BackgroundSection.Title") {
				LabeledContent(
					"DebugView.BackgroundSection.LastBackgroundRefresh",
					value: lastBackgroundRefreshDateString ?? String(localized: "DebugView.BackgroundSection.LastBackgroundRefresh.Never")
				)

				Button("DebugView.BackgroundSection.SimulateBackgroundRefresh") {
					DebugView.logger.notice("Simulating background refresh...")
					Haptics.generateIfEnabled(.buttonPress)

					Task { [appState] in
						await BackgroundHelper.handleBackgroundRefresh(appState: appState)
					}
				}
			}
		}
	}
}

// MARK: - DebugView+PersistenceSection

private extension DebugView {
	struct PersistenceSection: View {
		#if DEBUG
		@Environment(PortainerStore.self) private var portainerStore
		@Environment(\.errorHandler) private var errorHandler
		@State private var isResetKeychainConfirmationPresented = false
		#endif

		var body: some View {
			Section("DebugView.PersistenceSection.Title") {
				NavigationLink {
					UserDefaultsView()
				} label: {
					Text("DebugView.PersistenceSection.UserDefaults")
				}

				#if DEBUG
				#if os(iOS)
				Button("DebugView.PersistenceSection.DeleteUserActivities", role: .destructive) {
					DebugView.logger.warning("Deleting saved user activities...")
					Haptics.generateIfEnabled(.heavy)
					UIApplication.shared.shortcutItems = nil
					NSUserActivity.deleteAllSavedUserActivities {
						DebugView.logger.notice("Deleted user activities!")
					}
				}
				.tint(.red)
				#endif

				Button("DebugView.PersistenceSection.ResetKeychain", role: .destructive) {
					Haptics.generateIfEnabled(.warning)
					isResetKeychainConfirmationPresented = true
				}
				.tint(.red)
				.confirmationDialog(
					"DebugView.PersistenceSection.ResetKeychain.Title",
					isPresented: $isResetKeychainConfirmationPresented,
					titleVisibility: .visible
				) {
					Button("DebugView.PersistenceSection.ResetKeychain.Confirm", role: .destructive) {
						DebugView.logger.warning("Resetting Keychain...")
						Haptics.generateIfEnabled(.heavy)
						do {
							let urls = try Keychain.shared.getSavedURLs()
							for url in urls {
								try Keychain.shared.removeContent(for: url)
							}
							DebugView.logger.notice("Keychain has been reset!")
						} catch {
							errorHandler(error)
						}
					}
					.tint(.red)

					Button("Generic.Cancel", role: .cancel) { }
				} message: {
					Text("DebugView.PersistenceSection.ResetKeychain.Message")
				}

				Button("DebugView.PersistenceSection.ResetSpotlight", role: .destructive) {
					DebugView.logger.warning("Resetting Spotlight...")
					Haptics.generateIfEnabled(.heavy)
					CSSearchableIndex.default().deleteAllSearchableItems { error in
						if let error {
							DebugView.logger.error("Failed to reset Spotlight: \(error.localizedDescription, privacy: .public)")
							return
						}
						DebugView.logger.notice("Spotlight has been reset!")
					}
				}
				.tint(.red)

				Button("DebugView.PersistenceSection.ResetSwiftData", role: .destructive) {
					DebugView.logger.warning("Resetting SwiftData...")
					Haptics.generateIfEnabled(.heavy)

					guard let modelContext = portainerStore.modelActor?.modelContext else {
						DebugView.logger.error("Failed to reset SwiftData: no model container")
						return
					}
					modelContext.container.deleteAllData()
					DebugView.logger.notice("SwiftData has been reset!")
				}
				.tint(.red)
				#endif
			}
		}
	}
}

// MARK: - DebugView+WidgetsSection

#if DEBUG
private extension DebugView {
	struct WidgetsSection: View {
		var body: some View {
			Section("DebugView.WidgetsSection.Title") {
				Button("DebugView.WidgetsSection.RefreshTimelines") {
					DebugView.logger.notice("Refreshing WidgetKit timelines...")
					Haptics.generateIfEnabled(.buttonPress)
					WidgetCenter.shared.reloadAllTimelines()
				}
			}
		}
	}
}
#endif

// MARK: - DebugView+OtherSection

private extension DebugView {
	struct OtherSection: View {
		var body: some View {
			Section {
				NavigationLink("DebugView.OtherSection.Logs") {
					DebugView.LogsView()
				}
			}
		}
	}
}

// MARK: - Previews

#Preview {
	DebugView()
}
