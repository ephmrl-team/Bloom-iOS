//
//  PhotoRequestGate.swift
//  Bloom
//

import Photos

final nonisolated class PhotoRequestGate<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private let manager: PHImageManager
    private var continuation: CheckedContinuation<Value?, Never>?
    private var requestID: PHImageRequestID = 0
    private var isCancelled = false
    private var isFinished = false

    init(manager: PHImageManager) {
        self.manager = manager
    }

    func setContinuation(_ continuation: CheckedContinuation<Value?, Never>) {
        lock.lock()
        if isCancelled {
            lock.unlock()
            continuation.resume(returning: nil)
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func setRequestID(_ id: PHImageRequestID) {
        lock.lock()
        let shouldCancel = isCancelled || isFinished
        requestID = id
        lock.unlock()
        if shouldCancel {
            manager.cancelImageRequest(id)
        }
    }

    func finish(_ value: Value?) {
        lock.lock()
        isFinished = true
        let continuation = continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume(returning: value)
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let id = requestID
        let continuation = continuation
        self.continuation = nil
        lock.unlock()
        if id != 0 {
            manager.cancelImageRequest(id)
        }
        continuation?.resume(returning: nil)
    }
}
