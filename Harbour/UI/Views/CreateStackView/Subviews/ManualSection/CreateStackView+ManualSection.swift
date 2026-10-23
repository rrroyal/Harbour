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
		@Environment(CreateStackView.ViewModel.self) private var viewModel

		static let allowedContentTypes: [UTType] = [
			.yaml,
			.text,
			.plainText
		]

		var body: some View {
			@Bindable var viewModel = viewModel

			StackFileSection(allowedContentTypes: Self.allowedContentTypes)
			CreateStackView.EnvironmentSection(
				stackEnvironment: $viewModel.stackEnvironment,
				environmentEditorMode: $viewModel.environmentEditorMode
			)
		}
	}
}

// MARK: - CreateStackView.ManualSection+PresentationsViewModifier

extension CreateStackView.ManualSection {
	/// Sheets presented by the manual editor's sections.
	struct PresentationsViewModifier: ViewModifier {
		@Environment(\.errorHandler) private var errorHandler
		@Bindable var viewModel: CreateStackView.ViewModel

		func body(content: Content) -> some View {
			content
				.fileImporter(isPresented: $viewModel.isFileImportSheetPresented, allowedContentTypes: CreateStackView.ManualSection.allowedContentTypes) { result in
					handleStackFileResult(result)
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
		}

		private func handleStackFileResult(_ result: Result<URL, Error>) {
			do {
				let url = try result.get()
				try viewModel.importStackFile(at: url, securityScopedResource: true)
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
	let portainerStore = PortainerStore.preview(preferences: preferences)
	Form {
		CreateStackView.ManualSection()
	}
	.environment(CreateStackView.ViewModel(portainerStore: portainerStore, mode: .manual))
}
