import SwiftUI
import SwiftData

/// Der Coach als Vollbild-Chat. Antworten laufen Wort für Wort ein; die Eingabe wechselt zwischen Senden, Stoppen und Sprechen.
struct CoachView: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var model = CoachChatModel()
    @State private var voice = CoachVoiceSession()
    @State private var input = ""
    @FocusState private var inputFocused: Bool
    /// Ausdrückliche Zustimmung, bevor Gesundheitswerte an Anthropic gehen (Codex R-01-07, App-Review 5.1.2).
    @AppStorage(CoachProviders.consentKey) private var externalConsent = false
    /// Eigene Zustimmung für Fotos: Wer nur Text freigegeben hat, wird vor dem ersten Foto noch einmal gefragt.
    @AppStorage(CoachProviders.photoConsentKey) private var photoConsent = false
    @State private var photosLoading = false
    @State private var pendingConsentText: String?
    @State private var showMealPlan = false
    /// Das gespeicherte Gespräch zu den Nachrichten; entsteht mit der ersten Frage.
    @State private var currentChat: CoachChat?
    @State private var showHistory = false
    @State private var showFacts = false
    @State private var showVoiceDenied = false
    /// Ein erkannter Eintrag („Wasser 500“), der auf „Speichern“ wartet.
    @State private var pendingEntry: QuickEntry?
    @State private var pendingDelete: CoachDelete.Target?
    @State private var reviewSpan: PeriodReview.Span?
    @State private var savedEntries = 0
    /// Der Kontext-Chip (Seite hinter dem Coach); entfernbar.
    @State private var contextOn = true
    @State private var cameFrom = AppTab.today
    /// Beleg je Antwort: die Tageswerte, auf die sie sich stützt. Nur im Speicher, wie die Fotos.
    @State private var evidence: [UUID: [CoachEvidence.Line]] = [:]
    @State private var lastQuestionID: ChatMessage.ID?
    /// Die Antwort, die der Anruf vorliest. Eine angehängte Notiz ist eine zweite Coach-Nachricht und bleibt stumm.
    @State private var spokenReplyID: ChatMessage.ID?
    /// Fotos für die nächste Nachricht und die Fotos der bisherigen Nachrichten (nur Vorschau, nur im Speicher).
    @State private var attachments: [CoachPhoto] = []
    @State private var messagePhotos: [UUID: [CoachPhoto]] = [:]
    /// Schlüssel einmal beim Öffnen prüfen (Schlüsselbund-Zugriff nicht bei jedem Neuzeichnen).
    @State private var keyConfigured = false
    private var hasKey: Bool { !hub.isSample && keyConfigured }
    private var online: Bool { hasKey && externalConsent }
    @State private var showKeySheet = false
    @State private var setupHinted = false
    /// Hat die App überhaupt Gesundheitsdaten von dir? Sonst ist der nächste Schritt „Konto verbinden“.
    private var hasData: Bool { hub.availability.recovery || hub.availability.strain || hub.today.sleep != nil }
    private var setupStep: CoachSetup.Step { CoachSetup.step(hasKey: keyConfigured, isSample: hub.isSample, hasData: hasData) }

    /// Schließt den Coach und öffnet danach Profil und Einstellungen, wo Konten verbunden werden.
    private func connectAccount() {
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            // Direkt zu den Datenquellen (Google Health, Apple Health), dort wird das Konto verbunden.
            app.profileDestination = .page(.sources, focus: SettingsID.google)
            app.showProfile = true
        }
    }

    /// Das Morgen-Briefing von heute, nur am Vormittag und nicht mit Beispieldaten.
    private var briefingLines: [String]? {
        guard CoachBriefing.enabled, !hub.isSample, (4..<13).contains(Calendar.forma.component(.hour, from: .now)) else { return nil }
        let personal = CoachMemory.personal(hub: hub, sessions: sessions)
        let ctx = context
        let slept = hub.today.sleep?.asleep
        return CoachBriefing.sentences(CoachBriefing.input(
            personal: personal, for: .now,
            recovery: ctx.recoveryAvailable ? ctx.scores.recovery : nil,
            sleep: slept, trainedToday: ctx.trainedToday, routine: ctx.plannedRoutine))
    }

    private var context: CoachEngine.Context {
        let planned = routines.min { ($0.lastUsed ?? .distantPast) < ($1.lastUsed ?? .distantPast) }
        return CoachEngine.Context(
            scores: hub.scores, today: hub.today,
            hrvDelta: hub.today.hrv.flatMap { v in hub.baseline(\.hrv).map { v - $0.mean } },
            rhrDelta: hub.today.restingHR.flatMap { v in hub.baseline(\.restingHR).map { v - $0.mean } },
            plannedRoutine: planned?.name,
            trainedToday: sessions.contains { Calendar.forma.isDateInToday($0.start) },
            isSample: hub.isSample, hour: Calendar.forma.component(.hour, from: .now),
            recoveryAvailable: hub.availability.recovery, strainAvailable: hub.availability.strain,
            history: hub.history)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.s3) {
                        if model.messages.isEmpty {
                            if let lines = briefingLines {
                                CoachBriefingCard(sentences: lines, onSpeak: { voice.speaker.speak(lines.joined(separator: " ")) })
                            }
                            CoachSetupCard(step: setupStep, onKey: { showKeySheet = true }, onAccount: connectAccount)
                            CoachSuggestionChips(questions: CoachSuggestions.questions(.init(
                                hour: Calendar.forma.component(.hour, from: .now),
                                recoveryAvailable: hub.availability.recovery, recovery: hub.scores.recovery,
                                trainedToday: context.trainedToday, forecastAvailable: !hub.isSample,
                                hasData: hub.isSample || hub.today.sleep != nil || hub.today.steps != nil,
                                hasKey: keyConfigured)),
                                onAsk: send(_:))
                            CoachStartPanel(context: context, isSample: hub.isSample, onAsk: send(_:),
                                            onMealPlan: { showMealPlan = true })
                        }
                        ForEach(model.messages) { message in
                            CoachBubble(message: message, photos: messagePhotos[message.id] ?? [],
                                        isStreaming: message.id == model.streamingID, evidence: evidence[message.id] ?? [],
                                        onSpeak: { voice.speaker.speak(message.text) })
                                .id(message.id)
                        }
                        if model.phase == .thinking { CoachThinkingBubble() }
                        // Auf „Plane meine Woche“ folgt der Plan als Karte, mit Kalender-Knopf.
                        if model.phase == .idle, let last = model.messages.last(where: { $0.role == .user }),
                           WeekPlanText.isRequest(last.text), model.messages.last?.role != .user {
                            WeekPlanTile(recovery: context.recoveryAvailable ? context.scores.recovery : nil,
                                         sleepDebtHours: (context.sleepDebt ?? 0) / 3600, historyDays: context.history.count)
                        }
                        if let span = reviewSpan { PeriodReviewCard(span: span) }
                        if let target = pendingDelete {
                            CoachDeleteCard(target: target) { note in
                                pendingDelete = nil
                                model.messages.append(ChatMessage(role: .coach, text: note, localOnly: true))
                            }
                        }
                        if let entry = pendingEntry, case .meal(let items) = entry, online {
                            MealEstimateCard(
                                text: items.joined(separator: ", "), onTracker: { changeEntry(entry) },
                                onSaved: { note in
                                    pendingEntry = nil
                                    savedEntries += 1
                                    model.messages.append(ChatMessage(role: .coach, text: note, localOnly: true))
                                }, onDiscard: { pendingEntry = nil })
                        } else if let entry = pendingEntry {
                            QuickEntryCard(entry: entry, onSave: { saveEntry(entry) }, onChange: { changeEntry(entry) },
                                           onDiscard: { pendingEntry = nil })
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(.horizontal, Space.page)
                    .padding(.bottom, Space.s5)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: model.phase)
                }
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { inputFocused = false })
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.bottom)
                .onChange(of: model.messages.count) { _, _ in
                    withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: model.phase) { _, _ in
                    withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("end", anchor: .bottom) }
                }
                // Während des Streamens ohne Animation mitlaufen, sonst ruckelt es bei jedem Wort.
                .onChange(of: model.messages.last?.text) { _, _ in
                    if model.phase == .streaming { proxy.scrollTo("end", anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { orbHeader }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if contextOn && !voice.isActive {
                        CoachContextChip(title: CoachContextChip.title(for: cameFrom)) { contextOn = false }
                    }
                    composer
                }
            }
            .overlay {
                if voice.isActive {
                    CoachCallView(engine: voice, rim: orbRim).transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: voice.isActive)
            .sheet(isPresented: $showMealPlan) { FoodPlanView(planTomorrow: true) }
            .formaScreen()
            .navigationTitle("Coach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Schließen", systemImage: "xmark") { dismiss() }
                        .accessibilityIdentifier("coach.close")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Neuer Chat", systemImage: "square.and.pencil") { newChat() }
                        .disabled(model.messages.isEmpty)
                        .accessibilityIdentifier("coach.new")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Verlauf", systemImage: "clock.arrow.circlepath") { showHistory = true }
                        .accessibilityIdentifier("coach.history")
                }
            }
            .sheet(isPresented: $showHistory) {
                CoachHistorySheet(onOpen: openChat, onDelete: deleteChat, onNew: newChat, onShowFacts: { showFacts = true })
            }
            .sheet(isPresented: $showFacts) { CoachFactsSheet() }
            .sheet(isPresented: $showKeySheet, onDismiss: { keyConfigured = CoachProviders.hasConfiguredKey }) {
                NavigationStack { CoachKeyView() }
            }
            // Gespeichert wird bei neuen Nachrichten und am Ende einer Antwort, nicht bei jedem Wort.
            .onChange(of: model.messages.count) { _, _ in saveChat() }
            .onChange(of: model.phase) { _, phase in
                if phase == .idle { saveChat() }
                if phase == .idle && voice.isActive { speakLastReply() }
            }
            .onAppear {
                keyConfigured = CoachProviders.hasConfiguredKey
                if !hub.isSample {
                    let personal = CoachMemory.personal(hub: hub, sessions: sessions)
                    Task { await CoachBriefing.schedule(personal: personal) }
                }
                cameFrom = app.selectedTab
                voice.onUtterance = { send($0) }
                consumeReview()
                if hub.isSample && model.messages.isEmpty {
                    let example = "Wann soll ich ins Bett?"
                    model.messages = [
                        ChatMessage(role: .user, text: example, localOnly: true),
                        ChatMessage(role: .coach, text: CoachEngine.localAnswer(to: example, context), localOnly: true)
                    ]
                }
                consumePrompt()
            }
            .onDisappear {
                voice.end()
                model.cancel(question: lastQuestionID)
                saveChat()
            }
            // Widerruf bricht eine laufende Anfrage sofort ab (Codex R-02-15).
            .onChange(of: externalConsent) { _, allowed in
                if !allowed { photoConsent = false; endOnlineSession() }
            }
            // Trennen von Google oder Wechsel zu Beispieldaten beendet die laufende Online-Anfrage
            // und sperrt den bisherigen Verlauf für weitere Anfragen (K-03-13).
            .onChange(of: hub.isSample) { _, _ in endOnlineSession() }
            .onChange(of: hub.google) { _, new in
                if case .connected = new { return }
                endOnlineSession()
            }
            .confirmationDialog("Frage an den Online-Coach senden?", isPresented: Binding(get: { pendingConsentText != nil }, set: { if !$0 { pendingConsentText = nil } }), titleVisibility: .visible) {
                Button("Senden und merken") {
                    externalConsent = true
                    if !attachments.isEmpty { photoConsent = true }
                    if let t = pendingConsentText { pendingConsentText = nil; send(t) }
                }
                Button("Nur lokal antworten") {
                    if let t = pendingConsentText {
                        pendingConsentText = nil
                        answerLocally(t)
                    }
                }
                Button("Abbrechen", role: .cancel) {
                    pendingConsentText = nil
                    voice.replyEnded()
                }
            } message: {
                Text(consentMessage(for: pendingConsentText ?? ""))
            }
            .alert("Anruf beendet", isPresented: Binding(get: { voice.endNotice != nil }, set: { if !$0 { voice.endNotice = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(voice.endNotice ?? "")
            }
            .alert("Mikrofon oder Spracherkennung nicht erlaubt", isPresented: $showVoiceDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Erlaube beides in den iOS-Einstellungen unter Health, um mit dem Coach zu sprechen.")
            }
            .formaHaptic(.success, trigger: savedEntries)
            .onChange(of: app.coachPrompt) { _, _ in consumePrompt() }
            .onChange(of: app.requestedReview) { _, _ in consumeReview() }
        }
    }

    // MARK: Orb

    /// Zustand der Kugel oben: Schreibt der Coach, „spricht“ sie; sonst ruht sie.
    private var orbRim: Color? { context.recoveryAvailable ? Theme.recovery(context.scores.recovery) : nil }

    private var orbState: CoachCallState {
        if let preview = CoachCallState.preview() { return preview }
        return switch model.phase {
        case .idle: .off
        case .thinking: .thinking
        case .streaming: .speaking
        }
    }

    /// Groß vor der ersten Frage, klein im Gespräch. Antippen ruft den Coach an.
    private var orbHeader: some View {
        Button { startCall() } label: {
            CoachOrb(state: orbState, size: model.messages.isEmpty ? 150 : 84, lastWordAt: nil, reactedAt: nil, rim: orbRim)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .coachOrbStyleMenu()
        .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: model.messages.isEmpty)
        .accessibilityLabel("Coach anrufen")
        .accessibilityIdentifier("coach.orb")
    }

    private func startCall() {
        inputFocused = false
        Task {
            await voice.start()
            showVoiceDenied = voice.deniedAccess
        }
    }

    // MARK: Eingabe

    private var composer: some View {
        CoachComposer(
            input: $input, attachments: $attachments, photosLoading: $photosLoading, focus: $inputFocused,
            isBusy: model.isBusy, onSend: { send(input) }, onStop: { model.cancel(question: lastQuestionID) },
            onVoice: startCall)
    }

    /// Rückblick aus dem Dock-„+“: wie die getippte Bitte, lokal.
    private func consumeReview() {
        guard let span = app.requestedReview else { return }
        app.requestedReview = nil
        send(span.question)
    }

    private func consumePrompt() {
        guard let prompt = app.coachPrompt else { return }
        app.coachPrompt = nil
        model.messages.append(ChatMessage(role: .coach, text: prompt, localOnly: true))
        model.messages.append(ChatMessage(role: .coach, text: CoachEngine.localAnswer(to: app.coachTopic, context), localOnly: true))
    }

    // MARK: Verlauf

    private func saveChat() {
        guard !hub.isSample else { return }
        currentChat = CoachChat.sync(model.messages, into: currentChat, in: modelContext)
    }

    private func newChat() {
        endOnlineSession()
        CoachProviders.invalidateConversation()
        model.reset()
        messagePhotos = [:]
        attachments = []
        currentChat = nil
    }

    private func openChat(_ chat: CoachChat) {
        endOnlineSession()
        // Neue Gesprächskennung: Der Verlauf des geöffneten Chats gilt für die nächsten Fragen, nichts Älteres mischt sich ein.
        CoachProviders.invalidateConversation()
        messagePhotos = [:]
        attachments = []
        currentChat = chat
        model.reset(to: chat.restoredMessages)
    }

    private func deleteChat(_ chat: CoachChat) {
        let wasOpen = chat === currentChat
        modelContext.delete(chat)
        try? modelContext.save()
        if wasOpen { newChat() }
    }

    // MARK: Einträge

    private func saveEntry(_ entry: QuickEntry) {
        entry.save(in: modelContext, widgetSync: !app.isDemo)
        pendingEntry = nil
        savedEntries += 1
        model.messages.append(ChatMessage(role: .coach, text: "Eingetragen: \(entry.summary).", localOnly: true))
    }

    /// „Ändern“ öffnet das passende Blatt. Es liegt unter dem Coach, darum erst nach dem Schließen.
    private func changeEntry(_ entry: QuickEntry) {
        pendingEntry = nil
        let app = app // vor dem Schließen festhalten, die Umgebung ist danach nicht sicher
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            if let action = entry.action { app.requestedAction = action }
        }
    }

    // MARK: Senden

    /// Bricht eine laufende Online-Anfrage ab. Alle bisherigen Nachrichten bleiben auf dem iPhone
    /// und gehen in keiner späteren Anfrage mehr mit.
    private func endOnlineSession() {
        model.cancel(question: lastQuestionID)
        for index in model.messages.indices { model.messages[index].localOnly = true }
    }

    /// Wie viele frühere Online-Nachrichten der nächste Versand mitnimmt (Obergrenze steht in `CoachProviders`).
    private var historyCountForNextRequest: Int {
        let current = CoachProviders.conversationID
        return min(11, model.messages.filter {
            $0.conversationID == current && !$0.localOnly && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count)
    }

    /// Tageswerte plus persönlicher Kontext (Profil, Ziele, Trends, gemerkte Fakten). Mit Beispieldaten ist der Kontext leer.
    private func fullContext() -> CoachEngine.Context {
        var c = context
        c.personal = CoachMemory.personal(hub: hub, sessions: sessions)
        return c
    }

    /// Merkt Aussagen wie „Ich vertrage keine Laktose“ und liefert den Hinweis für den Chat.
    private func rememberNote(for text: String) -> String? {
        guard !hub.isSample else { return nil }
        return CoachMemory.rememberFacts(in: text, store: .standard).saved.first.map { "Gemerkt: \($0)" }
    }

    /// Sofortige Antwort ohne Strom (Notizen, Merk-dir): im Sprachmodus wird sie trotzdem vorgelesen.
    private func appendInstant(_ text: String) {
        let reply = ChatMessage(role: .coach, text: text, localOnly: true)
        model.messages.append(reply)
        if voice.isActive { voice.speak(reply.text) }
    }

    private func speakLastReply() {
        let reply = spokenReplyID.flatMap { id in model.messages.last { $0.id == id } } ?? model.lastReply
        if let reply, reply.role == .coach, model.messages.suffix(2).contains(where: { $0.id == reply.id }) {
            voice.speak(reply.text)
        } else {
            voice.replyEnded()
        }
    }

    /// Nur lokal antworten: Frage und Antwort bleiben auf dem iPhone. Fotos kann der lokale Coach nicht ansehen.
    private func answerLocally(_ text: String) {
        let photos = attachments
        let question = ChatMessage(role: .user, text: text, localOnly: true)
        model.messages.append(question)
        let note = rememberNote(for: text)
        var answer = CoachEngine.localAnswer(to: text, fullContext())
        if !photos.isEmpty {
            messagePhotos[question.id] = photos.map(\.forChat)
            attachments = []
            answer = "Fotos sehe ich nur im Online-Coach. Hier kann ich nur zu deinen Werten antworten.\n\n" + answer
        }
        streamLocal(answer + (note.map { "\n\n" + $0 } ?? ""), to: question)
    }

    private func streamLocal(_ answer: String, to question: ChatMessage, proof: [CoachEvidence.Line] = []) {
        lastQuestionID = question.id
        model.respond(to: question.id, from: PacedCoachReplySource.stream(answer), localOnly: true, fallback: { answer },
                      onFinish: { reply in evidence[reply.id] = proof; spokenReplyID = reply.id })
    }

    /// Dialogtext: wer bekommt was, wann OpenAI übernimmt (Gegenprüfung 01, Punkt 4).
    private func consentMessage(for question: String) -> String {
        let fields = CoachEngine.transmittedFields(for: question, context)
        let values = fields.isEmpty
            ? "Für diese Frage gehen keine Tageswerte mit."
            : "Dazu diese Tageswerte: \(fields.joined(separator: ", "))."
        let personal = hub.isSample ? "" : " Dazu kommt dein persönlicher Kontext: Profil (Alter, Geschlecht, Gewicht, Größe), Ziele, Mittelwerte der letzten 7 Tage, Gewohnheiten der letzten 8 Wochen, die Erholungs-Prognose für morgen, letzte Trainings und was der Coach sich gemerkt hat."
        let photos = attachments.isEmpty
            ? ""
            : " Außerdem \(attachments.count == 1 ? "dein Foto" : "deine \(attachments.count) Fotos")."
        let earlier = historyCountForNextRequest
        let history = earlier == 0
            ? "Es gibt noch keinen früheren Online-Chat."
            : "Mitgeschickt \(earlier == 1 ? "wird deine letzte Nachricht" : "werden die letzten \(earlier) Nachrichten") aus dem Online-Chat, auch mit darin genannten Werten."
        return """
        Gesendet wird deine Frage. \(history) \(values)\(personal)\(photos)

        Empfänger ist Anthropic. Antwortet Anthropic nicht rechtzeitig oder unbrauchbar, bekommt OpenAI dieselben Daten und antwortet stattdessen. Ist nur ein OpenAI-Schlüssel hinterlegt, geht alles direkt an OpenAI. Frühere Fotos bleiben in deinem Chat.

        Widerrufen kannst du das im Profil unter den Einstellungen.
        """
    }

    private func send(_ raw: String) {
        let typed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000))
        let photos = attachments
        guard !typed.isEmpty || !photos.isEmpty, !model.isBusy, !photosLoading else { return }
        let text = typed.isEmpty ? "Schau dir das bitte an." : typed
        reviewSpan = nil
        // Rückblick, Löschen und Rückfragen sind Bitten an die App: lokal, nichts wird gesendet.
        if photos.isEmpty {
            let delete = CoachDelete.request(text)
            let span = PeriodReview.request(text)
            let ask = CoachClarify.question(for: text)
            if delete.isDelete || span != nil || ask != nil {
                input = ""
                pendingEntry = nil
                pendingDelete = nil
                reviewSpan = span
                model.messages.append(ChatMessage(role: .user, text: text, localOnly: true))
                if delete.isDelete {
                    if let target = delete.target { pendingDelete = target } else { appendInstant(CoachDelete.clarification) }
                } else if let ask {
                    appendInstant(ask)
                }
                return
            }
        }
        // „Wasser 500“, „Gewicht 82,4“, „Kaffee“: ein Eintrag, kein Gespräch. Erst nach „Speichern“ wird er eingetragen.
        if photos.isEmpty, let entry = QuickEntry.parse(text) {
            input = ""
            pendingEntry = nil
            model.messages.append(ChatMessage(role: .user, text: text, localOnly: true))
            pendingEntry = entry
            if voice.isActive { voice.speak("Soll ich \(entry.summary) eintragen?") }
            return
        }
        // „Merk dir: …“ ist eine Bitte an die App, keine Frage: lokal speichern, nichts senden.
        if photos.isEmpty, !hub.isSample, CoachMemory.extractFacts(from: text).explicit {
            input = ""
            model.messages.append(ChatMessage(role: .user, text: text, localOnly: true))
            let saved = CoachMemory.rememberFacts(in: text, store: .standard).saved
            appendInstant(saved.first.map { "Gemerkt: \($0)\nLöschen kannst du es oben unter Verlauf." } ?? "Das wusste ich schon.")
            return
        }
        if hasKey && (!externalConsent || (!photos.isEmpty && !photoConsent)) {
            input = ""
            pendingConsentText = text
            return
        }
        input = ""
        let note = rememberNote(for: text)
        let ctx = fullContext()
        let external = online
        let question = ChatMessage(role: .user, text: text, localOnly: !external)
        model.messages.append(question)
        if !photos.isEmpty {
            messagePhotos[question.id] = photos.map(\.forChat)
            attachments = []
        }
        guard external else {
            var answer = CoachEngine.localAnswer(to: text, ctx)
            if !photos.isEmpty { answer = "Fotos sehe ich nur im Online-Coach. Hier kann ich nur zu deinen Werten antworten.\n\n" + answer }
            // Einmal pro Chat: sagen, was fehlt, mit dem einen nächsten Schritt (keine tote Antwort).
            if !setupHinted, let hint = CoachSetup.hint(setupStep) {
                setupHinted = true
                answer += "\n\n" + hint
            }
            streamLocal(answer + (note.map { "\n\n" + $0 } ?? ""), to: question,
                        proof: CoachEvidence.lines(from: CoachEngine.contextSummary(ctx, for: text)))
            return
        }
        lastQuestionID = question.id
        let request = CoachReplyRequest(
            question: text, history: model.messages,
            // Nur die Tageswerte, die zur Frage gehören – genau die, die der Dialog genannt hat.
            context: CoachEngine.contextSummary(ctx, for: text),
            // Profil, Ziele, Trends und gemerkte Fakten; mit Beispieldaten leer. Der Dialog nennt, was mitgeht.
            personal: [contextOn ? CoachContextChip.hint(for: cameFrom) : "", ctx.personal.contextBlock(isSample: ctx.isSample)]
                .filter { !$0.isEmpty }.joined(separator: "\n"), images: photos.map(\.jpeg))
        model.respond(
            to: question.id, from: LiveCoachReplySource().reply(to: request), localOnly: false,
            fallback: {
                CoachEngine.localAnswer(to: text, ctx) + "\n\n(Der Online-Coach ist gerade nicht erreichbar, das war die lokale Antwort.)"
                    + (note.map { "\n\n" + $0 } ?? "")
            },
            onFinish: { reply in
                evidence[reply.id] = CoachEvidence.lines(from: request.context)
                spokenReplyID = reply.id
                if let note { model.messages.append(ChatMessage(role: .coach, text: note, localOnly: true)) }
            })
    }
}
