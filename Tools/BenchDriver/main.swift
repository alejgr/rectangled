import Darwin
import Foundation
import RectangledPlatform

func run() throws -> Int32 {
    let files = FileManager.default
    let home = files.temporaryDirectory.appendingPathComponent("rectangled-bench-" + UUID().uuidString)
    try files.createDirectory(at: home, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: home) }
    return Daemon.run(environment: [:], home: home, requiresAccessibility: false)
}

do {
    exit(try run())
} catch {
    fputs("Unable to start the benchmark: \(error)\n", stderr)
    exit(EXIT_FAILURE)
}
