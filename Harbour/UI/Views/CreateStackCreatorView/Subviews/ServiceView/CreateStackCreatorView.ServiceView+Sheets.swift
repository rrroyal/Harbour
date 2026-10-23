//
//  CreateStackCreatorView.ServiceView+Sheets.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import SwiftUI

extension CreateStackCreatorView.ServiceView {
	enum Sheet: Identifiable {
		case editEnvironment(KeyValueEntry?)
		case editLabel(KeyValueEntry?)
		case editVolume(CreateStackCreatorView.ViewModel.Service.Volume?)
		case editPort(CreateStackCreatorView.ViewModel.Service.PortEntry?)
		case editNetwork(CreateStackCreatorView.ViewModel.Network?)

		var id: String {
			switch self {
			case .editEnvironment(let e): "env-\(e?.id ?? 0)"
			case .editLabel(let e): "label-\(e?.id ?? 0)"
			case .editVolume(let v): "vol-\(v?.id ?? "new")"
			case .editPort(let p): "port-\(p?.id ?? "new")"
			case .editNetwork(let n): "network-\(n?.id ?? "new")"
			}
		}
	}
}

// MARK: - EditEnvironmentSheetContentView

extension CreateStackCreatorView.ServiceView {
	struct EditEnvironmentSheetContentView: View {
		var entry: KeyValueEntry?
		@Binding var environment: [KeyValueEntry]
		var suggestions: KeyValueEditView.Suggestions

		var body: some View {
			NavigationStack {
				KeyValueEditView(
					entry: entry,
					suggestions: suggestions,
					validateKey: { key in
						environment.contains { $0 != entry && $0.key == key } ? "KeyValueEditView.Key.Taken" : nil
					}
				) { newEntry in
					if let entry, let index = environment.firstIndex(of: entry) {
						environment[index] = newEntry
					} else {
						environment.append(newEntry)
					}
				} removeAction: {
					if let entry {
						environment.removeAll { $0 == entry }
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(entry != nil ? "CreateStackView.EditEnvironmentValue" : "CreateStackView.AddEnvironmentValue")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditLabelSheetContentView

extension CreateStackCreatorView.ServiceView {
	struct EditLabelSheetContentView: View {
		var entry: KeyValueEntry?
		@Binding var labels: [KeyValueEntry]

		var body: some View {
			NavigationStack {
				KeyValueEditView(
					entry: entry,
					validateKey: { key in
						labels.contains { $0 != entry && $0.key == key } ? "KeyValueEditView.Key.Taken" : nil
					}
				) { newEntry in
					if let entry, let index = labels.firstIndex(of: entry) {
						labels[index] = newEntry
					} else {
						labels.append(newEntry)
					}
				} removeAction: {
					if let entry {
						labels.removeAll { $0 == entry }
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(entry != nil ? "CreateStackCreatorView.ServiceView.Labels.Edit.Title" : "CreateStackCreatorView.ServiceView.Labels.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditVolumeSheetContentView

extension CreateStackCreatorView.ServiceView {
	struct EditVolumeSheetContentView: View {
		typealias Volume = CreateStackCreatorView.ViewModel.Service.Volume

		var volume: Volume?
		@Binding var volumes: [Volume]

		var body: some View {
			NavigationStack {
				CreateStackCreatorView.ServiceView.VolumeView(entry: volume) { newVolume in
					if let volume, let index = volumes.firstIndex(of: volume) {
						volumes[index] = newVolume
					} else {
						volumes.append(newVolume)
					}
				} removeAction: {
					if let volume {
						volumes.removeAll { $0 == volume }
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(volume != nil ? "CreateStackCreatorView.ServiceView.Volume.Edit.Title" : "CreateStackCreatorView.ServiceView.Volume.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditPortSheetContentView

extension CreateStackCreatorView.ServiceView {
	struct EditPortSheetContentView: View {
		typealias PortEntry = CreateStackCreatorView.ViewModel.Service.PortEntry

		var port: PortEntry?
		@Binding var ports: [PortEntry]

		var body: some View {
			NavigationStack {
				CreateStackCreatorView.ServiceView.PortEntryView(entry: port) { newPort in
					if let port, let index = ports.firstIndex(of: port) {
						ports[index] = newPort
					} else {
						ports.append(newPort)
					}
				} removeAction: {
					if let port {
						ports.removeAll { $0 == port }
					}
				}
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(port != nil ? "CreateStackCreatorView.ServiceView.PortEntry.Edit.Title" : "CreateStackCreatorView.ServiceView.PortEntry.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditNetworkSheetContentView

extension CreateStackCreatorView.ServiceView {
	struct EditNetworkSheetContentView: View {
		typealias Network = CreateStackCreatorView.ViewModel.Network

		var network: Network?
		@Binding var networks: [Network]
		let onDidSave: ((Network) -> Void)?

		var body: some View {
			NavigationStack {
				CreateStackCreatorView.NetworkView(
					network: network,
					onDidSave: { newNetwork in
						if !networks.contains(newNetwork) {
							networks.append(newNetwork)
						}
						onDidSave?(newNetwork)
					}
				)
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(network != nil ? "CreateStackCreatorView.ServiceView.Network.Edit.Title" : "CreateStackCreatorView.ServiceView.Network.Add.Title")
				.addingCloseButton()
			}
		}
	}
}
