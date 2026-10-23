//
//  CreateStackView.CreatorSection.ServiceView+Sections.swift
//  Harbour
//
//  Created by royal on 15/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

extension CreateStackView.CreatorSection.ServiceView {
	// MARK: - GeneralSection

	struct GeneralSection: View {
		@Binding var service: CreateStackView.CreatorSection.ViewModel.Service
		var isServiceNameTaken: Bool
		@FocusState.Binding var focusedField: CreateStackView.CreatorSection.ServiceView.Field?

		var body: some View {
			Group {
				NormalizedSection {
					TextField(
						String("my-service"),
						text: $service.serviceName.replacing(" ", with: "-")
					)
					.focused($focusedField, equals: .serviceName)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					.modifier(CreateStackView.CreatorSection.RequiredValueViewModifier(hasValue: !service.serviceName.isReallyEmpty))
					.submitLabel(.next)
					.onSubmit {
						focusedField = .image
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.ServiceName.Header")
				} footer: {
					if isServiceNameTaken {
						Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.ServiceName.Taken")
							.foregroundStyle(.red)
					}
				}

				NormalizedSection {
					TextField(
						String("my-image:tag"),
						text: $service.image.replacing(" ", with: "-")
					)
					.focused($focusedField, equals: .image)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					.modifier(CreateStackView.CreatorSection.RequiredValueViewModifier(hasValue: !service.image.isReallyEmpty))
					.submitLabel(.next)
					.onSubmit {
						focusedField = .containerName
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.Image.Header")
				}

				NormalizedSection {
					TextField(
						String("my-container"),
						text: $service.containerName.unwrapping(default: "")
					)
					.focused($focusedField, equals: .containerName)
					.modifier(CreateStackView.CreatorSection.TextFieldViewModifier())
					.submitLabel(.done)
					.onSubmit {
						focusedField = nil
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.ContainerName.Header")
				}

				NormalizedSection {
					Picker(selection: $service.networkMode) {
						ForEach(CreateStackView.CreatorSection.ViewModel.Service.NetworkMode.allCases) { mode in
							Label(mode.title, systemImage: mode.symbolName)
								.tag(mode as CreateStackView.CreatorSection.ViewModel.Service.NetworkMode?)
						}

						Divider()

						Text("Generic.Unspecified")
							.tag(nil as CreateStackView.CreatorSection.ViewModel.Service.NetworkMode?)
					} label: {
						Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.Options.NetworkMode")
					}

					Picker(selection: $service.restartPolicy) {
						ForEach(CreateStackView.CreatorSection.ViewModel.Service.RestartPolicy.allCases) { policy in
							Label(policy.title, systemImage: policy.symbolName)
								.tag(policy as CreateStackView.CreatorSection.ViewModel.Service.RestartPolicy?)
						}

						Divider()

						Text("Generic.Unspecified")
							.tag(nil as CreateStackView.CreatorSection.ViewModel.Service.RestartPolicy?)
					} label: {
						Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.Options.Restart")
					}
				} header: {
					Text("CreateStackView.CreatorSection.ServiceView.GeneralSection.Options.Header")
				}
			}
		}
	}

	// MARK: - KeyValueSection

	/// Section listing environment variables or labels.
	struct KeyValueSection: View {
		let entries: [KeyValueEntry]
		let header: LocalizedStringKey
		let addLabel: LocalizedStringKey
		var onAdd: () -> Void
		var onEdit: (KeyValueEntry) -> Void
		var onRemove: (KeyValueEntry) -> Void

		var body: some View {
			NormalizedSection {
				ForEach(entries) { entry in
					Button {
						onEdit(entry)
					} label: {
						LabeledContent {
							Text(entry.value)
								.multilineTextAlignment(.trailing)
						} label: {
							Text(entry.key)
						}
					}
					.fontDesign(.monospaced)
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							onRemove(entry)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button(action: onAdd) {
					Label(addLabel, systemImage: SFSymbol.plus)
				}
			} header: {
				Text(header)
			}
		}
	}

	// MARK: - VolumesSection

	struct VolumesSection: View {
		@Binding var volumes: [CreateStackView.CreatorSection.ViewModel.Service.Volume]
		var onAdd: () -> Void
		var onEdit: (CreateStackView.CreatorSection.ViewModel.Service.Volume) -> Void
		var onRemove: (CreateStackView.CreatorSection.ViewModel.Service.Volume) -> Void

		var body: some View {
			NormalizedSection {
				ForEach(volumes) { volume in
					Button {
						onEdit(volume)
					} label: {
						LabeledContent {
							Text(volume.target).multilineTextAlignment(.trailing)
						} label: {
							Text(volume.source)
						}
					}
					.fontDesign(.monospaced)
//					.contextMenu {
//						Button(role: .destructive) {
//							onRemove(volume)
//						} label: {
//							Label("Generic.Remove", systemImage: SFSymbol.remove)
//						}
//						.tint(.red)
//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							onRemove(volume)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button(action: onAdd) {
					Label("CreateStackView.CreatorSection.ServiceView.Volume.Add.Title", systemImage: SFSymbol.plus)
				}
			} header: {
				Text("CreateStackView.CreatorSection.ServiceView.VolumesSection.Header")
			}
		}
	}

	// MARK: - PortsSection

	struct PortsSection: View {
		@Binding var ports: [CreateStackView.CreatorSection.ViewModel.Service.PortEntry]
		var onAdd: () -> Void
		var onEdit: (CreateStackView.CreatorSection.ViewModel.Service.PortEntry) -> Void
		var onRemove: (CreateStackView.CreatorSection.ViewModel.Service.PortEntry) -> Void

		var body: some View {
			NormalizedSection {
				ForEach(ports) { port in
					Button {
						onEdit(port)
					} label: {
						LabeledContent {
							Text(verbatim: "\(port.hostPort):\(port.containerPort)/\(port.proto.rawValue)")
								.fontDesign(.monospaced)
								.multilineTextAlignment(.trailing)
						} label: {
							Text("CreateStackView.CreatorSection.ServiceView.PortsSection.Port \(String(port.hostPort)) \(String(port.containerPort))")
						}
					}
					.fontDesign(.monospaced)
//					.contextMenu {
//						Button(role: .destructive) {
//							onRemove(port)
//						} label: {
//							Label("Generic.Remove", systemImage: SFSymbol.remove)
//						}
//						.tint(.red)
//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							onRemove(port)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button(action: onAdd) {
					Label("CreateStackView.CreatorSection.ServiceView.PortEntry.Add.Title", systemImage: SFSymbol.plus)
				}
			} header: {
				Text("CreateStackView.CreatorSection.ServiceView.PortsSection.Header")
			}
		}
	}

	// MARK: - NetworksSection

	struct NetworksSection: View {
		@Binding var selectedNetworkIDs: Set<CreateStackView.CreatorSection.ViewModel.Network.ID>
		var availableNetworks: [CreateStackView.CreatorSection.ViewModel.Network]
		var onAdd: () -> Void
		var onEdit: (CreateStackView.CreatorSection.ViewModel.Network) -> Void
		var onRemove: (CreateStackView.CreatorSection.ViewModel.Network) -> Void

		var body: some View {
			NormalizedSection {
				ForEach(availableNetworks) { network in
					let isEnabled = selectedNetworkIDs.contains(network.id)

					Button {
						onEdit(network)
					} label: {
						Toggle(
							isOn: .init(
								get: { isEnabled },
								set: { include in
									if include {
										selectedNetworkIDs.insert(network.id)
									} else {
										selectedNetworkIDs.remove(network.id)
									}
								}
							)
						) {
							Text(network.name)
								.fontDesign(.monospaced)
						}
					}
//					.contextMenu {
//						Button {
//							onEdit(network)
//						} label: {
//							Label("Generic.Edit", systemImage: SFSymbol.edit)
//						}
//						Button(role: .destructive) {
//							onRemove(network)
//						} label: {
//							Label("Generic.Remove", systemImage: SFSymbol.remove)
//						}
//						.tint(.red)
//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							onRemove(network)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button(action: onAdd) {
					Label("CreateStackView.CreatorSection.ServiceView.Network.Add.Title", systemImage: SFSymbol.plus)
				}
			} header: {
				Text("CreateStackView.CreatorSection.ServiceView.NetworksSection.Header")
			}
		}
	}
}

// MARK: - CreateStackView.CreatorSection.ViewModel.Service.NetworkMode+title

extension CreateStackView.CreatorSection.ViewModel.Service.NetworkMode {
	var title: LocalizedStringKey {
		switch self {
		case .bridge:
			"CreateStackView.CreatorSection.ServiceView.NetworkMode.Bridge"
		case .host:
			"CreateStackView.CreatorSection.ServiceView.NetworkMode.Host"
		case .none:
			"CreateStackView.CreatorSection.ServiceView.NetworkMode.None"
		}
	}

	var symbolName: String {
		switch self {
		case .bridge:
			"point.3.connected.trianglepath.dotted"
		case .host:
			"network"
		case .none:
			SFSymbol.none
		}
	}
}

// MARK: - CreateStackView.CreatorSection.ViewModel.Service.RestartPolicy+title

extension CreateStackView.CreatorSection.ViewModel.Service.RestartPolicy {
	var title: LocalizedStringKey {
		switch self {
		case .always:
			"CreateStackView.CreatorSection.ServiceView.RestartPolicy.Always"
		case .onFailure:
			"CreateStackView.CreatorSection.ServiceView.RestartPolicy.OnFailure"
		case .unlessStopped:
			"CreateStackView.CreatorSection.ServiceView.RestartPolicy.UnlessStopped"
		case .no:
			"CreateStackView.CreatorSection.ServiceView.RestartPolicy.No"
		}
	}

	var symbolName: String {
		switch self {
		case .always:
			"arrow.trianglehead.2.clockwise.rotate.90"
		case .onFailure:
			"exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
		case .unlessStopped:
			"clock.arrow.trianglehead.2.counterclockwise.rotate.90"
		case .no:
			SFSymbol.none
		}
	}
}
