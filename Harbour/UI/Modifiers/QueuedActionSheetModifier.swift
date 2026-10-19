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
					Group {
						switch sheet.action {
						case .stack(.manual(let draft)):
							CreateStackManualView(
								portainerStore: portainerStore,
								draft: draft,
								actionID: sheet.id,
								failure: sheet.failure
							)
						case .stack(.creator(let draft)):
							CreateStackCreatorView(
								portainerStore: portainerStore,
								draft: draft,
								actionID: sheet.id,
								failure: sheet.failure
							)
						}
					}
					#if os(iOS)
					.navigationBarTitleDisplayMode(.inline)
					#endif
				}
			}
	}
}
