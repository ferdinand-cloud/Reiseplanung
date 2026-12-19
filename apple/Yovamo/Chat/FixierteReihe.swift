import SwiftUI
import UIKit
import YovamoKern

// Fixierte Chats oben in der Übersicht wie die Web-App (08i-chat-gesten.js chFd*, Entwurf A vom 10.12.2026, Vorbild
// Apple Nachrichten): Tippen öffnet, Halten zeigt Vorschau + Menü, Halten und dann Ziehen sortiert die Kreise um.
//
// Warum UIKit (16.12.2026): SwiftUI-`.draggable` in einer Listenzeile hebt die GANZE Zeile an (Fehlerprotokoll
// 14.12.2026), und SwiftUI kann `contextMenu` und Ziehen nicht kombinieren. In UIKit liegen Kontextmenü und Ziehen
// (UIContextMenuInteraction + UIDragInteraction) am selben Kreis – iOS zeigt beim Halten das Menü und hebt den Kreis
// zum Ziehen an, sobald sich der Finger bewegt (genau wie bei den fixierten Chats in Apple Nachrichten).

/// Reihe der fixierten Chats (höchstens 3, mittig wie die Web-App)
struct FixierteReihe: UIViewRepresentable {
    let chats: [Chat]
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let oeffnen: (String) -> Void
    let loeschen: (Chat) -> Void

    func makeUIView(context: Context) -> FixierteReiheAnsicht { FixierteReiheAnsicht() }

    func updateUIView(_ v: FixierteReiheAnsicht, context: Context) {
        v.setzen(chats: chats, modell: modell, reisen: reisen, oeffnen: oeffnen, loeschen: loeschen)
    }

    func sizeThatFits(_ p: ProposedViewSize, uiView: FixierteReiheAnsicht, context: Context) -> CGSize? {
        CGSize(width: p.width ?? 320, height: FixierteReiheAnsicht.hoehe)
    }
}

/// Ein Kreis mit Name (gleiches Aussehen wie bisher in SwiftUI)
struct FixierterKreis: View {
    let chat: Chat
    let modell: ChatModell
    let titel: String

    var body: some View {
        VStack(spacing: 6) {
            ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 68)
                // Online-Punkt unten rechts wie in der Zeile (Ferdinand 19.12.2026, Web .chf-av .ch-ondot)
                .overlay(alignment: .bottomTrailing) {
                    if !chat.gruppe, Online.shared.istOnline(chat.partner(ich: modell.ich)) {
                        Circle().fill(Color.green.opacity(0.85)).frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 3))
                            .offset(x: -2, y: -2)
                            .accessibilityLabel("online")
                    }
                }
                // Kreis mit Anzahl oben links (unten rechts bleibt für Online/Stumm frei, Ferdinand 19.12.2026, Web .chf-dot)
                .overlay(alignment: .topLeading) {
                    if modell.ungelesen(chat) {
                        UngelesenKreis(n: UngelesenZahl.shared.zahl(chat, modell: modell), hoehe: 19, rand: 2.5)
                            .offset(x: -3, y: -3)
                    }
                }
            Text(titel)
                .font(.caption)
                .foregroundStyle(Farbe.text)
                .lineLimit(1)
                .frame(width: FixierteReiheAnsicht.breite)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titel)
        .accessibilityAddTraits(.isButton)
    }
}

final class FixierteReiheAnsicht: UIView, UIContextMenuInteractionDelegate, UIDragInteractionDelegate, UIDropInteractionDelegate {
    static let hoehe: CGFloat = 100
    static let breite: CGFloat = 80
    /// Abstand zwischen den Kreisen wie vorher (HStack spacing 20)
    static let luecke: CGFloat = 20

    private var chats: [Chat] = []
    private weak var modell: ChatModell?
    private var reisen: [ReiseKopf] = []
    private var oeffnen: (String) -> Void = { _ in }
    private var loeschen: (Chat) -> Void = { _ in }
    private var kreise: [String: UIHostingController<FixierterKreis>] = [:]
    private var idJeAnsicht: [ObjectIdentifier: String] = [:]
    /// angezeigte Reihenfolge (während des Ziehens vorläufig)
    private var reihenfolge: [String] = []
    private var gezogen: String?
    private var abgelegt = false
    /// nur in der Vorschau (Oberflächentests): unsichtbare Zeile mit den Schritten des Ziehens, damit der Test sieht,
    /// wo das Umsortieren hängen bleibt
    private let protokoll = UILabel()
    private static let vorschau = ProcessInfo.processInfo.arguments.contains("-vorschau")

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        addInteraction(UIDropInteraction(delegate: self))
        if Self.vorschau {
            protokoll.alpha = 0.02
            protokoll.font = .systemFont(ofSize: 4)
            protokoll.frame = CGRect(x: 0, y: 0, width: 300, height: 6)
            protokoll.isAccessibilityElement = true
            protokoll.accessibilityIdentifier = "fixiert-protokoll"
            protokoll.text = "-"
            addSubview(protokoll)
        }
    }

    private func melde(_ s: String) {
        guard Self.vorschau else { return }
        protokoll.text = (protokoll.text ?? "") + " " + s
        protokoll.accessibilityLabel = protokoll.text
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) nicht unterstützt") }

    func setzen(chats: [Chat], modell: ChatModell, reisen: [ReiseKopf], oeffnen: @escaping (String) -> Void, loeschen: @escaping (Chat) -> Void) {
        self.chats = chats
        self.modell = modell
        self.reisen = reisen
        self.oeffnen = oeffnen
        self.loeschen = loeschen
        let ids = chats.map(\.id)
        for (id, h) in kreise where !ids.contains(id) {
            idJeAnsicht[ObjectIdentifier(h.view)] = nil
            h.view.removeFromSuperview()
            kreise[id] = nil
        }
        for c in chats {
            let inhalt = FixierterKreis(chat: c, modell: modell, titel: modell.titel(c, reisen: reisen))
            if let h = kreise[c.id] {
                h.rootView = inhalt
            } else {
                let h = UIHostingController(rootView: inhalt)
                h.safeAreaRegions = []
                h.sizingOptions = []
                let v: UIView = h.view
                v.backgroundColor = .clear
                v.accessibilityIdentifier = "fixiert-" + c.id
                v.addInteraction(UIContextMenuInteraction(delegate: self))
                let d = UIDragInteraction(delegate: self)
                d.isEnabled = true
                v.addInteraction(d)
                v.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(getippt(_:))))
                addSubview(v)
                kreise[c.id] = h
                idJeAnsicht[ObjectIdentifier(v)] = c.id
            }
        }
        if gezogen == nil { reihenfolge = ids }
        anordnen(animiert: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        anordnen(animiert: false)
    }

    private func rahmen(_ i: Int, von n: Int) -> CGRect {
        let b = Self.breite, l = Self.luecke
        let gesamt = CGFloat(n) * b + CGFloat(max(0, n - 1)) * l
        let x0 = max(16, (bounds.width - gesamt) / 2)
        return CGRect(x: x0 + CGFloat(i) * (b + l), y: 4, width: b, height: Self.hoehe - 8)
    }

    private func anordnen(animiert: Bool) {
        let n = reihenfolge.count
        let setzen = {
            for (i, id) in self.reihenfolge.enumerated() { self.kreise[id]?.view.frame = self.rahmen(i, von: n) }
        }
        if animiert {
            UIView.animate(springDuration: 0.3, bounce: 0.15, initialSpringVelocity: 0, delay: 0,
                           options: [.allowUserInteraction, .beginFromCurrentState], animations: setzen)
        } else {
            setzen()
        }
    }

    private func kennung(_ v: UIView?) -> String? { v.flatMap { idJeAnsicht[ObjectIdentifier($0)] } }

    @objc private func getippt(_ g: UITapGestureRecognizer) {
        guard let id = kennung(g.view) else { return }
        oeffnen(id)
    }

    // MARK: Halten: Vorschau + Menü (wie Chat-Zeilen: ChatHaltenVorschau, ChatMenue)

    func contextMenuInteraction(_ i: UIContextMenuInteraction, configurationForMenuAtLocation l: CGPoint) -> UIContextMenuConfiguration? {
        guard let id = kennung(i.view), let m = modell, let c = chats.first(where: { $0.id == id }) else { return nil }
        let titel = m.titel(c, reisen: reisen)
        return UIContextMenuConfiguration(identifier: id as NSString, previewProvider: {
            let h = UIHostingController(rootView: ChatHaltenVorschau(chat: c, modell: m, titel: titel))
            h.preferredContentSize = CGSize(width: 340, height: 440)
            return h
        }, actionProvider: { [weak self] _ in self?.menue(c, m) })
    }

    func contextMenuInteraction(_ i: UIContextMenuInteraction, previewForHighlightingMenuWithConfiguration c: UIContextMenuConfiguration) -> UITargetedPreview? {
        kreisVorschau(i.view)
    }

    func contextMenuInteraction(_ i: UIContextMenuInteraction, willPerformPreviewActionForMenuWith c: UIContextMenuConfiguration,
                                animator: UIContextMenuInteractionCommitAnimating) {
        guard let id = c.identifier as? NSString else { return }
        let s = id as String
        animator.addCompletion { [weak self] in self?.oeffnen(s) }
    }

    /// Nur der Kreis hebt sich ab (nicht das Rechteck mit dem Namen)
    private func kreisVorschau(_ v: UIView?) -> UITargetedPreview? {
        guard let v else { return nil }
        let p = UIPreviewParameters()
        p.backgroundColor = .clear
        let d: CGFloat = 68
        p.visiblePath = UIBezierPath(ovalIn: CGRect(x: (v.bounds.width - d) / 2, y: 0, width: d, height: d))
        return UITargetedPreview(view: v, parameters: p)
    }

    private func menue(_ c: Chat, _ m: ChatModell) -> UIMenu {
        let e = m.einstellung(c)
        let un = m.ungelesen(c)
        let stumm = e.stumm == true
        var a: [UIMenuElement] = [
            // Reihenfolge und Wörter wie die Web-App (chPvHTML)
            UIAction(title: un ? "Als gelesen markieren" : "Als ungelesen markieren",
                     image: UIImage(systemName: un ? "envelope.open" : "envelope.badge")) { _ in m.ungelesenMarkieren(c, !un) },
            UIAction(title: "Lösen", image: UIImage(systemName: "pin.slash")) { _ in m.fixieren(c, false) },
            UIAction(title: stumm ? "Stumm aus" : "Stumm", image: UIImage(systemName: stumm ? "bell" : "bell.slash")) { _ in m.stummSchalten(c) },
            UIAction(title: "Archivieren", image: UIImage(systemName: "archivebox")) { _ in m.archivieren(c, true) },
        ]
        a.append(UIAction(title: "Chat löschen", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
            self?.loeschen(c)
        })
        return UIMenu(children: a)
    }

    // MARK: Halten + Ziehen: umsortieren (chFdStart/chFdMove/chFdEnd), Reihenfolge privat in chcfg pin (chFdSave)

    func dragInteraction(_ i: UIDragInteraction, itemsForBeginning s: UIDragSession) -> [UIDragItem] {
        melde("items")
        guard reihenfolge.count > 1, let id = kennung(i.view) else { return [] }
        let item = UIDragItem(itemProvider: NSItemProvider(object: id as NSString))
        item.localObject = id
        return [item]
    }

    func dragInteraction(_ i: UIDragInteraction, previewForLifting item: UIDragItem, session: UIDragSession) -> UITargetedDragPreview? {
        guard let v = i.view else { return nil }
        let p = UIDragPreviewParameters()
        p.backgroundColor = .clear
        let d: CGFloat = 68
        p.visiblePath = UIBezierPath(ovalIn: CGRect(x: (v.bounds.width - d) / 2, y: 0, width: d, height: d))
        return UITargetedDragPreview(view: v, parameters: p)
    }

    func dragInteraction(_ i: UIDragInteraction, sessionIsRestrictedToDraggingApplication s: UIDragSession) -> Bool { true }

    func dragInteraction(_ i: UIDragInteraction, sessionAllowsMoveOperation s: UIDragSession) -> Bool { true }

    func dragInteraction(_ i: UIDragInteraction, sessionWillBegin s: UIDragSession) {
        guard let id = s.items.first?.localObject as? String else { return }
        melde("begin")
        gezogen = id
        abgelegt = false
        kreise[id]?.view.alpha = 0
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func dragInteraction(_ i: UIDragInteraction, session: UIDragSession, didEndWith operation: UIDropOperation) {
        melde("end\(operation.rawValue)")
        guard let id = gezogen else { return }
        if !abgelegt {
            // abgebrochen: alte Reihenfolge
            reihenfolge = chats.map(\.id)
            anordnen(animiert: true)
        }
        gezogen = nil
        UIView.animate(withDuration: 0.2) { self.kreise[id]?.view.alpha = 1 }
    }

    func dropInteraction(_ i: UIDropInteraction, canHandle s: UIDropSession) -> Bool {
        melde("can\(s.localDragSession != nil ? 1 : 0)\(gezogen != nil ? 1 : 0)")
        return s.localDragSession != nil && gezogen != nil
    }

    func dropInteraction(_ i: UIDropInteraction, sessionDidUpdate s: UIDropSession) -> UIDropProposal {
        guard let id = gezogen, let von = reihenfolge.firstIndex(of: id) else { return UIDropProposal(operation: .cancel) }
        let n = reihenfolge.count
        let x = s.location(in: self).x
        let r0 = rahmen(0, von: n)
        let ziel = min(n - 1, max(0, Int(((x - r0.minX + Self.luecke / 2) / (Self.breite + Self.luecke)).rounded(.down))))
        if ziel != von {
            melde("zu\(ziel)")
            reihenfolge.remove(at: von)
            reihenfolge.insert(id, at: ziel)
            UISelectionFeedbackGenerator().selectionChanged()
            anordnen(animiert: true)
        }
        return UIDropProposal(operation: .move)
    }

    func dropInteraction(_ i: UIDropInteraction, performDrop s: UIDropSession) {
        abgelegt = true
        melde("drop")
        guard let m = modell else { return }
        let neu = reihenfolge
        if neu != chats.map(\.id) { m.fixiertSortieren(neu) }
    }

    func dropInteraction(_ i: UIDropInteraction, previewForDropping item: UIDragItem, withDefault d: UITargetedDragPreview) -> UITargetedDragPreview? {
        guard let id = item.localObject as? String, let stelle = reihenfolge.firstIndex(of: id) else { return nil }
        let r = rahmen(stelle, von: reihenfolge.count)
        return d.retargetedPreview(with: UIDragPreviewTarget(container: self, center: CGPoint(x: r.midX, y: r.minY + r.height / 2)))
    }

    func dropInteraction(_ i: UIDropInteraction, item: UIDragItem, willAnimateDropWith a: UIDragAnimating) {
        guard let id = item.localObject as? String else { return }
        a.addCompletion { [weak self] _ in self?.kreise[id]?.view.alpha = 1 }
    }
}
