import SwiftUI

struct SidebarToggleButton: View {
	@Environment(SceneDelegate.self) private var sceneDelegate

	var body: some View {
		Button("Generic.ToggleSidebar", systemImage: "sidebar.left") {
			sceneDelegate.isSidebarVisible.toggle()
		}
	}
}
