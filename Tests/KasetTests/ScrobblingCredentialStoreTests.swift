import Testing
@testable import Kaset

#if DEBUG
    @MainActor
    struct ScrobblingCredentialStoreTests {
        @Test func debugCredentialsAreMemoryOnly() throws {
            let store = KeychainCredentialStore()
            try store.set("debug-test-session", for: .lastFMSessionKey)
            #expect(store.value(for: .lastFMSessionKey) == "debug-test-session")
            #expect(KeychainCredentialStore().value(for: .lastFMSessionKey) == nil)
            store.remove(.lastFMSessionKey)
            #expect(store.value(for: .lastFMSessionKey) == nil)
        }
    }
#endif
