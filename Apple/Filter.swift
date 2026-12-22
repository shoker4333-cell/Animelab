import SwiftUI
private let voiceNames:[String:Int] = ["Дубляжная": 300, "AnimeVost": 9, "AniLibria": 2, "Dream Cast": 151, "AniDUB": 1, "JAM CLUB": 22, "FumoDub": 93, "AniMaunt": 13, "Кладбище топовых релизов": 244, "AniJoy": 240, "AniPlague": 72, "hon-kon studio": 421, "2x2": 23, "AniRise": 21, "OPRUS": 352, "Animy": 48, "MDA": 387, "ПВА ШОУ": 55, "Red Head Sound": 392, "LightFamily": 140, "Творческая студия МИР": 261, "Оканэ": 269, "VoiceLand": 329, "Anything Group": 107, "Silver AniAge": 320, "Studio Band": 29, "AniStar": 10, "SHIZA Project": 17, "OnWave": 161, "AniBaza": 270, "AniDUB Online": 243, "GrandStudio": 199, "Ушастая озвучка": 70, "DOBROVOICE": 294, "Amazing Dubbing": 33, "FreedubStudio": 183, "AniLot": 305, "AniMedia": 12, "Sergei Vasya": 63, "Jisedai": 30, "Omori": 65, "AniStar Многоголосый": 11, "AniBoom": 237, "Реанимедиа": 8, "Trina_D & Rizz_Fisher": 149, "AniLiberty": 365, "NekoVoice": 164, "Flarrow Films": 91, "Проф. CR": 68, "LE-Production": 106, "Вистерия": 257, "AniLeague": 369, "AniRimplee": 407]
struct FilterPanel:View {
    let open:(Int)->Void
    @Environment(\.dismiss) var dismiss
    @State private var year = 0; @State private var format = 0; @State private var season = 0; @State private var status = 0; @State private var voice = 0; @State private var sort = 0
    @State private var studio = ""
    @State private var results:[Show] = []
    @State private var applied:Row = [:]
    @State private var page = 0
    @State private var more = false; @State private var busy = false
    @State private var message = ""
    let all = L("Barchasi","All","Все")
    func menu(_ title:String,_ value:Binding<Int>,_ names:[String])->some View {
        Picker(title,selection:value){ForEach(names.indices,id:\.self){i in Text(names[i]).tag(i)}}
    }
    func search(_ next:Bool) async {
        guard !busy else {return}
        busy = true; message = ""
        defer {busy = false}
        if !next {
            results = []; page = 0; more = false
            applied = ["sort":sort == 2 ? 3:sort]
            if year > 0 {applied["start_year"] = year; applied["end_year"] = year}
            if voice > 0 {applied["types"] = [voice]}
            let name = studio.trimmingCharacters(in:.whitespacesAndNewlines)
            if !name.isEmpty {applied["studio"] = name}
            for (key,value) in ["season":season,"category_id":format,"status_id":status] where value != 0 {applied[key] = value}
        }
        do {
            let data = try await API.request("filter/\(page)",applied)
            results += data.rows("content").compactMap(Show.init)
            page += 1; more = page < data.number("total_page_count")
            if results.isEmpty {message = L("Topilmadi","No results","Нет результатов")}
        } catch {message = error.localizedDescription}
    }
    var body:some View {
        VStack {
            HStack {
                Text(L("Filtr","Filter","Фильтр")).font(.title2.bold())
                Spacer()
                Button(L("Yopish","Close","Закрыть")) {dismiss()}
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:14) {
                    Picker(L("Yil","Year","Год"),selection:$year) {
                        Text(all).tag(0)
                        ForEach((1960...(Calendar.current.component(.year,from:Date())+1)).reversed(),id:\.self){v in Text(String(v)).tag(v)}
                    }
                    menu(L("Format","Format","Формат"),$format,[all,L("Serial","Series","Сериал"),L("Film","Movie","Фильм")])
                    menu(L("Mavsum","Season","Сезон"),$season,[all,L("Qish","Winter","Зима"),L("Bahor","Spring","Весна"),L("Yoz","Summer","Лето"),L("Kuz","Fall","Осень")])
                    menu(L("Holat","Status","Статус"),$status,[all,L("Yakunlangan","Finished","Вышел"),"Ongoing",L("Anons","Upcoming","Анонс")])
                    TextField(L("Anime studiyasi","Anime studio","Студия анимации")+" · Studio Bind, MAPPA",text:$studio).textFieldStyle(.roundedBorder)
                    Picker(L("Tarjima studiyasi","Dub studio","Студия озвучки"),selection:$voice) {
                        Text(all).tag(0)
                        ForEach(voiceNames.keys.sorted(),id:\.self){k in Text(k).tag(voiceNames[k]!)}
                    }
                    menu(L("Saralash","Sort","Сортировка"),$sort,[L("Yangi","Newest","Новые"),L("Reyting","Rating","Рейтинг"),L("Mashhur","Popular","Популярные")])
                    HStack {
                        Button(L("Ko‘rsatish","Apply","Показать")){Task{await search(false)}}.buttonStyle(.borderedProminent)
                        Button(L("Tozalash","Reset","Сбросить")){year=0; format=0; season=0; status=0; voice=0; sort=0; studio=""; results=[]; more=false; message=""}
                    }
                    if !message.isEmpty {Text(message)}
                    ForEach(results){x in Button(x.title+" · "+x.year){open(x.id)}.multilineTextAlignment(.leading)}
                    if busy {ProgressView()}
                    else if more {Button(L("Yana","More","Ещё")){Task{await search(true)}}}
                }.pickerStyle(.menu).disabled(busy)
            }
        }.padding()
    }
}
