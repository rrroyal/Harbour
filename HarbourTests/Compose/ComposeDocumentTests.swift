//
//  ComposeDocumentTests.swift
//  HarbourTests
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

// swiftlint:disable file_length

import Foundation
@testable import Harbour
import Testing

// MARK: - ComposeDocumentTests

@Suite("ComposeDocument")
struct ComposeDocumentTests {
	typealias Service = ComposeDocument.Service
	typealias Network = ComposeDocument.Network

	// MARK: Parsing

	@Test("Parses the supported subset")
	func parsesSupportedSubset() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		#expect(document.networks == [
			Network(name: "frontend", external: false),
			Network(name: "proxy", external: true)
		])

		#expect(document.services.map(\.serviceName) == ["web", "cache"])

		let web = try #require(document.services.first { $0.serviceName == "web" })
		#expect(web.image == "nginx:latest")
		#expect(web.containerName == "web")
		#expect(web.restartPolicy == .unlessStopped)
		#expect(web.networkMode == nil)
		#expect(web.environment == [
			KeyValueEntry(key: "TZ", value: "Europe/Warsaw"),
			KeyValueEntry(key: "DEBUG", value: "false")
		])
		#expect(web.labels == [KeyValueEntry(key: "traefik.enable", value: "true")])
		#expect(web.volumes == [
			.init(source: "./html", target: "/usr/share/nginx/html"),
			.init(source: "./conf", target: "/etc/nginx/conf.d")
		])
		#expect(web.ports == [
			.init(hostPort: 8080, containerPort: 80, proto: .tcp),
			.init(hostPort: 8443, containerPort: 443, proto: .tcp)
		])
		#expect(web.networks == [Network(name: "frontend", external: false)])

		let cache = try #require(document.services.first { $0.serviceName == "cache" })
		#expect(cache.restartPolicy == .onFailure)
		#expect(cache.networkMode == nil)
		#expect(cache.environment == [KeyValueEntry(key: "REDIS_PASSWORD", value: "${REDIS_PASSWORD}")])
	}

	@Test(
		"Parses short syntax ports",
		arguments: [
			("8080:80", Service.PortEntry(hostPort: 8080, containerPort: 80, proto: .tcp)),
			("8080:80/udp", Service.PortEntry(hostPort: 8080, containerPort: 80, proto: .udp)),
			("127.0.0.1:8080:80", Service.PortEntry(hostPort: 8080, containerPort: 80, proto: .tcp)),
			("[::1]:8080:80/tcp", Service.PortEntry(hostPort: 8080, containerPort: 80, proto: .tcp)),
			("80", nil),
			("8000-8010:8000-8010", nil),
			("${PORT}:80", nil),
			("127.0.0.1::80", nil),
			("8080:80/sctp", nil)
		] as [(String, Service.PortEntry?)]
	)
	func parsesShortSyntaxPorts(port: String, expected: Service.PortEntry?) throws {
		let yaml = """
		services:
		  app:
		    image: alpine
		    ports:
		      - "\(port)"
		"""
		let document = try ComposeDocument(yaml: yaml)
		#expect(document.services.first?.ports.first == expected)
	}

	@Test(
		"Parses short syntax volumes",
		arguments: [
			("./data:/data", Service.Volume(source: "./data", target: "/data")),
			("data:/data:ro", Service.Volume(source: "data", target: "/data")),
			("/data", nil),
			(":/data", nil)
		] as [(String, Service.Volume?)]
	)
	func parsesShortSyntaxVolumes(volume: String, expected: Service.Volume?) throws {
		let yaml = """
		services:
		  app:
		    image: alpine
		    volumes:
		      - "\(volume)"
		"""
		let document = try ComposeDocument(yaml: yaml)
		#expect(document.services.first?.volumes.first == expected)
	}

	@Test("Parses legacy external networks")
	func parsesLegacyExternalNetworks() throws {
		let yaml = """
		services:
		  app:
		    image: alpine
		networks:
		  legacy:
		    external:
		      name: actual-name
		  plain:
		"""
		let document = try ComposeDocument(yaml: yaml)
		#expect(document.networks == [
			Network(name: "legacy", external: true),
			Network(name: "plain", external: false)
		])
	}

	@Test(
		"Rejects invalid documents",
		arguments: [
			"- a\n- b",
			"services: [a, b]",
			"services:\n  app: [\n"
		]
	)
	func rejectsInvalidDocuments(yaml: String) {
		#expect(throws: ComposeDocument.Error.self) {
			try ComposeDocument(yaml: yaml)
		}
	}

	@Test("Accepts empty documents")
	func acceptsEmptyDocuments() throws {
		let document = try ComposeDocument(yaml: "")
		#expect(document.services.isEmpty)
		#expect(document.networks.isEmpty)
	}

	// MARK: Serialization

	@Test("Returns the original YAML when nothing has changed")
	func returnsOriginalYAMLWhenUnchanged() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)
		let yaml = try document.yaml(services: document.services, networks: document.networks)
		#expect(yaml == ComposeFixtures.full)
	}

	@Test("Round-trips edited documents")
	func roundTripsEditedDocuments() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].image = "nginx:1.27"

		let yaml = try document.yaml(services: services, networks: document.networks)
		let reparsed = try ComposeDocument(yaml: yaml)

		#expect(reparsed.services == services)
		#expect(reparsed.networks == document.networks)
	}

	@Test("Preserves unsupported keys")
	func preservesUnsupportedKeys() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].image = "nginx:1.27"

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try scalar(in: yaml, at: "version") == "3.8")
		#expect(try scalar(in: yaml, at: "x-defaults", "logging", "driver") == "json-file")
		#expect(try scalar(in: yaml, at: "services", "web", "image") == "nginx:1.27")
		#expect(try scalar(in: yaml, at: "services", "web", "logging", "driver") == "json-file")
		#expect(try scalar(in: yaml, at: "services", "web", "depends_on", 0) == "db")
		#expect(try scalar(in: yaml, at: "services", "web", "healthcheck", "test", 1) == "curl")
		#expect(try scalar(in: yaml, at: "services", "db", "build") == "./db")
		#expect(try scalar(in: yaml, at: "services", "cache", "restart") == "on-failure:5")
		#expect(try scalar(in: yaml, at: "services", "cache", "network_mode") == "service:web")
		#expect(try scalar(in: yaml, at: "networks", "frontend", "driver") == "bridge")
		#expect(try node(in: yaml, at: "volumes", "data")?.mapping?.isEmpty == true)
	}

	@Test("Preserves unsupported list items")
	func preservesUnsupportedListItems() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].environment.append(KeyValueEntry(key: "NEW", value: "value"))
		services[0].volumes[0].source = "./www"
		services[0].volumes[1].source = "./config"
		services[0].ports[0].hostPort = 8081
		services[0].ports[1].hostPort = 8444
		services[1].environment.removeAll()

		let yaml = try document.yaml(services: services, networks: document.networks)

		// Environment as a mapping - `PASSTHROUGH` has no value
		let environment = try #require(try node(in: yaml, at: "services", "web", "environment")?.mapping)
		#expect(environment.map(\.key.scalarString) == ["TZ", "DEBUG", "PASSTHROUGH", "NEW"])
		#expect(environment.value(forKey: "PASSTHROUGH")?.isNullNode == true)
		#expect(environment.value(forKey: "NEW")?.scalarString == "value")

		// Volumes - access mode, anonymous volumes and long syntax options
		#expect(try scalar(in: yaml, at: "services", "web", "volumes", 0) == "./www:/usr/share/nginx/html:ro")
		#expect(try scalar(in: yaml, at: "services", "web", "volumes", 1) == "/anonymous")
		#expect(try scalar(in: yaml, at: "services", "web", "volumes", 2, "source") == "./config")
		#expect(try scalar(in: yaml, at: "services", "web", "volumes", 2, "read_only") == "true")

		// Ports - host IP, ranges and long syntax options
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 0) == "127.0.0.1:8081:80")
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 1) == "9000-9010:9000-9010")
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 2, "published") == "8444")
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 2, "mode") == "host")

		// Environment as a sequence - only the variable without a value remains
		#expect(try node(in: yaml, at: "services", "cache", "environment")?.sequence?.count == 1)
		#expect(try scalar(in: yaml, at: "services", "cache", "environment", 0) == "INHERITED")
	}

	@Test("Preserves per-service network options")
	func preservesServiceNetworkOptions() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].networks.append(Network(name: "proxy", external: true))

		let yaml = try document.yaml(services: services, networks: document.networks)

		let networks = try #require(try node(in: yaml, at: "services", "web", "networks")?.mapping)
		#expect(networks.map(\.key.scalarString) == ["frontend", "default", "proxy"])
		#expect(try scalar(in: yaml, at: "services", "web", "networks", "frontend", "aliases", 0) == "web")
	}

	@Test("Updates top-level networks")
	func updatesNetworks() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var networks = document.networks
		networks[0].external = true
		networks[1].external = false
		networks.append(Network(name: "new", external: true))

		let yaml = try document.yaml(services: document.services, networks: networks)

		#expect(try scalar(in: yaml, at: "networks", "frontend", "driver") == "bridge")
		#expect(try node(in: yaml, at: "networks", "frontend", "external")?.bool == true)
		#expect(try node(in: yaml, at: "networks", "proxy")?.mapping?.isEmpty == true)
		#expect(try node(in: yaml, at: "networks", "new", "external")?.bool == true)
		#expect(try ComposeDocument(yaml: yaml).networks == networks)
	}

	@Test("Keeps unsupported content of renamed services")
	func keepsRenamedServices() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].serviceName = "frontend"

		let yaml = try document.yaml(
			services: services,
			networks: document.networks,
			renames: .init(services: ["frontend": "web"])
		)

		let servicesNode = try #require(try node(in: yaml, at: "services")?.mapping)
		#expect(servicesNode.map(\.key.scalarString) == ["frontend", "db", "cache"])
		#expect(try scalar(in: yaml, at: "services", "frontend", "depends_on", 0) == "db")
	}

	@Test("Removes deleted services and items")
	func removesDeletedServices() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services.removeAll { $0.serviceName == "cache" }
		services[0].labels.removeAll()
		services[0].ports.removeAll()

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try node(in: yaml, at: "services", "cache") == nil)
		#expect(try node(in: yaml, at: "services", "db") != nil)
		#expect(try node(in: yaml, at: "services", "web", "labels") == nil)
		#expect(try node(in: yaml, at: "services", "web", "ports")?.sequence?.count == 1)
	}

	@Test("Overrides merged values")
	func overridesMergedValues() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].restartPolicy = .always

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try ComposeDocument(yaml: yaml).services[0].restartPolicy == .always)
		#expect(try scalar(in: yaml, at: "x-defaults", "restart") == "unless-stopped")
	}

	@Test("Quotes new values")
	func quotesNewValues() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.simple)

		var services = document.services
		services[0].restartPolicy = .no
		services[0].environment = [KeyValueEntry(key: "FLAG", value: "yes")]
		services[0].ports = [.init(hostPort: 22, containerPort: 22, proto: .tcp)]

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(yaml.contains(#"restart: "no""#))
		#expect(yaml.contains(#"- "FLAG=yes""#))
		#expect(yaml.contains(#"- "22:22""#))
		#expect(try ComposeDocument(yaml: yaml).services == services)
	}

	@Test("Creates new documents")
	func createsNewDocuments() throws {
		let networks = [
			Network(name: "internal", external: false),
			Network(name: "proxy", external: true)
		]
		let services = [
			Service(
				serviceName: "app",
				containerName: "app",
				image: "ghcr.io/example/app:latest",
				environment: [KeyValueEntry(key: "DATABASE_URL", value: "postgres://db:5432/app?sslmode=disable")],
				labels: [KeyValueEntry(key: "com.example.label", value: "with \"quotes\" and: colons")],
				volumes: [.init(source: "app-data", target: "/data"), .init(source: "./config", target: "/config")],
				ports: [.init(hostPort: 8080, containerPort: 80, proto: .tcp), .init(hostPort: 53, containerPort: 53, proto: .udp)],
				networks: networks,
				networkMode: nil,
				restartPolicy: .unlessStopped
			),
			Service(
				serviceName: "worker",
				image: "ghcr.io/example/worker",
				environment: [],
				labels: [],
				volumes: [],
				ports: [],
				networks: [],
				networkMode: .host,
				restartPolicy: nil
			)
		]

		let yaml = try ComposeDocument().yaml(services: services, networks: networks)
		let reparsed = try ComposeDocument(yaml: yaml)

		#expect(reparsed.services == services)
		#expect(reparsed.networks == networks)
		#expect(yaml.hasPrefix("services:"))
		// Named volumes are declared, paths aren't
		#expect(try node(in: yaml, at: "volumes")?.mapping?.map(\.key.scalarString) == ["app-data"])
		#expect(try node(in: yaml, at: "volumes", "app-data")?.mapping?.isEmpty == true)
	}

	@Test("Declares named volumes next to existing ones")
	func declaresNamedVolumes() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[1].volumes = [.init(source: "data", target: "/data"), .init(source: "cache-data", target: "/cache")]

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try node(in: yaml, at: "volumes")?.mapping?.map(\.key.scalarString) == ["data", "cache-data"])
	}

	@Test("Ignores empty container names")
	func ignoresEmptyContainerNames() throws {
		var services = try ComposeDocument(yaml: ComposeFixtures.simple).services
		services[0].containerName = ""

		let yaml = try ComposeDocument().yaml(services: services, networks: [])

		#expect(try node(in: yaml, at: "services", "app", "container_name") == nil)
	}

	@Test("Keeps unsupported content of renamed networks")
	func keepsRenamedNetworks() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		let edge = Network(name: "edge", external: false)
		var networks = document.networks
		networks[0] = edge
		var services = document.services
		services[0].networks = [edge]

		let yaml = try document.yaml(
			services: services,
			networks: networks,
			renames: .init(networks: ["edge": "frontend"])
		)

		#expect(try node(in: yaml, at: "networks", "frontend") == nil)
		#expect(try scalar(in: yaml, at: "networks", "edge", "driver") == "bridge")
		#expect(try node(in: yaml, at: "services", "web", "networks", "frontend") == nil)
		#expect(try scalar(in: yaml, at: "services", "web", "networks", "edge", "aliases", 0) == "web")
	}

	@Test("Values replace hidden environment variables with the same key")
	func replacesHiddenItemsWithSameKey() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].environment.append(KeyValueEntry(key: "PASSTHROUGH", value: "set"))

		let yaml = try document.yaml(services: services, networks: document.networks)

		let environment = try #require(try node(in: yaml, at: "services", "web", "environment")?.mapping)
		#expect(environment.compactMap(\.key.scalarString).filter { $0 == "PASSTHROUGH" }.count == 1)
		#expect(environment.value(forKey: "PASSTHROUGH")?.scalarString == "set")
	}

	@Test(
		"Detects formatting lost when saving",
		arguments: [
			("services:\n  app:\n    image: alpine", false),
			("# Stack\nservices:\n  app:\n    image: alpine", true),
			("services:\n  app:\n    image: alpine # pinned later", true),
			("services:\n  app:\n    image: alpine\n    command: ls *.txt\n    environment:\n      URL: http://host/#a", false),
			(ComposeFixtures.full, true)
		] as [(String, Bool)]
	)
	func detectsFormattingLoss(yaml: String, expected: Bool) throws {
		#expect(try ComposeDocument(yaml: yaml).losesFormatting == expected)
	}

	@Test("Lists names of hidden services and networks")
	func listsHiddenNames() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)
		#expect(document.serviceNames == ["web", "db", "cache"])
		#expect(document.networkNames == ["frontend", "proxy"])
	}

	@Test("Unsets values inherited from merged mappings")
	func unsetsMergedValues() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].restartPolicy = nil

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try ComposeDocument(yaml: yaml).services[0].restartPolicy == nil)
		#expect(try scalar(in: yaml, at: "x-defaults", "restart") == "unless-stopped")
	}
}

// MARK: - ComposeDocumentTests+EditedItems

extension ComposeDocumentTests {
	@Test(
		"Keeps host IPs of edited ports",
		arguments: [
			(Service.PortEntry(hostPort: 53, containerPort: 53, proto: .udp), "127.0.0.1:53:53/udp"),
			(Service.PortEntry(hostPort: 5353, containerPort: 5300, proto: .tcp), "127.0.0.1:5353:5300")
		] as [(Service.PortEntry, String)]
	)
	func keepsHostIPsOfEditedPorts(port: Service.PortEntry, expected: String) throws {
		let document = try ComposeDocument(yaml: """
		services:
		  dns:
		    image: alpine
		    ports:
		      - "127.0.0.1:53:53"
		""")

		var services = document.services
		services[0].ports = [port]

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try node(in: yaml, at: "services", "dns", "ports")?.sequence?.count == 1)
		#expect(try scalar(in: yaml, at: "services", "dns", "ports", 0) == expected)
	}

	@Test("Keeps options of edited long syntax ports")
	func keepsOptionsOfEditedLongSyntaxPorts() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].ports[1] = .init(hostPort: 8444, containerPort: 444, proto: .udp)

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try scalar(in: yaml, at: "services", "web", "ports", 2, "target") == "444")
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 2, "protocol") == "udp")
		#expect(try scalar(in: yaml, at: "services", "web", "ports", 2, "mode") == "host")
	}

	@Test("Keeps access modes of edited volumes")
	func keepsAccessModesOfEditedVolumes() throws {
		let document = try ComposeDocument(yaml: ComposeFixtures.full)

		var services = document.services
		services[0].volumes[0] = .init(source: "./site", target: "/srv")

		let yaml = try document.yaml(services: services, networks: document.networks)

		#expect(try scalar(in: yaml, at: "services", "web", "volumes", 0) == "./site:/srv:ro")
	}

	@Test("Edits and removes ports sharing a container port")
	func editsPortsSharingContainerPort() throws {
		let document = try ComposeDocument(yaml: """
		services:
		  app:
		    image: alpine
		    ports:
		      - "8080:80"
		      - "127.0.0.1:8081:80"
		""")
		let ports = document.services[0].ports
		#expect(Set(ports.map(\.id)).count == ports.count)

		var edited = document.services
		edited[0].ports[1].hostPort = 9000
		var yaml = try document.yaml(services: edited, networks: document.networks)
		#expect(try scalar(in: yaml, at: "services", "app", "ports", 0) == "8080:80")
		#expect(try scalar(in: yaml, at: "services", "app", "ports", 1) == "127.0.0.1:9000:80")

		var removed = document.services
		removed[0].removePort(ports[1])
		#expect(removed[0].ports == [ports[0]])
		yaml = try document.yaml(services: removed, networks: document.networks)
		#expect(try node(in: yaml, at: "services", "app", "ports")?.sequence?.count == 1)
		#expect(try scalar(in: yaml, at: "services", "app", "ports", 0) == "8080:80")
	}
}

// MARK: - CreatorSectionViewModelTests

@Suite("CreateStackView.CreatorSection.ViewModel")
@MainActor
struct CreatorSectionViewModelTests {
	typealias Service = ComposeDocument.Service
	typealias Network = ComposeDocument.Network

	private func makeViewModel() throws -> CreateStackView.CreatorSection.ViewModel {
		let viewModel = CreateStackView.CreatorSection.ViewModel(portainerStore: PortainerStore(preferences: Preferences()))
		try viewModel.loadStackFile(ComposeFixtures.full)
		return viewModel
	}

	@Test("Tracks chained service renames")
	func tracksServiceRenames() throws {
		let viewModel = try makeViewModel()

		var web = try #require(viewModel.services.first { $0.serviceName == "web" })
		web.serviceName = "frontend"
		viewModel.saveService(web, replacing: "web")
		web.serviceName = "web2"
		viewModel.saveService(web, replacing: "frontend")

		// New service reusing the original name
		viewModel.saveService(Service(
			serviceName: "web",
			image: "alpine",
			environment: [],
			labels: [],
			volumes: [],
			ports: [],
			networks: []
		))

		let yaml = try viewModel.generateStackFileContent()

		let servicesNode = try #require(try node(in: yaml, at: "services")?.mapping)
		#expect(servicesNode.compactMap(\.key.scalarString) == ["web2", "db", "cache", "web"])
		#expect(try scalar(in: yaml, at: "services", "web2", "depends_on", 0) == "db")
		#expect(try node(in: yaml, at: "services", "web", "depends_on") == nil)
	}

	@Test("Renaming a network updates services")
	func renamingNetworkUpdatesServices() throws {
		let viewModel = try makeViewModel()

		viewModel.saveNetwork(Network(name: "edge", external: false), replacing: "frontend")

		#expect(viewModel.networks.map(\.name) == ["edge", "proxy"])
		#expect(viewModel.services[0].networks.map(\.name) == ["edge"])

		let yaml = try viewModel.generateStackFileContent()
		#expect(try scalar(in: yaml, at: "networks", "edge", "driver") == "bridge")
		#expect(try scalar(in: yaml, at: "services", "web", "networks", "edge", "aliases", 0) == "web")
	}

	@Test("Tracks unsaved changes")
	func tracksUnsavedChanges() throws {
		let viewModel = try makeViewModel()
		#expect(!viewModel.hasChanges)

		viewModel.services[0].image = "nginx:1.27"
		#expect(viewModel.hasChanges)

		viewModel.services[0].image = "nginx:latest"
		#expect(!viewModel.hasChanges)
	}

	@Test("Rejects names used by other or hidden items")
	func rejectsTakenNames() throws {
		let viewModel = try makeViewModel()

		// `db` is hidden - it has no image
		#expect(viewModel.isServiceNameTaken("db", excluding: nil))
		#expect(viewModel.isServiceNameTaken("web", excluding: "cache"))
		#expect(viewModel.isServiceNameTaken("web", excluding: nil))
		#expect(!viewModel.isServiceNameTaken("web", excluding: "web"))
		#expect(!viewModel.isServiceNameTaken("new", excluding: nil))

		#expect(viewModel.isNetworkNameTaken("proxy", excluding: "frontend"))
		#expect(!viewModel.isNetworkNameTaken("frontend", excluding: "frontend"))
		#expect(!viewModel.isNetworkNameTaken("new", excluding: nil))
	}

	@Test("Removing a network removes it from services")
	func removingNetworkUpdatesServices() throws {
		let viewModel = try makeViewModel()

		viewModel.removeNetwork(Network(name: "frontend", external: false))

		#expect(viewModel.services[0].networks.isEmpty)

		let yaml = try viewModel.generateStackFileContent()
		#expect(try node(in: yaml, at: "networks", "frontend") == nil)
		#expect(try node(in: yaml, at: "services", "web", "networks", "frontend") == nil)
		// Undeclared networks are preserved
		#expect(try node(in: yaml, at: "services", "web", "networks")?.mapping?.value(forKey: "default") != nil)
	}
}
