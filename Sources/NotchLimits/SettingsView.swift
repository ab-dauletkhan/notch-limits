import SwiftUI
import Carbon.HIToolbox

// Ajustes no visual do painel do notch: fundo preto, chips, botões de ícone, separadores e texto apagado,
// todos de Theme.swift. Nada de Form, switch, picker ou campo com borda

struct SettingsView: View {
    @ObservedObject var model: AccountSettings
    @ObservedObject var notifications: NotificationSettings
    /// Acima disso a lista rola; SettingsWindow passa a altura da tela, lida na borda
    var maxHeight: CGFloat = 720

    var body: some View {
        // a janela acompanha a altura do conteúdo e só rola quando ele passa da tela
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: Theme.panelWidth)
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.ground)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Settings", "Ajustes", "Ajustes")).font(Theme.title)
                .accessibilityAddTraits(.isHeader)
            Tag(tr("Accounts", "Contas", "Cuentas")).padding(.top, 16)
            ForEach(model.list) { account in
                AccountSettingsRow(
                    account: account,
                    model: model,
                    isFirst: account.id == model.list.first?.id,
                    isLast: account.id == model.list.last?.id
                )
                .padding(.vertical, 10)
                if account.id != model.list.last?.id { Separator() }
            }
            if let error = model.saveError {
                WarningLine(error).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
            NotchSettingsSection().padding(.top, 20)
            notificationsSection.padding(.top, 20)
            Text(tr(
                "Accounts in ~/.claude* and ~/.codex* are found automatically. Changes are saved to "
                    + "~/.config/notch-limits/accounts.json; add folders kept elsewhere there by hand.",
                "Contas em ~/.claude* e ~/.codex* são encontradas automaticamente. As mudanças são salvas em "
                    + "~/.config/notch-limits/accounts.json; adicione lá, à mão, pastas que ficam em outro lugar.",
                "Las cuentas en ~/.claude* y ~/.codex* se detectan automáticamente. Los cambios se guardan en "
                    + "~/.config/notch-limits/accounts.json; agrega allí a mano las carpetas que estén en otro lugar."
            ))
            .secondaryText()
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Tag(tr("Notifications", "Notificações", "Notificaciones"))
            Chip(
                tr(
                    "Notify at 90% and when a limit resets",
                    "Avisar em 90% e quando um limite resetar",
                    "Avisar al 90% y cuando un límite se reinicie"
                ),
                on: notifications.isOn
            ) {
                let on = !notifications.isOn
                Task { await notifications.setOn(on) }
            }
            if notifications.denied {
                Text(tr(
                    "Notifications for Notch Limits are off in System Settings → Notifications.",
                    "As notificações do Notch Limits estão desativadas em Ajustes do Sistema → Notificações.",
                    "Las notificaciones de Notch Limits están desactivadas en Ajustes del Sistema → Notificaciones."
                ))
                .secondaryText()
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct NotchSettingsSection: View {
    @AppStorage(ringsAlwaysKey) private var always = false
    @AppStorage(ringsFromKey) private var from: Double = 50
    @AppStorage(ringsAnyWindowKey) private var anyWindow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Tag("Notch")
            row(tr("Rings", "Anéis", "Anillos")) {
                Chip(tr("Always", "Sempre", "Siempre"), on: always) { always = true }
                ForEach(ringsFromChoices, id: \.self) { level in
                    Chip("\(Int(level))%", on: !always && from == level) {
                        always = false
                        from = level
                    }
                }
            }
            row(tr("Counts", "Conta", "Cuenta")) {
                Chip(tr("5h window", "Janela de 5h", "Ventana de 5h"), on: !anyWindow) { anyWindow = false }
                Chip(tr("Any window", "Qualquer janela", "Cualquier ventana"), on: anyWindow) { anyWindow = true }
            }
            .disabled(always)
            row(tr("Shortcut", "Atalho", "Atajo")) { ShortcutRecorder() }
            Text(tr(
                "With rings hidden, hover the notch or press the shortcut to open the panel.",
                "Com os anéis ocultos, passe o mouse no notch ou use o atalho para abrir o painel.",
                "Con los anillos ocultos, pasa el ratón por el notch o usa el atajo para abrir el panel."
            ))
            .secondaryText()
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 6) {
            Text(title).font(Theme.body).foregroundStyle(Theme.dim).frame(width: 64, alignment: .leading)
            content()
        }
    }
}

private struct ShortcutRecorder: View {
    @State private var shortcut = Shortcut.load(.standard)
    @State private var recording = false
    @State private var monitor: Any?
    @State private var taken = false

    var body: some View {
        HStack(spacing: 6) {
            Button(action: { recording ? finish(nil) : start() }, label: {
                Text(recording ? tr("Press keys…", "Pressione as teclas…", "Pulsa las teclas…") : shortcut.label)
                    .font(Theme.control)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(recording ? Theme.fillOn : Theme.fill, in: Capsule())
            })
            .buttonStyle(.plain)
            if taken {
                Text(tr("Already in use", "Já em uso", "Ya en uso")).font(Theme.caption).foregroundStyle(Theme.warning)
            }
        }
        .onDisappear { if recording { finish(nil) } }
    }

    private func start() {
        GlobalHotkey.shared.register(nil)
        taken = false
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == kVK_Escape {
                finish(nil)
            } else if let new = Shortcut(event: event) {
                finish(new)
            }
            return nil
        }
    }

    private func finish(_ new: Shortcut?) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        if let new, GlobalHotkey.shared.register(new) {
            new.save(.standard)
            shortcut = new
        } else {
            taken = new != nil
            GlobalHotkey.shared.register(shortcut)
        }
    }
}

private struct AccountSettingsRow: View {
    let account: Account
    @ObservedObject var model: AccountSettings
    let isFirst: Bool
    let isLast: Bool
    @State private var draft = ""
    @State private var badgeDraft = ""
    @FocusState private var editing: Bool
    @FocusState private var editingBadge: Bool

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                iconMenu
                badgeField
                VStack(alignment: .leading, spacing: 2) {
                    nameField
                    Text("\(account.provider.title) · \(location)")
                        .secondaryText()
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .opacity(account.enabled ? 1 : 0.4)   // escondida fica apagada, como dado velho no painel
            Chip(account.enabled ? tr("Shown", "Visível", "Visible") : tr("Hidden", "Oculta", "Oculta"), on: account.enabled) {
                model.setEnabled(!account.enabled, id: account.id)
            }
            .accessibilityLabel(tr("Show \(account.name)", "Mostrar \(account.name)", "Mostrar \(account.name)"))
            .disabled(model.isLastShown(account.id))
            IconButton("chevron.up", label: tr("Move up", "Mover para cima", "Subir")) { model.move(id: account.id, by: -1) }
                .disabled(isFirst)
            IconButton("chevron.down", label: tr("Move down", "Mover para baixo", "Bajar")) { model.move(id: account.id, by: 1) }
                .disabled(isLast)
        }
    }

    private var location: String {
        account.provider.path.isEmpty ? "~/.claude.json" : abbreviate(account.provider.path, home: model.home)
    }

    /// Campo sem borda no estilo do nome no painel; a cápsula só aparece durante a edição, sem mover o texto
    private var nameField: some View {
        TextField(tr("Name", "Nome", "Nombre"), text: $draft, prompt: Text(tr("Name", "Nome", "Nombre")))
            .labelsHidden()
            .textFieldStyle(.plain)
            .font(Theme.title)
            .focused($editing)
            .onSubmit(commitName)
            .onChange(of: editing) { _, focused in if !focused { commitName() } }
            .onChange(of: account.name) { _, name in draft = name }
            .onAppear { draft = account.name }
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(editing ? Theme.fill : .clear, in: Capsule())
            .padding(.horizontal, -6)
    }

    private var badgeField: some View {
        TextField(tr("Badge", "Selo", "Insignia"), text: $badgeDraft, prompt: Text(""))
            .labelsHidden()
            .textFieldStyle(.plain)
            .font(Theme.title)
            .multilineTextAlignment(.center)
            .frame(width: 26, height: 22)
            .focused($editingBadge)
            .onSubmit(commitBadge)
            .onChange(of: editingBadge) { _, focused in if !focused { commitBadge() } }
            .onChange(of: account.badge) { _, badge in badgeDraft = badge ?? "" }
            .onAppear { badgeDraft = account.badge ?? "" }
            .background(editingBadge ? Theme.fill : Theme.iconFill, in: Capsule())
            .help(tr("Badge on the ring (1–2 characters)", "Selo no anel (1–2 caracteres)", "Insignia en el anillo (1–2 caracteres)"))
    }

    private func commitBadge() {
        model.setBadge(badgeDraft, id: account.id)
        badgeDraft = model.list.first { $0.id == account.id }?.badge ?? ""
    }

    /// O ícone da conta num botão de ícone; o menu que abre pode ser o do sistema
    private var iconMenu: some View {
        let known = ["claude", "codex"] + extraIcons.map(\.symbol)
        return Menu {
            let icon = Binding(get: { account.glyph.name }, set: { model.setIcon($0, id: account.id) })
            Picker(tr("Icon", "Ícone", "Icono"), selection: icon) {
                Text("Claude").tag("claude")
                Text("Codex").tag("codex")
                ForEach(extraIcons, id: \.symbol) { icon in
                    Label(icon.label, systemImage: icon.symbol).tag(icon.symbol)
                }
                // ícone próprio vindo do arquivo: aparece com o nome cru do símbolo
                if !known.contains(account.glyph.name) {
                    Text(account.glyph.name).tag(account.glyph.name)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            GlyphMark(glyph: account.glyph, tint: .white, size: 26)
                .iconFace(width: 30, height: 30)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(tr("Icon", "Ícone", "Icono"))
        .help(tr("Icon", "Ícone", "Icono"))
    }

    /// Volta ao nome salvo quando o campo fica vazio
    private func commitName() {
        model.rename(draft, id: account.id)
        draft = model.list.first { $0.id == account.id }?.name ?? draft
    }
}
