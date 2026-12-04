#if DEBUG
    import Foundation

    struct DebugMemory {
        let totalBytes: UInt64
        let goMemory: BloomRootMemory

        var totalMB: Double {
            totalBytes.megabytes
        }

        var appMinMB: Double {
            appMinBytes.megabytes
        }

        var appMaxMB: Double {
            appMaxBytes.megabytes
        }

        var goMinMB: Double {
            goMinBytes.megabytes
        }

        var goMaxMB: Double {
            goMaxBytes.megabytes
        }

        var goLiveMB: Double {
            goMemory.heapAlloc.megabytes
        }

        var goIdleMB: Double {
            goIdleBytes.megabytes
        }

        var goSysMB: Double {
            goMemory.sys.megabytes
        }

        var verdict: String {
            if appMinBytes > goMaxBytes {
                return "app bigger"
            }
            if goMinBytes > appMaxBytes {
                return "go bigger"
            }
            return "overlap"
        }

        private var goMinBytes: UInt64 {
            min(goMemory.heapAlloc, totalBytes)
        }

        private var goMaxBytes: UInt64 {
            min(goMemory.sys, totalBytes)
        }

        private var appMinBytes: UInt64 {
            totalBytes > goMaxBytes ? totalBytes - goMaxBytes : 0
        }

        private var appMaxBytes: UInt64 {
            totalBytes > goMinBytes ? totalBytes - goMinBytes : 0
        }

        private var goIdleBytes: UInt64 {
            goMemory.heapIdle > goMemory.heapReleased ? goMemory.heapIdle - goMemory.heapReleased : 0
        }
    }

    private extension UInt64 {
        var megabytes: Double {
            Double(self) / 1_048_576
        }
    }
#endif
