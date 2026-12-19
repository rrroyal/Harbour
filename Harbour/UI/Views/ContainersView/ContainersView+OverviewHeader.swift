import SwiftUI

extension ContainersView {
	struct OverviewHeader: View {
		@EnvironmentObject private var store: PortainerStore
		@Environment(ViewModel.self) private var viewModel
		let resultCount: Int

		private var refreshFailed: Bool {
			if case .failure = viewModel.viewState { return true }
			return store.containerRefreshFailed
		}

		var body: some View {
			if let endpoint = store.selectedEndpoint, !store.containers.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ContainerOverviewView(
						overview: store.containerOverview,
						endpoint: endpoint.name ?? String(endpoint.id),
						date: store.lastContainerRefresh,
						selection: viewModel.overviewFilter
					) { filter in
						viewModel.overviewFilter = viewModel.overviewFilter == filter ? nil : filter
					}
					if store.lastContainerRefresh == nil, !refreshFailed {
						Label("ContainerOverview.Cached", systemImage: "clock")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					if refreshFailed {
						Label("ContainerOverview.Stale", systemImage: "exclamationmark.triangle")
							.foregroundStyle(.orange)
					}
					if viewModel.overviewFilter != nil || !viewModel.searchText.isEmpty || !viewModel.searchTokens.isEmpty {
						HStack {
							Text("ContainerOverview.Matches \(resultCount)")
								.foregroundStyle(.secondary)
							Spacer()
							Button("ContainerOverview.Reset") {
								viewModel.overviewFilter = nil
								viewModel.searchText = ""
								viewModel.searchTokens = []
							}
							.buttonStyle(.borderless)
						}
						.font(.callout)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.fixedSize(horizontal: false, vertical: true)
				.padding(16)
				.background(Color.secondaryGroupedBackground, in: .rect(cornerRadius: 18))
			}
		}
	}
}
