//
//  QueuedActionSheetModifier.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

/// Presents the editor of a failed queued action, set in ``SceneDelegate/queuedActionSheet``.
struct QueuedActionSheetModifier: ViewModifier {
	@Environment(PortainerStore.self) private var portainerStore
	@Bindable var sceneDelegate: SceneDelegate

	func body(content: Content) -> some View {
		content
			.sheet(item: $sceneDelegate.queuedActionSheet) {
				sceneDelegate.onActionEditorDismissed()
			} content: { sheet in
				NavigationStack {
					switch sheet.action {
					case .stack(let draft):
						CreateStackView(
							portainerStore: portainerStore,
							draft: draft,
							actionID: sheet.id,
							failure: sheet.failure
						)
					case .containerOperation, .stackOperation:
						// No editor - these fail with an indicator instead
						EmptyView()
					}
				}
			}
	}
}
