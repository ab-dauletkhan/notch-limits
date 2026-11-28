import SwiftUI

// Ícones da barra: anel de progresso com o logo no meio, renderizados como template (branco/preto conforme o tema)

enum Glyph {
    case claude, codex
    case symbol(String)

    /// Valor de "icon" no accounts.json: "claude", "codex" ou um SF Symbol
    init(name: String) {
        switch name {
        case "claude": self = .claude
        case "codex": self = .codex
        default: self = .symbol(name)
        }
    }

    var name: String {
        switch self {
        case .claude: "claude"
        case .codex: "codex"
        case .symbol(let symbol): symbol
        }
    }
}

struct RingIcon: View {
    let percent: Double?
    let glyph: Glyph
    var tint: Color = .black            // anel e logo (preto = template na barra)
    var progressTint: Color?            // cor do progresso, padrão = tint
    var size: CGFloat = 16
    var badge: String?

    private var badgeRect: CGRect {
        let side = size * 0.5
        return CGRect(x: size - side + size / 16, y: size - side + size / 16, width: side, height: side)
    }

    @ViewBuilder private var badgeMask: some View {
        if let badge, !badge.isEmpty {
            Path { path in
                path.addRect(CGRect(x: -size, y: -size, width: size * 3, height: size * 3))
                path.addEllipse(in: badgeRect.insetBy(dx: -size / 20, dy: -size / 20))
            }
            .fill(style: FillStyle(eoFill: true))
        } else {
            Rectangle().padding(-size)
        }
    }

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.3), lineWidth: size / 8)
            if let percent, percent > 0 {
                Circle()
                    .trim(from: 0, to: max(min(percent, 100), 3) / 100)
                    .stroke(progressTint ?? tint, style: StrokeStyle(lineWidth: size / 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            GlyphMark(glyph: glyph, tint: tint, size: size).opacity(percent == nil ? 0.4 : 1)
        }
        .frame(width: size, height: size)
        .mask { badgeMask }
        .overlay(alignment: .topLeading) {
            if let badge, !badge.isEmpty {
                Text(badge)
                    .font(.system(size: size * 0.42, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .foregroundStyle(tint)
                    .frame(width: badgeRect.width, height: badgeRect.height)
                    .offset(x: badgeRect.minX, y: badgeRect.minY)
                    .accessibilityHidden(true)
            }
        }
        .padding(size / 16)
    }
}

/// Logo do meio do anel, na proporção de um anel de `size`; também aparece sozinho no botão de ícone dos Ajustes
struct GlyphMark: View {
    let glyph: Glyph
    let tint: Color
    let size: CGFloat

    var body: some View {
        switch glyph {
        case .claude: LogoMark(logo: LogoMark.claude).fill(tint).frame(width: size * 0.56, height: size * 0.56)
        case .codex: LogoMark(logo: LogoMark.openAI).fill(tint).frame(width: size * 0.56, height: size * 0.56)
        case .symbol(let name):
            // decorativo: o nome da conta acompanha o anel
            Image(systemName: name)
                .font(.system(size: size / 2, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
        }
    }
}

struct RingStrip: View {
    let items: [(percent: Double?, glyph: Glyph, badge: String?)]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { RingIcon(percent: items[$0].percent, glyph: items[$0].glyph, badge: items[$0].badge) }
        }
    }
}

@MainActor
func renderStrip(_ items: [(percent: Double?, glyph: Glyph, badge: String?)], scale: CGFloat = 2) -> NSImage {
    let renderer = ImageRenderer(content: RingStrip(items: items))
    renderer.scale = scale
    let image = renderer.nsImage ?? NSImage()
    image.isTemplate = true
    return image
}
