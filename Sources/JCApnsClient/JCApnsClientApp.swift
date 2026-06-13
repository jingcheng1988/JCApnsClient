import SwiftUI

@main
struct JCApnsClientApp: App {
    var body: some Scene {
        Window("JC APNs Client", id: "main") {
            ContentView()
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 800, height: 620)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
