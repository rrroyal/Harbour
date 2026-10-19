//
//  NormalizedSection.swift
//  Harbour
//
//  Created by royal on 10/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

// MARK: - NormalizedSection

struct NormalizedSection<Content: View, Header: View, Footer: View>: View {
	let content: Content
	let header: Header
	let footer: Footer

	init(
		@ViewBuilder content: () -> Content,
		@ViewBuilder header: () -> Header = { EmptyView() },
		@ViewBuilder footer: () -> Footer = { EmptyView() }
	) {
		self.content = content()
		self.header = header()
		self.footer = footer()
	}

	var body: some View {
		Section {
			content
				.font(.callout)
		} header: {
			header
				.font(.footnote)
				.textCase(.uppercase)
		} footer: {
			footer
				.font(.footnote)
				.foregroundStyle(.secondary)
		}
	}
}

// MARK: - Previews

#Preview {
	Form {
		NormalizedSection {
			Text(verbatim: "Content")
		} header: {
			Text(verbatim: "Header")
		}
	}
}
