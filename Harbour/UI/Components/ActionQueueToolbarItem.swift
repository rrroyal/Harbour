//
//  ActionQueueToolbarItem.swift
//  Harbour
//

import SwiftUI

struct ActionQueueToolbarItem: ToolbarContent {
	@Environment(AppState.self) private var appState
	@Environment(SceneDelegate.self) private var sceneDelegate

	var body: some ToolbarContent {
		if let snapshot = appState.actionQueueToolbarSnapshot {
			ToolbarItem(placement: .automatic) {
				Button {
					sceneDelegate.isActionQueueSheetPresented = true
				} label: {
					HStack(spacing: 8) {
						if let fraction = snapshot.progress.fractionCompleted, snapshot.state.isActive {
							ProgressView(value: fraction)
								.progressViewStyle(.circular)
						} else {
							switch snapshot.state {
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
					}
				}
				.accessibilityLabel("ActionQueue.Title")
				.accessibilityValue(accessibilityValue(for: snapshot))
				.transition(.opacity)
				.animation(.default, value: appState.actionQueueToolbarSnapshot)
			}
		}
	}

	private func accessibilityValue(for snapshot: ActionQueue.Snapshot) -> Text {
		if let fraction = snapshot.progress.fractionCompleted {
			return Text(verbatim: "\(snapshot.descriptor.title), \(snapshot.state.localizedTitle), \(fraction.formatted(.percent.precision(.fractionLength(0))))")
		}
		return Text(verbatim: "\(snapshot.descriptor.title), \(snapshot.state.localizedTitle)")
	}
}
