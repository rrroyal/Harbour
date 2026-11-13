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
		@Environment(CreateStackView.ViewModel.self) private var viewModel

		var body: some View {
			@Bindable var viewModel = viewModel

			if viewModel.isStackFileLoaded {
				ServicesSection()
				CreateStackView.EnvironmentSection(
					stackEnvironment: $viewModel.stackEnvironment,
					environmentEditorMode: $viewModel.environmentEditorMode
				)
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
		@Bindable var viewModel: CreateStackView.ViewModel
		/// Submits the stack again, after confirming that its comments and anchors will be removed.
		let submitAction: (_ pullImage: Bool) -> Void
		/// Switches to editing the stack file manually.
		let editStackFileAction: () -> Void

		/// Error loading the stack file for the creator - presented only in the creator mode.
		private var loadStackFileError: Error? {
			guard viewModel.mode == .creator else { return nil }
			return viewModel.fetchStackFileError ?? viewModel.parseStackFileError
		}

		/// Whether the stack file was fetched, but couldn't be parsed.
		private var isStackFileInvalid: Bool {
			viewModel.fetchStackFileError == nil && viewModel.parseStackFileError != nil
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
				.alert(
					isStackFileInvalid ? "CreateStackView.CreatorSection.Alert.ReadStackFileFailed" : "CreateStackView.CreatorSection.Alert.LoadStackFileFailed",
					isPresented: .init(
						get: { loadStackFileError != nil },
						set: {
							if !$0 {
								viewModel.fetchStackFileError = nil
								viewModel.parseStackFileError = nil
							}
						}
					),
					presenting: loadStackFileError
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
					if viewModel.mode == .creator && viewModel.isFetchingStackFile {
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
		@Environment(CreateStackView.ViewModel.self) private var viewModel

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
					.removeSwipeAction(
						Text("CreateStackView.CreatorSection.RemoveServiceAlert.Title ServiceName:\(service.serviceName)"),
						removeLabel: Text("CreateStackView.CreatorSection.RemoveServiceAlert.Remove"),
						message: viewModel.shouldCreateNewStack ? nil : Text("CreateStackView.CreatorSection.RemoveServiceAlert.Message")
					) {
						viewModel.removeService(service)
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

// MARK: - NetworksSection

private extension CreateStackView.CreatorSection {
	struct NetworksSection: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel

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
					.removeSwipeAction(
						Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Title NetworkName:\(network.name)"),
						removeLabel: Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Remove"),
						message: viewModel.isNetworkUsed(network) ? Text("CreateStackView.CreatorSection.RemoveNetworkAlert.Message") : nil
					) {
						viewModel.removeNetwork(network)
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
	let portainerStore = PortainerStore.preview(preferences: preferences)

	Form {
		CreateStackView.CreatorSection()
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}
