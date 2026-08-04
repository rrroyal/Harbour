//
//  ActionQueueToolbarItem.swift
//  Harbour
//

import SwiftUI

struct ActionQueueToolbarItem: ToolbarContent {
	@Environment(AppState.self) private var appState
	@Environment(SceneDelegate.self) private var sceneDelegate
	let title: LocalizedStringKey

	var body: some ToolbarContent {
		if let snapshot = appState.actionQueueToolbarSnapshot {
			ToolbarItem(placement: .principal) {
				Button {
					sceneDelegate.isActionQueueSheetPresented = true
				} label: {
					HStack(spacing: 8) {
						Text(title)
						if let fraction = snapshot.progress.fractionCompleted, snapshot.state.isActive {
							ProgressView(value: fraction)
								.progressViewStyle(.circular)
						} else {
							stateImage(for: snapshot.state)
						}
					}
				}
				.accessibilityLabel("ActionQueue.Title")
				.accessibilityValue(accessibilityValue(for: snapshot))
			}
		}
	}

	@ViewBuilder
	private func stateImage(for state: ActionQueue.State) -> some View {
		switch state {
		case .queued, .running:
			ProgressView()
		case .success:
			Image(systemName: SFSymbol.checkmark)
				.foregroundStyle(.green)
		case .failure, .interrupted:
			Image(systemName: SFSymbol.error)
				.foregroundStyle(.red)
		}
	}

		private func accessibilityValue(for snapshot: ActionQueue.Snapshot) -> Text {
			if let fraction = snapshot.progress.fractionCompleted {
				return Text("\(snapshot.descriptor.title), \(snapshot.state.localizedTitle), \(fraction.formatted(.percent.precision(.fractionLength(0))))")
			}
			return Text("\(snapshot.descriptor.title), \(snapshot.state.localizedTitle)")
		}
}
