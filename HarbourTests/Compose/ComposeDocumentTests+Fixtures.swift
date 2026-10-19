//
//  ComposeDocumentTests+Fixtures.swift
//  HarbourTests
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

@testable import Harbour
import Yams

// MARK: - Fixtures

enum ComposeFixtures {
	/// Stack using a wide range of Compose features - many of them unsupported by the creator.
	static let full = """
	version: "3.8"

	x-defaults: &defaults
	  restart: unless-stopped
	  logging:
	    driver: json-file

	services:
	  web:
	    <<: *defaults
	    image: nginx:latest
	    container_name: web
	    environment:
	      TZ: Europe/Warsaw
	      DEBUG: "false"
	      PASSTHROUGH:
	    labels:
	      - "traefik.enable=true"
	    volumes:
	      - ./html:/usr/share/nginx/html:ro
	      - /anonymous
	      - type: bind
	        source: ./conf
	        target: /etc/nginx/conf.d
	        read_only: true
	    ports:
	      - "127.0.0.1:8080:80"
	      - "9000-9010:9000-9010"
	      - target: 443
	        published: "8443"
	        mode: host
	    networks:
	      frontend:
	        aliases: [web]
	      default:
	    depends_on:
	      - db
	    healthcheck:
	      test: ["CMD", "curl", "-f", "http://localhost"]
	  db:
	    build: ./db
	  cache:
	    image: redis:7
	    restart: on-failure:5
	    network_mode: "service:web"
	    environment:
	      - REDIS_PASSWORD=${REDIS_PASSWORD}
	      - INHERITED

	networks:
	  frontend:
	    driver: bridge
	  proxy:
	    external: true

	volumes:
	  data: {}
	"""

	static let simple = """
	services:
	  app:
	    image: alpine
	"""
}

// MARK: - Helpers

enum PathComponent: ExpressibleByStringLiteral, ExpressibleByIntegerLiteral {
	case key(String)
	case index(Int)

	init(stringLiteral value: String) {
		self = .key(value)
	}

	init(integerLiteral value: Int) {
		self = .index(value)
	}
}

/// Returns the node at the provided path in the YAML string.
func node(in yaml: String, at path: PathComponent...) throws -> Node? {
	try node(in: yaml, at: path)
}

/// Returns the scalar string at the provided path in the YAML string.
func scalar(in yaml: String, at path: PathComponent...) throws -> String? {
	try node(in: yaml, at: path)?.scalarString
}

private func node(in yaml: String, at path: [PathComponent]) throws -> Node? {
	var node = try Yams.compose(yaml: yaml)
	for component in path {
		switch (component, node) {
		case (.key(let key), .some(.mapping(let mapping))):
			node = mapping.flattened.value(forKey: key)
		case (.index(let index), .some(.sequence(let sequence))):
			node = sequence.indices.contains(index) ? sequence[index] : nil
		default:
			return nil
		}
	}
	return node
}
