import Foundation

/// Liest den Antwortstrom von Anthropic (Server-Sent Events) Zeile für Zeile und liefert die Textstücke.
/// Nur `data:`-Zeilen zählen; „thinking“-Blöcke und Pings werden übergangen.
enum CoachStreamDecoder {
    enum Event: Equatable {
        case text(String)
        case done
        /// Anbieterfehler oder Ablehnung mitten im Strom.
        case failure
    }

    static func event(forLine line: String) -> Event? {
        guard line.hasPrefix("data:") else { return nil }
        let json = line.dropFirst(5).drop { $0 == " " }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(json.utf8)) else { return nil }
        switch payload.type {
        case "content_block_delta":
            guard payload.delta?.type == "text_delta", let text = payload.delta?.text, !text.isEmpty else { return nil }
            return .text(text)
        case "message_delta":
            return payload.delta?.stopReason == "refusal" ? .failure : nil
        case "message_stop":
            return .done
        case "error":
            return .failure
        default:
            return nil
        }
    }

    private struct Payload: Decodable {
        struct Delta: Decodable {
            let type: String?
            let text: String?
            let stopReason: String?

            enum CodingKeys: String, CodingKey {
                case type, text
                case stopReason = "stop_reason"
            }
        }
        let type: String
        let delta: Delta?
    }
}
