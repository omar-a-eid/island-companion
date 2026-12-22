import Foundation

struct MCPTool: Sendable {
    let name: String
    let title: String
    let description: String
    var properties: [String: JSONValue] = [:]
    var required: [String] = []
    var isReadOnly = false

    fileprivate var json: JSONValue {
        [
            "name": .string(name), "title": .string(title), "description": .string(description),
            "inputSchema": ["type": "object", "properties": .object(properties), "required": .array(required.map(JSONValue.string)), "additionalProperties": false],
            "annotations": ["readOnlyHint": .bool(isReadOnly), "destructiveHint": false, "openWorldHint": false],
        ]
    }
}

/// The tools part of the Model Context Protocol, for clients before and after its 2026-07-28 revision, which dropped the handshake.
/// https://modelcontextprotocol.io/specification/2026-07-28
struct MCPServer: Sendable {
    static let modern = "2026-07-28"
    static let legacy = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    private static let info: JSONValue = ["name": "island-companion", "title": "Island Companion", "version": .string(version)]
    private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    private static let versionKey = "io.modelcontextprotocol/protocolVersion"

    let instructions: String
    let tools: [MCPTool]
    let call: @Sendable (_ name: String, _ arguments: JSONValue) async throws -> JSONValue

    private struct Failure: Error {
        let code: Int, message: String
        var data: JSONValue?
    }

    /// The reply to one line, or nothing for a notification.
    func reply(to line: Data) async -> Data? {
        guard let message = try? JSONDecoder().decode(JSONValue.self, from: line) else {
            return encode(["jsonrpc": "2.0", "id": .null, "error": ["code": -32700, "message": "Invalid JSON"]])
        }
        guard let id = message["id"], let method = message["method"]?.text else { return nil }
        do {
            return encode(["jsonrpc": "2.0", "id": id, "result": try await result(method, message["params"] ?? [:])])
        } catch let failure as Failure {
            var error: [String: JSONValue] = ["code": .number(Double(failure.code)), "message": .string(failure.message)]
            error["data"] = failure.data
            return encode(["jsonrpc": "2.0", "id": id, "error": .object(error)])
        } catch {
            return encode(["jsonrpc": "2.0", "id": id, "error": ["code": -32603, "message": "Internal error"]])
        }
    }

    private func result(_ method: String, _ params: JSONValue) async throws -> JSONValue {
        if let asked = params["_meta"]?[Self.versionKey]?.text, asked != Self.modern {
            throw Failure(code: -32022, message: "Unsupported protocol version", data: ["supported": .array([.string(Self.modern)]), "requested": .string(asked)])
        }
        switch method {
        case "initialize":
            let asked = params["protocolVersion"]?.text ?? ""
            return [
                "protocolVersion": .string(Self.legacy.contains(asked) ? asked : Self.legacy[0]), "capabilities": ["tools": [:]],
                "serverInfo": Self.info, "instructions": .string(instructions),
            ]
        case "server/discover":
            return [
                "resultType": "complete", "supportedVersions": .array([.string(Self.modern)]), "capabilities": ["tools": [:]], "instructions": .string(instructions),
                "_meta": ["io.modelcontextprotocol/serverInfo": Self.info], "ttlMs": 3_600_000, "cacheScope": "private",
            ]
        case "ping": return [:]
        case "tools/list": return ["resultType": "complete", "tools": .array(tools.map(\.json)), "ttlMs": 3_600_000, "cacheScope": "private"]
        case "tools/call":
            guard let name = params["name"]?.text, tools.contains(where: { $0.name == name }) else { throw Failure(code: -32602, message: "Unknown tool") }
            do {
                return content(try await call(name, params["arguments"] ?? [:]), isError: false)
            } catch let error as ToolError {
                return content(.string(error.message), isError: true)
            } catch is DecodingError {
                return content("The arguments do not match the tool's schema.", isError: true)
            }
        default: throw Failure(code: -32601, message: "Unknown method")
        }
    }

    private func content(_ value: JSONValue, isError: Bool) -> JSONValue {
        let text = value.text ?? encode(value).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return ["resultType": "complete", "content": [["type": "text", "text": .string(text)]], "isError": .bool(isError)]
    }

    private func encode(_ value: JSONValue) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(value)
    }
}

/// Something the assistant can read and act on.
struct ToolError: Error { let message: String }
