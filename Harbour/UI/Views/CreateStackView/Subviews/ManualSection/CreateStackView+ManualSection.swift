//
//  CreateStackView+ManualSection.swift
//  Harbour
//
//  Created by royal on 14/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import SwiftUI
import UniformTypeIdentifiers

// MARK: - CreateStackView+ManualSection

extension CreateStackView {
	/// Sections of ``CreateStackView`` for editing the stack file manually.
	struct ManualSection: View {
		static let allowedContentTypes: [UTType] = [
			.yaml,
			.text,
			.plainText
		]

		var body: some View {
			StackFileSection(allowedContentTypes: Self.allowedContentTypes)
			StackEnvironmentSection()
		}
	}
}

// MARK: - CreateStackView.ManualSection+PresentationsViewModifier

extension CreateStackView.ManualSection {
	/// Sheets presented by the manual editor's sections.
	struct PresentationsViewModifier: ViewModifier {
		@Environment(\.errorHandler) private var errorHandler
		@Bindable var viewModel: ViewModel

		func body(content: Content) -> some View {
			content
				.fileImporter(isPresented: $viewModel.isFileImportSheetPresented, allowedContentTypes: CreateStackView.ManualSection.allowedContentTypes) { result in
					handleStackFileResult(result)
				}
				.sheet(isPresented: $viewModel.isEnvironmentEntrySheetPresented) {
					viewModel.editedEnvironmentEntry = nil
				} content: {
					let oldEntry = viewModel.editedEnvironmentEntry
					NavigationStack {
						KeyValueEditView(
							entry: oldEntry,
							validateKey: { key in
								viewModel.stackEnvironment.contains { $0 != oldEntry && $0.key == key } ? "KeyValueEditView.Key.Taken" : nil
							}
						) { newEntry in
							viewModel.editEnvironmentEntry(old: oldEntry, new: newEntry)
						} removeAction: {
							if let oldEntry {
								viewModel.editEnvironmentEntry(old: oldEntry, new: nil)
							}
						}
						#if os(iOS)
						.navigationBarTitleDisplayMode(.inline)
						#endif
						.navigationTitle(oldEntry != nil ? "CreateStackView.EditEnvironmentValue" : "CreateStackView.AddEnvironmentValue")
						.addingCloseButton()
					}
					.presentationDetents([.medium, .large])
					.presentationSizing(.fitted)
					.presentationDragIndicator(.hidden)
					.presentationContentInteraction(.resizes)
				}
				.sheet(isPresented: $viewModel.isTextEditorSheetPresented) {
					TextEditorView(
						text: Binding(
							get: { viewModel.stackFileContent ?? "" },
							set: { viewModel.stackFileContent = !$0.isReallyEmpty ? $0 : nil }
						),
						navigationTitle: !viewModel.stackName.isEmpty ? viewModel.stackName : String(localized: "Generic.Stack")
					)
				}
				.animation(.default, value: viewModel.isFetchingStackFile)
				.animation(.default, value: viewModel.fetchStackFileError?.localizedDescription)
				.animation(.default, value: viewModel.stackFileContent)
				.animation(.default, value: viewModel.stackEnvironment)
		}

		private func handleStackFileResult(_ result: Result<URL, Error>) {
			do {
				let url = try result.get()
				try viewModel.loadStackFile(at: url, securityScopedResource: true)
				Haptics.generateIfEnabled(.selectionChanged)
			} catch {
				errorHandler(error)
			}
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	Form {
		CreateStackView.ManualSection()
	}
	.environment(CreateStackView.ManualSection.ViewModel(portainerStore: portainerStore))
}
