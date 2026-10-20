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
	/// Gives a grouped list's row the standard grouped cell backgrounds in a split view's sidebar,
	/// where rows otherwise get the sidebar's translucent fills.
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
		// `systemGray4` is what UIKit draws selected grouped cells with, which a custom background replaces.
		content
			.listRowBackground(isInSidebar ? (isSelected ? Color(uiColor: .systemGray4) : Color.secondaryGroupedBackground) : nil)
		#else
		content
		#endif
	}
}
