//
//  View+viewStateBackground.swift
//  Harbour
//
//  Created by royal on 10/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

extension View {
	@ViewBuilder
	func viewStateBackground<S, F>(
		_ viewState: ViewState<S, F>,
		backgroundColor: Color = .clear
	) -> some View {
		self
			.scrollContentBackground(.hidden)
			.background {
				viewState.backgroundView
			}
			.background(backgroundColor, ignoresSafeAreaEdges: .all)
	}
}
