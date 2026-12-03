import SwiftUI

@main
struct EntrenadorVozApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(model)
        }
    }
}
