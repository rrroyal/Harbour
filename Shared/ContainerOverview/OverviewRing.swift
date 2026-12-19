import SwiftUI

extension ContainerOverview.Group {
	var color: Color {
		guard states.count == 1, let state = states.first else { return .indigo }
		return switch state {
		case .running: .green
		case .exited: .gray
		case .dead: .red
		case .paused: .orange
		case .restarting: .blue
		case .created: .yellow
		case .removing: .purple
		case nil: .cyan
		}
	}
}

struct OverviewRing: View {
	let groups: [ContainerOverview.Group]
	let total: Int

	var body: some View {
		ZStack {
			if total == 0 {
				Circle().strokeBorder(.quaternary, lineWidth: 7)
			} else {
				ForEach(groups) { group in
					segment(group)
				}
			}
			VStack(spacing: -2) {
				Text(total, format: .number)
					.font(.system(.title, design: .rounded, weight: .bold))
					.monospacedDigit()
					.minimumScaleFactor(0.45)
				Text("ContainerOverview.TotalLabel")
					.font(.caption2.weight(.medium))
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 10)
		}
		.aspectRatio(1, contentMode: .fit)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(Text("ContainerOverview.Total \(total)"))
	}

	@ViewBuilder
	private func segment(_ group: ContainerOverview.Group) -> some View {
		let before = groups.prefix { $0.id != group.id }.reduce(0) { $0 + $1.count }
		let fraction = CGFloat(group.count) / CGFloat(total)
		let start = CGFloat(before) / CGFloat(total)
		let gap = group.count == total ? 0 : min(0.006, fraction / 5)
		Circle()
			.inset(by: 4)
			.trim(from: start + gap, to: start + fraction - gap)
			.stroke(group.color, lineWidth: 8)
			.rotationEffect(.degrees(-90))
	}
}
