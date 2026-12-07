import Foundation

public enum BackendResources {
    public static var directoryURL: URL {
        Bundle.module.resourceURL ?? Bundle.module.bundleURL
    }
}
