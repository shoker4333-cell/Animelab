import Foundation
import Security

enum SessionStore {
    static let query:[String:Any] = [kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:(Bundle.main.bundleIdentifier ?? "app.animelab.mac") + ".session",kSecAttrAccount as String:"current"]
    static func save(_ id:Int,_ token:String) -> Bool {
        let data = Data("\(id):\(token)".utf8)
        var values = query
        values[kSecValueData as String] = data
        values[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let result = SecItemAdd(values as CFDictionary,nil)
        if result == errSecDuplicateItem {
            return SecItemUpdate(query as CFDictionary,[kSecValueData as String:data] as CFDictionary) == errSecSuccess
        }
        return result == errSecSuccess
    }
    static func read()->(Int,String)? {
        var values = query
        values[kSecReturnData as String] = true
        var out:CFTypeRef?
        guard SecItemCopyMatching(values as CFDictionary,&out) == errSecSuccess, let data = out as? Data else {return nil}
        let pair = String(decoding:data,as:UTF8.self).split(separator:":",maxSplits:1)
        guard pair.count == 2,let id = Int(pair[0]) else {return nil}
        return (id,String(pair[1]))
    }
    static func remove()->Bool {
        let result = SecItemDelete(query as CFDictionary)
        return result == errSecSuccess || result == errSecItemNotFound
    }
}
