//
//  CreateStackView+CreatorSection.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI

// MARK: - CreateStackView+CreatorSection

extension CreateStackView {
	/// Sections of ``CreateStackView`` for building the stack with the creator.
	struct CreatorSection: View {
		@Environment(CreateStackView.CreatorSection.ViewModel.self) private var viewModel

		var body: some View {
			if viewModel.isStackFileLoaded {
				ServicesSection()
				EnvironmentSection()
				NetworksSection()
			}
		}
	}
}

// MARK: - CreateStackView.CreatorSection+PresentationsViewModifier

extension CreateStackView.CreatorSection {
	/// Sheets and alerts presented by the creator's sections.
	struct PresentationsViewModifier: ViewModifier {
		@Environment(\.dismiss) private var dismiss
		@Bindable var viewModel: ViewModel
		/// Submits the stack again, after confirming that its comments and anchors will be removed.
		let submitAction: (_ pullImage: Bool) -> Void
		/// Switches to editing the stack file manually.
		let editStackFileAction: () -> Void

		/// Whether the stack file was fetched, but couldn't be parsed.
		private var isStackFileInvalid: Bool {
			viewModel.fetchStackFileError is ComposeDocument.Error
		}

		func body(content: Content) -> some View {
			content
				.sheet(item: $viewModel.serviceEditorMode) { mode in
					NavigationStack {
						ServiceView(service: mode.unwrapped)
							.addingCloseButton()
					}
					.modifier(StyledSheetViewModifier(presentationDetents: [.large]))
					.environment(viewModel)
				}
				.sheet(item: $viewModel.networkEditorMode) { mode in
					ServiceView.EditNetworkSheetContentView(
						network: mode.unwrapped,
						onDidSave: nil
					)
					.modifier(StyledSheetViewModifier())
				}
				.sheet(item: $viewModel.environmentEditorMode) { mode in
					ServiceView.EditEnvironmentSheetContentView(
						entry: mode.unwrapped,
						environment: $viewModel.stackEnvironment,
						suggestions: .init()
					)
					.modifier(StyledSheetViewModifier())
				}
				.alert(
					isStackFileInvalid ? "CreateStackView.CreatorSection.Alert.ReadStackFileFailed" : "CreateStackView.CreatorSection.Alert.LoadStackFileFailed",
					isPresented: .init(
						get: { viewModel.fetchStackFileError != nil },
						set: { if !$0 { viewModel.fetchStackFileError = nil } }
					),
					presenting: viewModel.fetchStackFileError
				) { _ in
					// Fetching the stack file again won't fix an invalid one
					if !isStackFileInvalid {
						Button("Generic.TryAgain") {
							viewModel.fetchStackFile()
						}
						.keyboardShortcut(.defaultAction)
					}

					Button("CreateStackView.CreatorSection.EditStackFile", action: editStackFileAction)
						.keyboardShortcut(isStackFileInvalid ? .defaultAction : nil)

					Button("Generic.Cancel", role: .cancel) {
						// The stack can't be edited without its stack file
						dismiss()
					}
				} message: { error in
					Text(error.localizedDescription)
				}
				.alert(
					"CreateStackView.CreatorSection.Alert.FormattingLoss.Title",
					isPresented: .init(
						get: { viewModel.formattingLossConfirmationPullImage != nil },
						set: { if !$0 { viewModel.formattingLossConfirmationPullImage = nil } }
					),
					presenting: viewModel.formattingLossConfirmationPullImage
				) { pullImage in
					Button("CreateStackView.CreatorSection.Alert.FormattingLoss.SaveAnyway") {
						viewModel.isFormattingLossConfirmed = true
						submitAction(pullImage)
					}

					Button("CreateStackView.CreatorSection.EditStackFile", action: editStackFileAction)

					Button("Generic.Cancel", role: .cancel) { }
				} message: { _ in
					Text("CreateStackView.CreatorSection.Alert.FormattingLoss.Message")
				}
				.overlay {
					if viewModel.isFetchingStackFile {
						ProgressView("CreateStackView.FetchingStackFile")
					}
				}
				.animation(.default, value: viewModel.isFetchingStackFile)
				.animation(.default, value: viewModel.isStackFileLoaded)
				.animation(.default, value: viewModel.stackEnvironment)
		}
	}
}

// MARK: - ServicesSection

private extension CreateStackView.CreatorSection {
	struct ServicesSection: View {
		@Environment(CreateStackView.CreatorSection.ViewModel.self) private var viewModel

		var body: some View {
			NormalizedSection {
				ForEach(viewModel.services) { service in
					Button {
						viewModel.serviceEditorMode = .edit(service)
					} label: {
						Text(service.serviceName)
							.fontDesign(.monospaced)
							.fullWidth(alignment: .leading)
					}
					//					.contextMenu {
					//						Button {
					//							viewModel.serviceEditorMode = .edit(service)
					//						} label: {
					//							Label("Generic.Edit", systemImage: SFSymbol.edit)
					//						}
					//						.labelStyle(.titleAndIcon)
					//
					//						Button(role: .destructive) {
					//							viewModel.removeService(service)
					//						} label: {
					//							Label("Generic.Remove", systemImage: SFSymbol.remove)
					//						}
					//						.labelStyle(.titleAndIcon)
					//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							viewModel.removeService(service)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.serviceEditorMode = .add
				} label: {
					Label("CreateStackView.CreatorSection.ServiceView.Title.Add", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
				.modifier(CreateStackView.CreatorSection.RequiredValueViewModifier(hasValue: !viewModel.services.isEmpty))
			} header: {
				Text("CreateStackView.ComposeCreator.Services")
			} footer: {
				Text("CreateStackView.ComposeCreator.Services.Footer")
			}
			.animation(.default, value: viewModel.services)
		}
	}
}

// MARK: - EnvironmentSection

private extension CreateStackView.CreatorSection {
	struct EnvironmentSection: View {
		@Environment(CreateStackView.CreatorSection.ViewModel.self) private var viewModel

		var body: some View {
			let environmentSorted = viewModel.stackEnvironment.sorted()

			NormalizedSection {
				ForEach(environmentSorted) { entry in
					Button {
						viewModel.environmentEditorMode = .edit(entry)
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
							viewModel.stackEnvironment.removeAll { $0 == entry }
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.environmentEditorMode = .add
				} label: {
					Label("CreateStackView.AddEnvironmentValue", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
			} header: {
				Text("CreateStackView.CreatorSection.EnvironmentSection.Header")
			} footer: {
				let randomKey = viewModel.stackEnvironment.randomElement()?.key
				let loc: LocalizedStringResource = if let randomKey {
					"CreateStackView.CreatorSection.EnvironmentSection.FooterWithKey \(randomKey)"
				} else {
					"CreateStackView.CreatorSection.EnvironmentSection.Footer"
				}
				Text(loc)
					.contentTransition(.opacity)
					.animation(.default, value: randomKey)
			}
			.animation(.default, value: environmentSorted)
		}
	}
}

// MARK: - NetworksSection

private extension CreateStackView.CreatorSection {
	struct NetworksSection: View {
		@Environment(CreateStackView.CreatorSection.ViewModel.self) private var viewModel

		var body: some View {
			NormalizedSection {
				ForEach(viewModel.networks) { network in
					Button {
						viewModel.networkEditorMode = .edit(network)
					} label: {
						Text(network.name)
							.fontDesign(.monospaced)
							.fullWidth(alignment: .leading)
					}
					//					.contextMenu {
					//						Button {
					//							viewModel.networkEditorMode = .edit(network)
					//						} label: {
					//							Label("Generic.Edit", systemImage: SFSymbol.edit)
					//						}
					//						.labelStyle(.titleAndIcon)
					//
					//						Button(role: .destructive) {
					//							viewModel.removeNetwork(network)
					//						} label: {
					//							Label("Generic.Remove", systemImage: SFSymbol.remove)
					//						}
					//						.labelStyle(.titleAndIcon)
					//					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							viewModel.removeNetwork(network)
						} label: {
							Label("Generic.Remove", systemImage: SFSymbol.remove)
						}
					}
				}

				Button {
					viewModel.networkEditorMode = .add
				} label: {
					Label("CreateStackView.CreatorSection.NetworkView.Title.Add", systemImage: SFSymbol.plus)
						.fullWidth(alignment: .leading)
				}
			} header: {
				Text("CreateStackView.ComposeCreator.Networks")
			} footer: {
				Text("CreateStackView.ComposeCreator.Networks.Footer")
			}
			.animation(.default, value: viewModel.networks)
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)

	Form {
		CreateStackView.CreatorSection()
	}
	.environment(CreateStackView.CreatorSection.ViewModel(portainerStore: portainerStore))
}
