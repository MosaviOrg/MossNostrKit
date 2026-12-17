import Foundation

extension Encodable {
    /// use JSONEncoder encode the dictionary to json string, if failed return nil
    /// - Returns:
    func toJsonString() -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]

        guard let jsonData = try? encoder.encode(self) else {
            return nil
        }

        let jsonString = String(data: jsonData, encoding: .utf8)
        return jsonString
    }
}
