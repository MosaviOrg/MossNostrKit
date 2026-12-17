import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = ExampleViewModel()

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("ws:// or wss:// Relay URL", text: $viewModel.relayURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("nsec or 64-character hexadecimal key", text: $viewModel.privateKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .privacySensitive()

                    HStack {
                        Button("Connect") {
                            viewModel.connect()
                        }
                        .disabled(!viewModel.canConnect)

                        Spacer()

                        Button("Disconnect", role: .destructive) {
                            viewModel.disconnect()
                        }
                        .disabled(!viewModel.canDisconnect)
                    }
                } header: {
                    Text("Relay connection")
                } footer: {
                    Text("The private key is used only to sign locally and is cleared when the connection starts. ws:// traffic is not encrypted.")
                }

                Section("Status") {
                    Label(viewModel.statusMessage, systemImage: statusIcon)
                        .foregroundStyle(statusColor)
                }

                Section {
                    TextEditor(text: $viewModel.eventContent)
                        .frame(minHeight: 120)

                    Button("Send test event") {
                        viewModel.sendTextNote()
                    }
                    .disabled(!viewModel.canSend)
                } header: {
                    Text("Kind 1 event")
                } footer: {
                    Text("The Relay receives the signed public event, never the private key.")
                }

                if let eventID = viewModel.lastEventID {
                    Section("Last event ID") {
                        Text(eventID)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Relay Publisher")
        }
    }

    private var statusIcon: String {
        switch viewModel.connectionState {
        case .disconnected:
            return "bolt.slash"
        case .connecting:
            return "bolt.horizontal.circle"
        case .connected:
            return "checkmark.circle.fill"
        case .failed:
            return "xmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch viewModel.connectionState {
        case .disconnected:
            return .secondary
        case .connecting:
            return .orange
        case .connected:
            return .green
        case .failed:
            return .red
        }
    }
}

#Preview {
    ContentView()
}
