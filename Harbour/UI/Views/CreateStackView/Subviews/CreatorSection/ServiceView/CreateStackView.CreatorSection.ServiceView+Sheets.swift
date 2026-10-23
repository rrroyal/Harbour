//
//  CreateStackView.CreatorSection.ServiceView+Sheets.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import SwiftUI

extension CreateStackView.CreatorSection.ServiceView {
	enum Sheet: Identifiable {
		case editEnvironment(KeyValueEntry?)
		case editLabel(KeyValueEntry?)
		case editVolume(CreateStackView.CreatorSection.ViewModel.Service.Volume?)
		case editPort(CreateStackView.CreatorSection.ViewModel.Service.PortEntry?)
		case editNetwork(CreateStackView.CreatorSection.ViewModel.Network?)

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

extension CreateStackView.CreatorSection.ServiceView {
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

extension CreateStackView.CreatorSection.ServiceView {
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
				.navigationTitle(entry != nil ? "CreateStackView.CreatorSection.ServiceView.Labels.Edit.Title" : "CreateStackView.CreatorSection.ServiceView.Labels.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditVolumeSheetContentView

extension CreateStackView.CreatorSection.ServiceView {
	struct EditVolumeSheetContentView: View {
		typealias Volume = CreateStackView.CreatorSection.ViewModel.Service.Volume

		var volume: Volume?
		@Binding var volumes: [Volume]

		var body: some View {
			NavigationStack {
				CreateStackView.CreatorSection.ServiceView.VolumeView(entry: volume) { newVolume in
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
				.navigationTitle(volume != nil ? "CreateStackView.CreatorSection.ServiceView.Volume.Edit.Title" : "CreateStackView.CreatorSection.ServiceView.Volume.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditPortSheetContentView

extension CreateStackView.CreatorSection.ServiceView {
	struct EditPortSheetContentView: View {
		typealias PortEntry = CreateStackView.CreatorSection.ViewModel.Service.PortEntry

		var port: PortEntry?
		@Binding var ports: [PortEntry]

		var body: some View {
			NavigationStack {
				CreateStackView.CreatorSection.ServiceView.PortEntryView(entry: port) { newPort in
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
				.navigationTitle(port != nil ? "CreateStackView.CreatorSection.ServiceView.PortEntry.Edit.Title" : "CreateStackView.CreatorSection.ServiceView.PortEntry.Add.Title")
				.addingCloseButton()
			}
		}
	}
}

// MARK: - EditNetworkSheetContentView

extension CreateStackView.CreatorSection.ServiceView {
	struct EditNetworkSheetContentView: View {
		typealias Network = CreateStackView.CreatorSection.ViewModel.Network

		var network: Network?
		let onDidSave: ((Network) -> Void)?

		var body: some View {
			NavigationStack {
				CreateStackView.CreatorSection.NetworkView(network: network, onDidSave: onDidSave)
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.navigationTitle(network != nil ? "CreateStackView.CreatorSection.ServiceView.Network.Edit.Title" : "CreateStackView.CreatorSection.ServiceView.Network.Add.Title")
				.addingCloseButton()
			}
		}
	}
}
