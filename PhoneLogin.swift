import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

struct PhoneSession {
    let key,secret,pin:String
    let deadline:Date
    let interval:Int
    init(_ row:Row) throws {
        key = row.string("key"); secret = row.string("secret"); pin = row.string("pin")
        guard !key.isEmpty,!secret.isEmpty,pin.count == 4,pin.allSatisfy({$0.isNumber}),row.number("expires_in") > 0 else {
            throw ServiceError(L("Anixart QR ma’lumotini qaytarmadi.", "QR data unavailable.", "Нет данных QR."))
        }
        deadline = Date().addingTimeInterval(Double(min(600,row.number("expires_in"))))
        interval = max(3,row.number("poll_interval"))
    }
    func image() throws -> CGImage {
        var url = URLComponents(string:"https://anixart-app.com/sign-in/qr")!
        url.percentEncodedQuery = "key="+(key.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "")
        let qr = CIFilter.qrCodeGenerator()
        qr.message = Data(url.string!.utf8)
        qr.correctionLevel = "M"
        guard let pixels = qr.outputImage else {throw ServiceError(L("QR yaratilmadi.", "QR generation failed.", "Не удалось создать QR."))}
        let code = pixels.transformed(by:CGAffineTransform(scaleX:8,y:8))
        let extent = code.extent.insetBy(dx:-32,dy:-32)
        let white = CIImage(color:.white).cropped(to:extent)
        guard let result = CIContext().createCGImage(code.composited(over:white),from:extent) else {throw ServiceError(L("QR tasvirini yaratib bo‘lmadi.", "Could not render QR code.", "Не удалось показать QR."))}
        return result
    }
}
extension Account {
    private func qrRequest(_ action:String,_ fields:[String:String]) async throws ->Row {
        var req = URLRequest(url:URL(string:"https://api-s.anixsekai.com/auth/qr/"+action)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded",forHTTPHeaderField:"Content-Type")
        let encoded = fields.map { key,value in key+"="+(value.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "") }.joined(separator:"&")
        req.httpBody = Data(encoded.utf8)
        return try await submit(req)
    }
    func beginPhoneLogin() async throws -> PhoneSession {
        try await PhoneSession(qrRequest("create",["device":"Animelab (macOS)"]))
    }
    func pollPhone(_ ticket:PhoneSession) async throws ->Int {
        guard ticket.deadline > Date(),profile == nil else {throw ServiceError(L("QR muddati tugadi.", "QR expired.", "Срок QR истёк."))}
        let row = try await qrRequest("status",["key":ticket.key,"secret":ticket.secret])
        try Task.checkCancellation()
        guard let state = row["status"] as? Int, (0...2).contains(state),profile == nil else {throw ServiceError(L("QR holati tasdiqlanmadi.", "QR status not verified.", "Статус QR не подтверждён."))}
        if state == 2 {try acceptLogin(row)}
        return state
    }
}
struct PhoneLogin:View {
    @EnvironmentObject var account:Account
    @State private var ticket:PhoneSession?
    @State private var code:CGImage?
    @State private var scanned = false
    @State private var generation = 0
    @State private var error = ""
    func begin() async {
        error = ""; scanned = false; ticket = nil; code = nil
        do {
            let session = try await account.beginPhoneLogin()
            try Task.checkCancellation()
            code = try session.image()
            ticket = session
            while !Task.isCancelled {
                try await Task.sleep(for:.seconds(session.interval))
                let state = try await account.pollPhone(session)
                if state == 2 {return}
                scanned = state == 1
            }
        } catch {
            guard !Task.isCancelled else {return}
            ticket = nil; code = nil; self.error = error.localizedDescription
        }
    }
    var body:some View {
        VStack(spacing:12) {
            Text(L("Telefonda Anixart 11 yoki yangiroq versiyasini oching. Google yoki Telegram orqali kerakli profilingizga kiring.", "Open Anixart 11 or later on your phone. Sign in via Google or Telegram.", "Откройте Anixart 11 или новее на телефоне. Войдите через Google или Telegram.")).fixedSize(horizontal:false,vertical:true)
            if let ticket,let code {
                Image(decorative:code,scale:1).resizable().interpolation(.none).frame(width:236,height:236).privacySensitive()
                Text(ticket.pin).font(.system(size:32,weight:.bold,design:.monospaced)).tracking(7).privacySensitive()
                Text(scanned ? L("Telefonda kodni kiriting va «Разрешить вход»ni bosing.", "Enter the code on your phone and tap «Разрешить вход».", "Введите код на телефоне и нажмите «Разрешить вход».") : L("QR’ni telefon kamerasi bilan o‘qing. Kodni faqat Anixart ilovasida kiriting.", "Scan with your phone camera. Enter the code only in Anixart.", "Наведите камеру телефона на QR. Введите код только в Anixart."))
                    .font(.headline).fixedSize(horizontal:false,vertical:true)
                HStack {Text(L("Qolgan vaqt", "Time remaining", "Осталось"));Text(ticket.deadline,style:.timer).monospacedDigit().frame(width:55)}.foregroundStyle(.secondary)
            } else if error.isEmpty {ProgressView().frame(height:170)}
            else {Text(error).foregroundStyle(coral).padding()}
            Button(L("Yangi QR olish", "New QR code", "Новый QR-код")) {generation += 1}.disabled(ticket == nil && error.isEmpty)
            Text(L("Mac’dagi sessiya Keychain’da saqlanadi. Tarix va kolleksiyalar Anixart bilan sinxronlanadi.", "Keychain stores your session. History and collections sync with Anixart.", "Сессия хранится в Связке ключей. История и коллекции синхронизируются с Anixart.")).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.multilineTextAlignment(.center).frame(maxWidth:.infinity).task(id:generation) {await begin()}
    }
}
