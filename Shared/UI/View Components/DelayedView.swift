//
//  DelayedView.swift
//  Harbour
//
//  Created by royal on 11/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

// MARK: - DelayedView

/// Shows its content only after `isVisible` has stayed `true` for a second.
struct DelayedView<Content: View>: View {
	var isVisible: Bool
	@ViewBuilder let content: Content

	@State private var isVisibleAfterDelay = false

	var body: some View {
		ZStack {
			if isVisible && isVisibleAfterDelay {
				content
			}
		}
		.task(id: isVisible) {
			isVisibleAfterDelay = false
			guard isVisible else { return }
			try? await Task.sleep(for: .seconds(1))
			isVisibleAfterDelay = !Task.isCancelled
		}
	}
}

// MARK: - Previews

#Preview {
	DelayedView(isVisible: true) {
		ProgressView()
	}
}
