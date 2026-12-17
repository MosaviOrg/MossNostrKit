import Foundation

enum JSONError: Error {
    case invalidJSON
    case invalidString
}

extension Collection {

    /// Convert a collection to a string.
    /// If an error happened, It would return nil.
    public var jsonString: String? {
        switch self {
        case let str as String:
            return str
        case _ as [Any]:
            return try? getJSONString()
        case _ as [AnyHashable: Any]:
            return try? getJSONString()
        default:
            return nil
        }
    }

    /// Convert a collection to a string
    /// - Parameter prettyPrinted: Like JSONSerialization.WritingOptions
    /// - Returns: A string
    public func getJSONString(prettyPrinted: Bool = false) throws -> String {
        guard JSONSerialization.isValidJSONObject(self) else {
            throw JSONError.invalidJSON
        }
        var options = JSONSerialization.WritingOptions()
        if prettyPrinted {
            options.insert(.prettyPrinted)
        }
        let jsonData = try JSONSerialization.data(withJSONObject: self, options: options)
        guard let jsonString = String(data: jsonData, encoding: .utf8) else {
            throw JSONError.invalidString
        }
        return jsonString
    }
}
