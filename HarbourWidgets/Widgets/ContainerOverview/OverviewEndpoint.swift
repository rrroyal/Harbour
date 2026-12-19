import AppIntents
import PortainerKit

/// Portainer assigns endpoint IDs per server. Keep server URLs out of persisted intent IDs.
struct OverviewEndpoint: AppEntity {
	static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "IntentEndpoint.TypeDisplayRepresentation")
	static let defaultQuery = Query()

	let id: String
	let endpointID: Endpoint.ID
	let name: String

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(endpointID)")
	}

	init(endpoint: Endpoint, server: URL) {
		endpointID = endpoint.id
		name = endpoint.name ?? String(endpoint.id)
		id = OverviewEndpointID.make(server: server, endpointID: endpoint.id)
	}

	func matches(_ server: URL?) -> Bool {
		guard let server else { return false }
		return id == OverviewEndpointID.make(server: server, endpointID: endpointID)
	}

	struct Query: EntityQuery {
		func entities(for identifiers: [String]) async throws -> [OverviewEndpoint] {
			try await suggestedEntities().filter { identifiers.contains($0.id) }
		}

		func suggestedEntities() async throws -> [OverviewEndpoint] {
			let store = IntentPortainerStore()
			try await store.setupIfNeeded()
			guard let server = store.portainer.serverURL else { return [] }
			return try await store.portainer.fetchEndpoints()
				.map { OverviewEndpoint(endpoint: $0, server: server) }
				.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
		}
	}
}
