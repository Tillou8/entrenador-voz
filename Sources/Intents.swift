import AppIntents

struct CansadoIntent: AppIntent {
    static var title: LocalizedStringResource = "Estoy cansado"
    static var description = IntentDescription("Dile al entrenador que estás muy cansado.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = Model.shared.respond("cansado")
        return .result(dialog: "\(t)")
    }
}

struct PiernasIntent: AppIntent {
    static var title: LocalizedStringResource = "Piernas cargadas"
    static var description = IntentDescription("Dile al entrenador que tienes las piernas cargadas.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = Model.shared.respond("piernas")
        return .result(dialog: "\(t)")
    }
}

struct SinSintomasIntent: AppIntent {
    static var title: LocalizedStringResource = "Sin síntomas"
    static var description = IntentDescription("Dile al entrenador que no tienes dolor, mareo ni presión en el pecho.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = Model.shared.respond("sin_sintomas")
        return .result(dialog: "\(t)")
    }
}

struct EntrenadorShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CansadoIntent(),
            phrases: ["Estoy cansado con \(.applicationName)", "Dile a \(.applicationName) que estoy cansado"],
            shortTitle: "Estoy cansado",
            systemImageName: "bolt.heart"
        )
        AppShortcut(
            intent: PiernasIntent(),
            phrases: ["Piernas cargadas con \(.applicationName)", "Dile a \(.applicationName) que tengo las piernas cargadas"],
            shortTitle: "Piernas cargadas",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: SinSintomasIntent(),
            phrases: ["Sin síntomas con \(.applicationName)", "Dile a \(.applicationName) que no tengo síntomas"],
            shortTitle: "Sin síntomas",
            systemImageName: "checkmark.circle"
        )
    }
}
