import Darwin
import Foundation
import RectangledPlatform

let process = ProcessInfo.processInfo
exit(Daemon.run(environment: process.environment, home: FileManager.default.homeDirectoryForCurrentUser))
