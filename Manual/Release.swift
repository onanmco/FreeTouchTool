import CryptoKit
import Foundation

let bundleID = "local.freetouchtool.FreeTouchTool"

struct GuideError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private func execute(_ command: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(filePath: command)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw GuideError(message: "Release check failed in \(command). Run make package again.")
    }
}

func inspect(_ app: URL) throws -> Build {
    let pin = try String(contentsOf: support.appending(path: "signing.sha1"), encoding: .utf8)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard pin.count == 40 && pin.allSatisfy(\.isHexDigit) else {
        throw GuideError(message: "The signing certificate fingerprint is invalid.")
    }
    try execute("/usr/bin/codesign", ["--verify", "--strict",
        "-R=identifier \"\(bundleID)\" and certificate leaf = H\"\(pin)\"", app.path])
    let data = try Data(contentsOf: app.appending(path: "Contents/MacOS/FreeTouchTool"))
    let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    guard let bundle = Bundle(url: app),
          let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String,
          let number = bundle.infoDictionary?["CFBundleVersion"] as? String else {
        throw GuideError(message: "Missing application version.")
    }
    return Build(version: "\(version) (\(number))", fingerprint: hash, certificate: pin, path: app.path)
}

func release(in directory: URL) throws -> Build {
    let files = FileManager.default
    let scratch = directory.appending(path: UUID().uuidString)
    try files.createDirectory(at: scratch, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: scratch) }
    let name = "FreeTouchTool.app"
    try execute("/usr/bin/ditto", ["-xk", directory.appending(path: "FreeTouchTool.zip").path, scratch.path])
    let extracted = scratch.appending(path: name)
    let expected = try inspect(directory.appending(path: name))
    let candidate = try inspect(extracted)
    guard expected.fingerprint == candidate.fingerprint, expected.version == candidate.version else {
        throw GuideError(message: "The ZIP differs from the tested build.")
    }
    let installed = URL(filePath: "/Applications/FreeTouchTool.app")
    if let copy = try? inspect(installed), copy.fingerprint == candidate.fingerprint,
       copy.version == candidate.version { return copy }
    let folder = directory.appending(path: "Manual/\(candidate.fingerprint)")
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    let app = folder.appending(path: name)
    if !files.fileExists(atPath: app.path) { try files.moveItem(at: extracted, to: app) }
    let copy = try inspect(app)
    guard copy.fingerprint == candidate.fingerprint, copy.version == candidate.version else {
        throw GuideError(message: "The extracted app changed. Move it aside and retry.")
    }
    return copy
}
