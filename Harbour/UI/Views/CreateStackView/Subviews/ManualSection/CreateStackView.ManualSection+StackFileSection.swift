//
//  CreateStackView.ManualSection+StackFileSection.swift
//  Harbour
//
//  Created by royal on 15/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI
import UniformTypeIdentifiers

extension CreateStackView.ManualSection {
	struct StackFileSection: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel
		@Environment(\.errorHandler) private var errorHandler
		var allowedContentTypes: [UTType]

		var body: some View {
			@Bindable var viewModel = viewModel

			NormalizedSection {
				Group {
					if viewModel.isFetchingStackFile {
						ViewForLoading()
					} else if let stackFileContent = viewModel.stackFileContent {
						ViewForFileContent(stackFileContent: stackFileContent)
					} else {
						ViewForEmpty()
					}
				}
				.frame(maxWidth: .infinity)
			} header: {
				Text("CreateStackView.StackFile")
			} footer: {
				if viewModel.isFetchingStackFile {
					Text("CreateStackView.FetchingStackFile")
				} else if let fetchStackFileError = viewModel.fetchStackFileError {
					Text("CreateStackView.FetchingStackFile Error:\(fetchStackFileError.localizedDescription)")
				}
			}
			.transition(.opacity)
			.animation(.default, value: viewModel.stackFileContent)
			.animation(.default, value: viewModel.isFetchingStackFile)
			.animation(.default, value: viewModel.fetchStackFileError?.localizedDescription)
			.animation(.default, value: viewModel.isStackFileContentTargeted)
			.onDrop(of: allowedContentTypes, isTargeted: $viewModel.isStackFileContentTargeted) { items in
				Haptics.generateIfEnabled(.selectionChanged)
				return onItemsDrop(items)
			}
//			.id("\(Self.self).\(viewModel.stackFileContent?.hashValue ?? 0).\(viewModel.isFetchingStackFile)")
		}
	}
}

// MARK: - Actions

private extension CreateStackView.ManualSection.StackFileSection {
	func onItemsDrop(_ items: [NSItemProvider]) -> Bool {
		let item = items.first { $0.hasItemConformingToTypeIdentifier(UTType.yaml.identifier) }
		guard let item else { return false }

		_ = item.loadInPlaceFileRepresentation(forTypeIdentifier: UTType.yaml.identifier) { url, _, error in
			// The file may be gone once this callback returns, so it has to be read here
			let result = Result<String, Swift.Error> {
				if let error {
					throw error
				}

				guard let url else {
					throw CreateStackView.ViewModel.Error.unableToAccessFile
				}

				#if os(iOS)
				let securityScopedResource = true
				#elseif os(macOS)
				let securityScopedResource = false
				#endif
				return try CreateStackView.ViewModel.readStackFile(at: url, securityScopedResource: securityScopedResource)
			}

			Task { @MainActor in
				switch result {
				case .success(let stackFileContent):
					viewModel.stackFileContent = stackFileContent
				case .failure(let error):
					errorHandler(error)
				}
			}
		}

		return true
	}
}

// MARK: - Subviews

private extension CreateStackView.ManualSection.StackFileSection {
	struct ViewForFileContent: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel
		@State private var isClearConfirmationPresented = false
		var stackFileContent: String

		var body: some View {
			Button {
//				Haptics.generateIfEnabled(.sheetPresentation)
				viewModel.isTextEditorSheetPresented = true
			} label: {
				Text(stackFileContent.trimmingCharacters(in: .whitespacesAndNewlines))
					.fullWidth(alignment: .topLeading)
			}
			.foregroundStyle(.primary)
			.font(.caption)
			.fontDesign(.monospaced)
			.lineLimit(12)
			.listRowInsets(.zero)
			#if os(iOS)
			.padding(.horizontal)
			.padding(.vertical, 10)
			#elseif os(macOS)
			.padding(.horizontal, 4)
			.buttonStyle(.plain)
			#endif
			.contextMenu {
				Group {
					PasteButton(payloadType: String.self) { strings in
						if let string = strings.first {
							Haptics.generateIfEnabled(.selectionChanged)
							viewModel.stackFileContent = string
						}
					}

					Divider()

					ShareLink(item: stackFileContent)

					Divider()

					Button(role: .destructive) {
						Haptics.generateIfEnabled(.warning)
						isClearConfirmationPresented = true
					} label: {
						Label("Generic.Clear", systemImage: SFSymbol.remove)
					}
					.tint(.red)
				}
				.labelStyle(.titleAndIcon)
			}
			.removalConfirmation(
				Text("CreateStackView.ClearStackFileAlert.Title"),
				isPresented: $isClearConfirmationPresented,
				removeLabel: Text("CreateStackView.ClearStackFileAlert.Clear")
			) {
				viewModel.stackFileContent = nil
			}
		}
	}

	struct ViewForLoading: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel

		var body: some View {
			ProgressView()
				#if os(macOS)
				.controlSize(.small)
				#endif
				.contextMenu {
					Group {
						Button {
							Haptics.generateIfEnabled(.light)
							viewModel.fetchStackFileTask?.cancel()
						} label: {
							Label("Generic.Cancel", systemImage: SFSymbol.cancel)
						}
					}
					.labelStyle(.titleAndIcon)
				}
		}
	}

	struct ViewForEmpty: View {
		@Environment(CreateStackView.ViewModel.self) private var viewModel

		var body: some View {
			Group {
				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					viewModel.isTextEditorSheetPresented = true
				} label: {
					Label("Generic.Create", systemImage: "character.cursor.ibeam")
						.fullWidth(alignment: .leading)
				}
				.contextMenu {
					Group {
						PasteButton(payloadType: String.self) { strings in
							if let string = strings.first {
								Haptics.generateIfEnabled(.selectionChanged)
								viewModel.stackFileContent = string
							}
						}
					}
					.labelStyle(.titleAndIcon)
				}

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					viewModel.isFileImportSheetPresented = true
				} label: {
					Label("CreateStackView.StackFile.Select", systemImage: "document")
						.fullWidth(alignment: .leading)
				}

				if !viewModel.shouldCreateNewStack {
					Button {
						Haptics.generateIfEnabled(.light)
						viewModel.fetchStackFile(replacingStackFileContent: true)
					} label: {
						Label("CreateStackView.StackFile.Fetch", systemImage: "arrow.down.document")
							.fullWidth(alignment: .leading)
					}
				}
			}
			#if os(macOS)
			.foregroundStyle(.accent)
			.buttonStyle(.plain)
			#endif
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	Form {
		CreateStackView.ManualSection.StackFileSection(
			allowedContentTypes: []
		)
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore))
}
