import Foundation
import AVFoundation
import CoreBluetooth
import CoreLocation
import MediaPlayer
import UIKit

final class Model: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate, CLLocationManagerDelegate, AVSpeechSynthesizerDelegate {
    static let shared = Model()

    @Published var log: [String] = []
    @Published var bpm: Int? = nil
    @Published var bandStatus = "Sin conectar"
    @Published var paceText = "–"
    @Published var distanceM: Double = 0
    @Published var gpsStatus = "Sin GPS"
    @Published var running = false
    @Published var mix = true
    @Published var voiceId: String = UserDefaults.standard.string(forKey: "voice") ?? "" {
        didSet { UserDefaults.standard.set(voiceId, forKey: "voice") }
    }

    private let synth = AVSpeechSynthesizer()
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private let hrService = CBUUID(string: "180D")
    private let hrChar = CBUUID(string: "2A37")
    private let loc = CLLocationManager()
    private var lastLoc: CLLocation?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var remoteSetUp = false
    private var lastBpmTime: Date?
    private var pending = 0

    override init() {
        super.init()
        synth.delegate = self
        loc.delegate = self
    }

    // MARK: Registro
    func add(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        let line = f.string(from: Date()) + " " + s
        DispatchQueue.main.async {
            self.log.append(line)
            if self.log.count > 400 { self.log.removeFirst(100) }
        }
    }

    // MARK: Voz
    var voices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("es") }
            .sorted { $0.name < $1.name }
    }

    func quality(_ v: AVSpeechSynthesisVoice) -> String {
        switch v.quality {
        case .premium: return "premium"
        case .enhanced: return "mejorada"
        default: return "básica"
        }
    }

    func configureSession(speaking: Bool) {
        let s = AVAudioSession.sharedInstance()
        do {
            if speaking {
                try s.setCategory(.playback, mode: .default, options: (running && !mix) ? [] : [.duckOthers])
                try s.setActive(true)
            } else if running && !mix {
                try s.setCategory(.playback, mode: .default, options: [])
                try s.setActive(true)
            } else {
                try s.setActive(false, options: .notifyOthersOnDeactivation)
            }
        } catch {
            add("Error de audio: " + error.localizedDescription)
        }
    }

    func say(_ text: String) {
        DispatchQueue.main.async {
            self.configureSession(speaking: true)
            let u = AVSpeechUtterance(string: text)
            if let v = AVSpeechSynthesisVoice(identifier: self.voiceId) {
                u.voice = v
            } else {
                u.voice = AVSpeechSynthesisVoice(language: "es-ES")
            }
            self.pending += 1
            self.synth.speak(u)
            self.add("Dicho: " + text)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finishedOne()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finishedOne()
    }

    private func finishedOne() {
        DispatchQueue.main.async {
            self.pending = max(0, self.pending - 1)
            if self.pending == 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    if self.pending == 0 { self.configureSession(speaking: false) }
                }
            }
        }
    }

    // MARK: Órdenes por Siri
    func respond(_ kind: String) -> String {
        let t: String
        switch kind {
        case "cansado":
            t = "Cuéntame qué notas: ¿dolor, mareo, presión en el pecho o falta de aire anormal? Sigue como vas mientras me lo dices."
        case "piernas":
            t = "Piernas cargadas, vale. ¿Es solo pesadez o hay dolor, sobre todo en el pie? Sigue como vas mientras me lo cuentas."
        default:
            if let b = bpm, b > 145 {
                t = "Sin síntomas, pero tu pulso va alto (" + String(b) + ", techo 145): no es solo cansancio. Afloja hasta bajar del techo y entonces seguimos."
            } else {
                t = "Vale, sin señales de riesgo: es cansancio de sesión, no una alarma. Respira, acorta el paso y ve de tramo en tramo; mantén el pulso bajo el techo y tira."
            }
        }
        add("Siri (" + kind + "): " + t)
        return t
    }

    func speakAndWait(_ text: String) async {
        say(text)
        try? await Task.sleep(nanoseconds: 600_000_000)
        var waited = 0
        while pending > 0 && waited < 150 {
            try? await Task.sleep(nanoseconds: 200_000_000)
            waited += 1
        }
    }

    // MARK: Modo prueba
    func startRun() {
        running = true
        distanceM = 0
        lastLoc = nil
        add("Modo prueba iniciado (" + (mix ? "mezclando con la música" : "audio exclusivo") + ")")
        setupRemote()
        if !mix { startPlayer() }
        startBand()
        startGPS()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.tick() }
        say("Entrenador en marcha.")
    }

    func stopRun() {
        timer?.invalidate()
        timer = nil
        player?.stop()
        player = nil
        loc.stopUpdatingLocation()
        if let p = peripheral { central?.cancelPeripheralConnection(p) }
        central?.stopScan()
        bandStatus = "Sin conectar"
        bpm = nil
        running = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        add("Modo prueba parado")
        configureSession(speaking: false)
    }

    func tick() {
        if pending == 0 && (mix || !running) { configureSession(speaking: false) }
        let state = UIApplication.shared.applicationState == .active ? "pantalla activa" : "segundo plano"
        var ago = "sin pulso"
        if let t = lastBpmTime { ago = "último pulso hace " + String(Int(Date().timeIntervalSince(t))) + " s" }
        add("Control (" + state + "): " + ago + ", GPS " + gpsStatus + ", ritmo " + paceText)
        let pulso = bpm.map { "Pulso " + String($0) } ?? "Sin pulso"
        say(pulso + ", ritmo " + paceText + ".")
    }

    func startPlayer() {
        configureSession(speaking: false)
        do {
            let p = try AVAudioPlayer(data: Model.silentWav(), fileTypeHint: AVFileType.wav.rawValue)
            p.numberOfLoops = -1
            p.volume = 0.05
            p.prepareToPlay()
            p.play()
            player = p
        } catch {
            add("Error al preparar el audio de fondo: " + error.localizedDescription)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "Entrenador en marcha",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
    }

    static func silentWav() -> Data {
        let sr: UInt32 = 8000
        let n = Int(sr)
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(contentsOf: withUnsafeBytes(of: &x) { Array($0) }) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(contentsOf: withUnsafeBytes(of: &x) { Array($0) }) }
        d.append("RIFF".data(using: .ascii)!)
        u32(UInt32(36 + n * 2))
        d.append("WAVE".data(using: .ascii)!)
        d.append("fmt ".data(using: .ascii)!)
        u32(16); u16(1); u16(1); u32(sr); u32(sr * 2); u16(2); u16(16)
        d.append("data".data(using: .ascii)!)
        u32(UInt32(n * 2))
        d.append(Data(count: n * 2))
        return d
    }

    // MARK: Botón de los cascos
    func setupRemote() {
        if remoteSetUp { return }
        remoteSetUp = true
        let c = MPRemoteCommandCenter.shared()
        let list: [(MPRemoteCommand, String)] = [
            (c.togglePlayPauseCommand, "play/pausa"),
            (c.playCommand, "play"),
            (c.pauseCommand, "pausa"),
            (c.nextTrackCommand, "siguiente"),
            (c.previousTrackCommand, "anterior")
        ]
        for (cmd, name) in list {
            cmd.isEnabled = true
            cmd.addTarget { [weak self] _ in
                self?.add("BOTÓN recibido: " + name)
                self?.say("Botón recibido")
                return .success
            }
        }
    }

    // MARK: Banda de pulso
    func startBand() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: nil)
        } else if central?.state == .poweredOn {
            scan()
        }
    }

    func scan() {
        bandStatus = "Buscando banda…"
        central?.scanForPeripherals(withServices: [hrService], options: nil)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        add("Bluetooth: estado " + String(central.state.rawValue))
        if central.state == .poweredOn && running { scan() }
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        add("Sensor encontrado: " + (p.name ?? "sin nombre"))
        peripheral = p
        p.delegate = self
        central.stopScan()
        central.connect(p, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        bandStatus = "Conectada: " + (p.name ?? "sin nombre")
        add("Banda conectada")
        p.discoverServices([hrService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        add("No se pudo conectar con la banda")
        if running { central.connect(p, options: nil) }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        add("Banda desconectada")
        bpm = nil
        bandStatus = "Perdida, reconectando…"
        if running { central.connect(p, options: nil) }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        for s in p.services ?? [] where s.uuid == hrService {
            p.discoverCharacteristics([hrChar], for: s)
        }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for ch in service.characteristics ?? [] where ch.uuid == hrChar {
            p.setNotifyValue(true, for: ch)
        }
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let v = characteristic.value, v.count >= 2 else { return }
        let b = [UInt8](v)
        let value: Int
        if b[0] & 0x01 == 0 {
            value = Int(b[1])
        } else if b.count >= 3 {
            value = Int(b[1]) | (Int(b[2]) << 8)
        } else {
            return
        }
        DispatchQueue.main.async {
            self.bpm = value
            self.lastBpmTime = Date()
        }
    }

    // MARK: GPS
    func startGPS() {
        loc.desiredAccuracy = kCLLocationAccuracyBest
        loc.activityType = .fitness
        loc.allowsBackgroundLocationUpdates = true
        loc.pausesLocationUpdatesAutomatically = false
        loc.showsBackgroundLocationIndicator = true
        loc.requestWhenInUseAuthorization()
        loc.startUpdatingLocation()
        gpsStatus = "Buscando…"
    }

    func fmtPace(_ secPerKm: Double) -> String {
        let s = Int(secPerKm.rounded())
        return String(s / 60) + ":" + String(format: "%02d", s % 60) + "/km"
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        for l in locs where l.horizontalAccuracy >= 0 && l.horizontalAccuracy < 30 {
            if let p = lastLoc {
                let d = l.distance(from: p)
                if d < 100 { distanceM += d }
            }
            lastLoc = l
            if l.speed > 0.5 { paceText = fmtPace(1000 / l.speed) }
            gpsStatus = "ok (±" + String(Int(l.horizontalAccuracy)) + " m)"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        add("Permiso de ubicación: " + String(manager.authorizationStatus.rawValue))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        add("Error de GPS: " + error.localizedDescription)
    }
}
