import SwiftUI
import CellUse

/// Explicit, short runs using the existing iPhone runtime rather than Skydive signaling.
@MainActor
struct IndependentControlPanel: View {
    let model: ProbeModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var goal = ""
    @State private var key = ""
    @State private var useVision = false
    @State private var consent = false
    @State private var setup = false
    @State private var preparing = false
    @State private var preparation: Task<Void, Never>?
    @State private var armedRunID: UUID?
    @State private var issue = ""

    private var run: OnDeviceAgentRun? {
        guard let armedRunID, let run = model.agentRun, run.runID == armedRunID else { return nil }
        return run
    }
    private var busy: Bool { preparing || run?.active == true || model.closing }
    private var cleanGoal: String { goal.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool {
        guard !cleanGoal.isEmpty, cleanGoal.count <= 1000 else { return false }
        if useVision { return consent && !cleanKey.isEmpty }
        return GlideCommand.local(cleanGoal) != nil || LabelAgent.label(cleanGoal) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Engine", selection: $useVision) {
                        Text("On-device commands").tag(false)
                        Text("OpenAI API vision").tag(true)
                    }
                    .disabled(busy)
                    .onChange(of: useVision) { _, _ in consent = false; key = "" }
                    TextField(useVision ? "Describe a short task" : "tap Wi-Fi", text: $goal, axis: .vertical)
                        .lineLimit(1...4).disabled(busy)
                        .privacySensitive()
                    if useVision {
                        SecureField("OpenAI API key", text: $key)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .disabled(busy).privacySensitive()
                        Toggle("Allow screenshots to be sent to OpenAI for this run", isOn: $consent)
                            .disabled(busy)
                    }
                } footer: {
                    Text(useVision
                        ? "Uses the separately billed OpenAI API, not your ChatGPT subscription. The key is held in memory only. Screenshots may contain private information. Use a non-sensitive test screen."
                        : "Try tap Wi-Fi, scroll down, scroll up, or type Hello in a focused English text field. OCR requires exactly one matching label. No screen data is sent to a service in this mode.")
                }
                Section {
                    Button("Phone setup") { setup = true }.disabled(busy)
                    Button {
                        start()
                    } label: {
                        Label("Arm short run", systemImage: "play.circle")
                    }.disabled(busy || !valid || phase != .active)
                    if preparing {
                        ProgressView("Preparing paired iPhone…")
                        Button("Cancel preparation", role: .cancel) { preparation?.cancel() }
                    } else if run?.active == true {
                        Button("Stop run", role: .destructive) { Task { await model.stop() } }
                    }
                    if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                    if let run {
                        LabeledContent("Run", value: run.report.runner.status.rawValue)
                        LabeledContent("Inputs accepted", value: String(run.report.runner.acceptedInputCount))
                        if let reason = run.report.runner.stopReason { Text(reason).font(.caption) }
                        if !model.glideStatus.isEmpty { Text(model.glideStatus).font(.caption) }
                    }
                } footer: {
                    Text("After arming, switch to the intended app within 30 seconds. The existing runner operates for up to 22 seconds after backgrounding, at most three AI input actions, and cancels when you return. Check results yourself. Do not use on passwords, payment or destructive screens.")
                }
            }
            .navigationTitle("Independent control")
            .toolbar {
                Button("Done") { key = ""; dismiss() }
                    .disabled(busy)
            }
            .interactiveDismissDisabled(busy)
            .sheet(isPresented: $setup) { NavigationStack { PhoneSetup(model: model) } }
            .onChange(of: phase) { _, next in
                if next == .background && preparing { preparation?.cancel() }
            }
            .task(id: armedRunID) {
                guard let id = armedRunID else { return }
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                guard let run = model.agentRun, run.runID == id,
                      run.active, run.report.runner.status == .idle else { return }
                issue = "Run expired before you switched apps."
                await model.stop()
            }
        }
    }

    private func start() {
        guard !busy, valid, phase == .active else { return }
        let command = cleanGoal
        let apiKey: String? = useVision ? cleanKey : nil
        key = ""
        consent = false
        armedRunID = nil
        issue = ""
        preparing = true
        preparation = Task { @MainActor in
            defer { preparing = false; preparation = nil }
            do {
                try await model.restorePhone()
                try Task.checkCancellation()
                guard phase == .active, !model.backgrounded, model.canArmControlDemo else {
                    throw GlideReconnectError.busy
                }
                model.armGlide(goal: command, key: apiKey)
                guard let armed = model.agentRun, armed.active else {
                    throw GlideReconnectError.busy
                }
                armedRunID = armed.runID
                issue = "Run armed. Switch to your chosen app now."
            } catch {
                if !model.closing && (model.hasSession || model.connecting) { await model.stop() }
                issue = Task.isCancelled ? "Preparation cancelled." :
                    "Could not arm control. Check Phone setup, pairing, VPN and portrait orientation, then retry."
            }
        }
    }
}
