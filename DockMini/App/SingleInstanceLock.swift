import Darwin
import Foundation

final class SingleInstanceLock {
    enum AcquisitionResult: Equatable {
        case acquired
        case alreadyRunning
        case failed(Int32)
    }

    private let lockURL: URL
    private let processIdentifier: Int32
    private var fileDescriptor: Int32 = -1

    init(lockURL: URL? = nil, processIdentifier: Int32 = Int32(ProcessInfo.processInfo.processIdentifier)) {
        let identifier = Bundle.main.bundleIdentifier ?? "com.dockmini.app"
        self.lockURL = lockURL ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("\(identifier).instance.lock")
        self.processIdentifier = processIdentifier
    }

    func acquire() -> AcquisitionResult {
        if fileDescriptor >= 0 {
            return .acquired
        }

        let descriptor = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            return .failed(errno)
        }

        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let errorCode = errno
            close(descriptor)
            return (errorCode == EWOULDBLOCK || errorCode == EAGAIN) ? .alreadyRunning : .failed(errorCode)
        }

        guard ftruncate(descriptor, 0) == 0 else {
            let errorCode = errno
            flock(descriptor, LOCK_UN)
            close(descriptor)
            return .failed(errorCode)
        }
        let processIDContents = Data("\(processIdentifier)\n".utf8)
        let writeResult = processIDContents.withUnsafeBytes { buffer in
            Darwin.write(descriptor, buffer.baseAddress, buffer.count)
        }
        guard writeResult == processIDContents.count else {
            let errorCode = errno == 0 ? EIO : errno
            flock(descriptor, LOCK_UN)
            close(descriptor)
            return .failed(errorCode)
        }

        fileDescriptor = descriptor
        return .acquired
    }

    func release() {
        guard fileDescriptor >= 0 else { return }
        flock(fileDescriptor, LOCK_UN)
        close(fileDescriptor)
        fileDescriptor = -1
    }

    deinit {
        release()
    }
}
