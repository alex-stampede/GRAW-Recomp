import AppKit
import UniformTypeIdentifiers

private final class HeroShade: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSGradient(starting: NSColor(calibratedWhite: 0, alpha: 0.68),
                   ending: NSColor(calibratedWhite: 0, alpha: 0.05))?.draw(in: bounds, angle: 0)
        NSGradient(starting: NSColor(calibratedRed: 0.025, green: 0.055, blue: 0.065, alpha: 0.9),
                   ending: .clear)?.draw(in: bounds, angle: 90)
    }
}

final class Launcher: NSObject, NSApplicationDelegate {
    private static let contentSize = NSSize(width: 760, height: 580)
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: Launcher.contentSize),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    let status = NSTextField(wrappingLabelWithString: "")
    let play = NSButton(title: "Play Game", target: nil, action: nil)
    let update = NSButton(title: "Instalar actualización local…", target: nil, action: nil)
    var game: Process?
    var updating = false
    var importing = false
    let choose = NSButton(title: "Seleccionar ISO o carpeta…", target: nil, action: nil)
    let importProgress = NSProgressIndicator()
    var disc: URL? {
        get {
            UserDefaults.standard.string(forKey: "GameDiscPath").map { URL(fileURLWithPath: $0) }
        }
        set {
            UserDefaults.standard.set(newValue?.path, forKey: "GameDiscPath")
        }
    }
    let fm = FileManager.default

    var build: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.title = "GRAW Recomp"
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(calibratedRed: 0.035, green: 0.09, blue: 0.11, alpha: 1)

        let art = NSImageView()
        if let url = Bundle.main.url(forResource: "LauncherBackground", withExtension: "webp") {
            art.image = NSImage(contentsOf: url)
        }
        art.imageScaling = .scaleProportionallyUpOrDown
        art.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        art.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        art.setContentHuggingPriority(.defaultLow, for: .horizontal)
        art.setContentHuggingPriority(.defaultLow, for: .vertical)
        art.translatesAutoresizingMaskIntoConstraints = false
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let accent = NSColor(calibratedRed: 0.47, green: 0.90, blue: 0.87, alpha: 1)
        let versionLabel = NSTextField(labelWithString: "MACOS / ARM64     v\(version)")
        versionLabel.font = .monospacedSystemFont(ofSize: 11, weight: .semibold)
        versionLabel.textColor = NSColor.white.withAlphaComponent(0.72)
        let brand = NSTextField(labelWithString: "GRAW / RECOMP")
        brand.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
        brand.textColor = accent
        let shade = HeroShade()
        let title: NSView
        if let url = Bundle.main.url(forResource: "LauncherTitle", withExtension: "png"),
           let logo = NSImage(contentsOf: url) {
            let imageView = NSImageView(image: logo)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            title = imageView
        } else {
            let name = NSTextField(wrappingLabelWithString: "GHOST RECON\nADVANCED WARFIGHTER")
            name.font = .systemFont(ofSize: 36, weight: .black)
            name.textColor = accent
            name.maximumNumberOfLines = 2
            title = name
        }

        play.target = self
        play.action = #selector(launchGame)
        play.keyEquivalent = "\r"
        play.bezelColor = NSColor(calibratedRed: 0.10, green: 0.58, blue: 0.60, alpha: 1)
        choose.target = self
        choose.action = #selector(selectMedia)
        update.target = self
        update.action = #selector(installUpdate)
        update.title = "Buscar actualizaciones…"
        for button in [choose, play, update] { button.controlSize = .large }
        play.widthAnchor.constraint(equalToConstant: 145).isActive = true

        status.textColor = .labelColor
        status.font = .systemFont(ofSize: 16, weight: .medium)
        importProgress.minValue = 0
        importProgress.maxValue = 100
        importProgress.isIndeterminate = false
        importProgress.style = .bar
        importProgress.controlSize = .small
        let actions = NSStackView(views: [choose, play, update])
        actions.orientation = .horizontal
        actions.spacing = 12

        let section = NSTextField(labelWithString: "INSTALACIÓN")
        section.font = .monospacedSystemFont(ofSize: 11, weight: .semibold)
        section.textColor = accent
        let content = NSStackView(views: [section, status, importProgress, actions])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        let card = NSView()
        card.wantsLayer = true
        card.layer?.cornerRadius = 12
        card.layer?.borderWidth = 1
        card.layer?.borderColor = accent.withAlphaComponent(0.26).cgColor
        card.layer?.backgroundColor = NSColor(calibratedRed: 0.045, green: 0.10, blue: 0.12, alpha: 1).cgColor
        guard let view = window.contentView else { return }
        for element in [art, shade, brand, versionLabel, title, card] {
            element.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(element)
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        status.maximumNumberOfLines = 2
        NSLayoutConstraint.activate([
            art.topAnchor.constraint(equalTo: view.topAnchor),
            art.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            art.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            art.heightAnchor.constraint(equalTo: art.widthAnchor, multiplier: 1200.0 / 1920.0),
            shade.topAnchor.constraint(equalTo: art.topAnchor),
            shade.bottomAnchor.constraint(equalTo: art.bottomAnchor),
            shade.leadingAnchor.constraint(equalTo: art.leadingAnchor),
            shade.trailingAnchor.constraint(equalTo: art.trailingAnchor),
            brand.topAnchor.constraint(equalTo: art.topAnchor, constant: 24),
            brand.leadingAnchor.constraint(equalTo: art.leadingAnchor, constant: 28),
            versionLabel.centerYAnchor.constraint(equalTo: brand.centerYAnchor),
            versionLabel.trailingAnchor.constraint(equalTo: art.trailingAnchor, constant: -28),
            title.leadingAnchor.constraint(equalTo: art.leadingAnchor, constant: 45),
            title.centerYAnchor.constraint(equalTo: art.topAnchor, constant: 220),
            title.widthAnchor.constraint(equalToConstant: 456),
            title.heightAnchor.constraint(equalToConstant: 247),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 22),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -22),
            card.topAnchor.constraint(equalTo: art.bottomAnchor, constant: -40),
            card.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 17),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            importProgress.widthAnchor.constraint(equalTo: content.widthAnchor),
            status.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor)
        ])

        window.contentMinSize = Self.contentSize
        window.contentMaxSize = Self.contentSize
        window.setContentSize(Self.contentSize)
        refreshMediaStatus()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if importing {
            show("Preparación en curso", detail: "Espera a que termine la preparación del disco.")
            return .terminateCancel
        }
        return .terminateNow
    }

    private func show(_ message: String, detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }

    private func refreshMediaStatus() {
        guard let disc, fm.fileExists(atPath: disc.appendingPathComponent("default.xex").path) else {
            status.stringValue = "Selecciona tu ISO de GRAW para preparar el juego."
            play.isEnabled = false
            importProgress.doubleValue = 0
            return
        }
        play.isEnabled = true
        importProgress.doubleValue = 100
        status.stringValue = "100 % · Listo para jugar · " + disc.lastPathComponent
    }

    @objc func selectMedia() {
        guard !importing, !updating, game == nil else { return }
        let panel = NSOpenPanel()
        panel.title = "Selecciona tu ISO de GRAW o la carpeta extraída"
        panel.prompt = "Preparar"
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "iso") ?? .diskImage]
        guard panel.runModal() == .OK, let source = panel.url else { return }
        importing = true
        play.isEnabled = false
        choose.isEnabled = false
        update.isEnabled = false
        importProgress.doubleValue = 0
        status.stringValue = "Comprobando la edición USA/Europa…"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result {
                var lastPercent = -1
                return try DiscMedia.prepare(source) { fraction in
                    let percent = Int(fraction * 100)
                    guard percent != lastPercent else { return }
                    lastPercent = percent
                    DispatchQueue.main.async {
                        self.importProgress.doubleValue = Double(percent)
                        self.status.stringValue = "Extrayendo archivos… \(percent) %"
                    }
                }
            }
            DispatchQueue.main.async {
                self.importing = false
                self.choose.isEnabled = true
                self.update.isEnabled = true
                switch result {
                case .success(let prepared):
                    self.disc = prepared
                    self.refreshMediaStatus()
                case .failure(let error):
                    self.refreshMediaStatus()
                    self.show("No se pudo preparar el disco", detail: error.localizedDescription)
                }
            }
        }
    }

    @MainActor @objc func launchGame() { checkForUpdate(launchAfterCheck: true) }

    @MainActor @objc func installUpdate() { checkForUpdate(launchAfterCheck: false) }

    @MainActor private func checkForUpdate(launchAfterCheck: Bool) {
        guard !importing, !updating, game == nil else { return }
        updating = true
        choose.isEnabled = false
        play.isEnabled = false
        update.isEnabled = false
        status.stringValue = "Buscando actualizaciones en GitHub…"
        Task {
            var launch = launchAfterCheck
            defer {
                updating = false
                choose.isEnabled = true
                update.isEnabled = true
                refreshMediaStatus()
                if launch { startGame() }
            }
            do {
                guard let candidate = try await Updates.latest(), candidate.build > build else {
                    if !launchAfterCheck { show("GRAW Recomp está al día", detail: "No hay una versión más reciente.") }
                    return
                }
                let alert = NSAlert()
                alert.messageText = "GRAW Recomp \(candidate.version) disponible"
                alert.informativeText = candidate.notes
                alert.addButton(withTitle: "Descargar e instalar")
                alert.addButton(withTitle: "Ahora no")
                guard alert.runModal() == .alertFirstButtonReturn else { return }
                launch = false
                let os = ProcessInfo.processInfo.operatingSystemVersion
                let current = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
                guard current.compare(candidate.minimumSystem, options: .numeric) != .orderedAscending else {
                    throw Updates.Failure("Esta versión requiere macOS \(candidate.minimumSystem).")
                }
                status.stringValue = "Descargando y verificando la actualización…"
                let app = try await Updates.stage(candidate)
                if !applyUpdate(app, expectedBuild: candidate.build) {
                    try? fm.removeItem(at: app.deletingLastPathComponent())
                }
            } catch {
                if !launch { show("No se pudo actualizar", detail: error.localizedDescription) }
            }
        }
    }

    private func startGame() {
        guard !importing, !updating, let disc, game == nil,
              let executable = Bundle.main.url(forResource: "launch-graw", withExtension: nil) else { return }
        let process = Process()
        process.executableURL = executable
        process.arguments = [disc.path]
        do {
            try process.run()
            game = process
            NSApp.terminate(nil)
        } catch {
            show("No se pudo abrir GRAW", detail: error.localizedDescription)
        }
    }

    private func verifySignature(_ app: URL) -> Bool {
        let verifier = Process()
        verifier.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        verifier.arguments = ["--verify", "--deep", "--strict", app.path]
        verifier.standardOutput = FileHandle.nullDevice
        verifier.standardError = FileHandle.nullDevice
        do {
            try verifier.run()
            verifier.waitUntilExit()
            return verifier.terminationStatus == 0
        } catch { return false }
    }

    private func applyUpdate(_ candidate: URL, expectedBuild: Int) -> Bool {
        guard let bundle = Bundle(url: candidate) else { return false }
        let target = Bundle.main.bundleURL
        guard fm.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
            show("Mueve GRAW Recomp a Aplicaciones", detail: "La ubicación actual no permite instalar una actualización.")
            return false
        }
        guard candidate.resolvingSymlinksInPath() != target.resolvingSymlinksInPath(),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let value = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              let next = Int(value), next == expectedBuild, next > build,
              let nextLauncher = bundle.executableURL, fm.isExecutableFile(atPath: nextLauncher.path),
              let gameLauncher = bundle.url(forResource: "launch-graw", withExtension: nil),
              fm.isExecutableFile(atPath: gameLauncher.path), verifySignature(candidate) else {
            show("La actualización no pasó la verificación",
                 detail: "Elige una app de GRAW Recomp firmada con un número de compilación mayor que \(build).")
            return false
        }
        guard let helper = Bundle.main.url(forResource: "apply-update", withExtension: "sh") else { return false }
        do {
            let script = try String(contentsOf: helper, encoding: .utf8)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", script, "graw-update", candidate.path, target.path,
                                 String(ProcessInfo.processInfo.processIdentifier)]
            try process.run()
            updating = true
            NSApp.terminate(nil)
            return true
        } catch {
            show("No se pudo preparar la actualización", detail: error.localizedDescription)
            return false
        }
    }
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--prepare-disc" {
    do {
        let folder = try DiscMedia.prepare(URL(fileURLWithPath: CommandLine.arguments[2])) { _ in }
        print(folder.path)
        exit(0)
    } catch {
        FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        exit(1)
    }
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--verify-disc" {
    do {
        let source = URL(fileURLWithPath: CommandLine.arguments[2])
        if try source.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
            try DiscMedia.verifyFolder(source)
            print("Carpeta compatible: 555307D5")
        } else {
            let image = try DiscMedia.ISO(source)
            try image.verify()
            print("ISO compatible: 555307D5 (\(image.entries.count) archivos)")
        }
        exit(0)
    } catch {
        FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        exit(1)
    }
}
let app = NSApplication.shared
let launcher = Launcher()
app.setActivationPolicy(.regular)
app.delegate = launcher
app.run()
