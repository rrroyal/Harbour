//
//  _ToolbarOverflowMenu.swift
//  Harbour
//
//  Created by royal on 22/09/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

@available(anyAppleOS, obsoleted: 27.0, renamed: "ToolbarOverflowMenu")
struct _ToolbarOverflowMenu<Content: View>: ToolbarContent {
	@ContentBuilder let content: () -> Content

	@ContentBuilder
	var body: some ToolbarContent {
		#if os(macOS)
		fallback
		#else
		if #available(iOS 27.0, *) {
			ToolbarOverflowMenu(content: content)
		} else {
			fallback
		}
		#endif
	}

	private var fallback: some ToolbarContent {
		ToolbarItem(placement: .secondaryAction) {
			Menu(content: content) {
				Label("Generic.More", systemImage: SFSymbol._moreToolbar)
					.labelStyle(.iconOnly)
			}
			.labelStyle(.titleAndIcon)
		}
	}
}
