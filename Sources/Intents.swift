import AppIntents

struct CansadoIntent: AppIntent {
    static var title: LocalizedStringResource = "Estoy cansado"
    static var description = IntentDescription("Dile al entrenador que estás muy cansado.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let t = Model.shared.respond("cansado")
        await Model.shared.speakAndWait(t)
        return .result(dialog: "Hecho")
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
        await Model.shared.speakAndWait(t)
        return .result(dialog: "Hecho")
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
        await Model.shared.speakAndWait(t)
        return .result(dialog: "Hecho")
    }
}

struct EntrenadorShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CansadoIntent(),
            phrases: ["\(.applicationName), estoy cansado", "Estoy cansado con \(.applicationName)"],
            shortTitle: "Estoy cansado",
            systemImageName: "bolt.heart"
        )
        AppShortcut(
            intent: PiernasIntent(),
            phrases: ["\(.applicationName), piernas cargadas", "Piernas cargadas con \(.applicationName)"],
            shortTitle: "Piernas cargadas",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: SinSintomasIntent(),
            phrases: ["\(.applicationName), sin dolor ni mareo", "Sin dolor ni mareo con \(.applicationName)"],
            shortTitle: "Sin síntomas",
            systemImageName: "checkmark.circle"
        )
    }
}
