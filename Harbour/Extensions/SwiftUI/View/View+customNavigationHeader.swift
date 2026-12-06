//
//  View+customNavigationHeader.swift
//  Harbour
//
//  Created by royal on 06/12/2026.
//	https://github.com/b5i/Atwy/blob/0276921782e7a36c7514a076bbc256c9f47bc42d/Atwy/View%2BcustomHeaderView.swift
//	https://x.com/sebjvidal/status/1748659522455937213
//  Copyright © 2026 shameful. All rights reserved.
//

import SwiftUI

extension View {
	@ContentBuilder
	func customNavigationHeader<Content: View>(@ContentBuilder _ headerView: @escaping () -> Content) -> some View {
		modifier(CustomNavigationHeaderViewModifier(headerView: headerView))
	}
}

// swiftlint:disable:next private_over_fileprivate
fileprivate struct CustomNavigationHeaderViewModifier<HeaderView: View>: ViewModifier {
	@ContentBuilder let headerView: () -> HeaderView

	func body(content: Content) -> some View {
		content
			.overlay {
				CustomNavigationHeaderView(headerView: headerView)
					.allowsHitTesting(false)
			}
	}
}

extension CustomNavigationHeaderViewModifier {
	struct CustomNavigationHeaderView: UIViewControllerRepresentable {
		@ContentBuilder let headerView: () -> HeaderView

		func makeUIViewController(context: Context) -> UIViewController {
			ViewControllerWrapper(headerView: headerView)
		}

		func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

		private class ViewControllerWrapper: UIViewController {
			let headerView: () -> HeaderView

			init(headerView: @escaping () -> HeaderView) {
				self.headerView = headerView
				super.init(nibName: nil, bundle: nil)
			}

			override func viewWillAppear(_ animated: Bool) {
				guard let navigationController = self.navigationController, let navigationItem = navigationController.visibleViewController?.navigationItem else { return }

				guard let _UINavigationBarPalette = NSClassFromString("_UINavigationBarPalette") as? UIView.Type else { return }

				guard let castedHeaderView = UIHostingController(rootView: self.headerView()).view else { return }
				castedHeaderView.frame.size.height = castedHeaderView.systemLayoutSizeFitting(
					UIView.layoutFittingCompressedSize
				).height + 20
				castedHeaderView.backgroundColor = .clear

				let palette = _UINavigationBarPalette.perform(NSSelectorFromString("alloc"))
					.takeUnretainedValue()
					.perform(NSSelectorFromString("initWithContentView:"), with: castedHeaderView)
					.takeUnretainedValue()

				navigationItem.perform(NSSelectorFromString("_setBottomPalette:"), with: palette)

				super.viewWillAppear(animated)
			}

			required init?(coder: NSCoder) {
				fatalError("init(coder:) has not been implemented")
			}
		}
	}
}
