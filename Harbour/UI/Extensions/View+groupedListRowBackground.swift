//
//  View+groupedListRowBackground.swift
//  Harbour
//
//  Created by royal on 20/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

// MARK: - View+groupedListRowBackground

extension View {
	/// Gives a grouped list's row the standard grouped cell background in a split view's sidebar,
	/// where rows otherwise get the sidebar's translucent fill.
	///
	/// Selected rows keep the system background, which draws their selection.
	func groupedListRowBackground(isSelected: Bool) -> some View {
		modifier(GroupedListRowBackgroundModifier(isSelected: isSelected))
	}
}

// MARK: - GroupedListRowBackgroundModifier

private struct GroupedListRowBackgroundModifier: ViewModifier {
	@Environment(\.isInSidebar) private var isInSidebar
	let isSelected: Bool

	func body(content: Content) -> some View {
		#if os(iOS)
		// Only in the sidebar, as a custom background also hides the row's highlight while pressed.
		content
			.listRowBackground(isInSidebar && !isSelected ? Color.secondaryGroupedBackground : nil)
		#else
		content
		#endif
	}
}
