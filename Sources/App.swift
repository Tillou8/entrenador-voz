import SwiftUI

@main
struct EntrenadorVozApp: App {
    @StateObject private var model = Model.shared
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(model)
        }
    }
}
