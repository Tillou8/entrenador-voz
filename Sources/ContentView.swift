import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var m: Model

    var body: some View {
        Form {
            Section("Estado") {
                Text("Pulso: " + (m.bpm.map { String($0) } ?? "–"))
                Text("Banda: " + m.bandStatus)
                Text("Ritmo: " + m.paceText)
                Text(String(format: "Distancia: %.0f m", m.distanceM))
                Text("GPS: " + m.gpsStatus)
            }
            Section("Voz") {
                Picker("Voz", selection: $m.voiceId) {
                    Text("Predeterminada").tag("")
                    ForEach(m.voices, id: \.identifier) { v in
                        Text(v.name + " · " + m.quality(v) + " · " + v.language).tag(v.identifier)
                    }
                }
                Button("Probar voz") {
                    m.say("Hola. Soy tu entrenador. Vas bien, mantén el pulso bajo el techo.")
                }
            }
            Section("Modo prueba de salida") {
                Toggle("Mezclar con la música (bajar volumen al hablar)", isOn: $m.mix)
                    .disabled(m.running)
                Button(m.running ? "Parar" : "Empezar") {
                    if m.running { m.stopRun() } else { m.startRun() }
                }
                Text("Empezar activa banda, GPS y voz cada 30 segundos. Con la mezcla activada, la música baja solo mientras habla y el doble toque lo recibe tu reproductor; con la mezcla apagada, la app toma el audio y recibe el doble toque, pero pausa la música. Bloquea el móvil, guárdalo y sal a correr o caminar. Prueba el doble toque de los AirPods y mira el registro al volver.")
                    .font(.footnote)
            }
            Section("Registro") {
                Button("Copiar registro") {
                    UIPasteboard.general.string = m.log.joined(separator: "\n")
                }
                ForEach(Array(m.log.enumerated().reversed()), id: \.offset) { item in
                    Text(item.element).font(.caption.monospaced())
                }
            }
        }
    }
}
