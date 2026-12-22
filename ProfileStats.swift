import SwiftUI

struct ProfileNumbers {
    struct Day { let date:Date; let count:Int }
    let episodes, minutes, friends, score:Int
    let online:Bool
    let avatars,interests:[String]
    let days:[Day]
    init(_ r:Row) {
        episodes = r.number("watched_episode_count")
        minutes = r.number("watched_time")
        friends = r.number("friend_count")
        score = r.number("rating_score")
        online = r["is_online"] as? Bool == true
        avatars = r.rows("friends_preview").prefix(3).map{$0.string("avatar")}
        interests = ["preferred_genres","preferred_audiences","preferred_themes"].map{ key in
            r.rows(key).map{$0.string("name")+" "+String($0.number("percentage"))+"%"}.joined(separator:", ")
        }
        days = r.rows("watch_dynamics").map{Day(date:Date(timeIntervalSince1970:Double($0.number("timestamp"))),count:$0.number("count"))}.sorted{$0.date < $1.date}
    }
}
#if os(macOS)
struct ProfileStats:View {
    let profile:Person
    let select:(Int)->Void
    @State private var offset = 0
    @State private var light = true
    private let colors:[Color] = [Color(red:0.42,green:0.78,blue:0.47),Color(red:0.74,green:0.42,blue:0.78),Color(red:0.39,green:0.46,blue:0.81),Color(red:1,green:0.8,blue:0.34),Color(red:1,green:0.35,blue:0.35)]
    var counts:[Int] {Array(profile.stats.dropFirst())}
    var total:Int {counts.reduce(0,+)}
    var data:ProfileNumbers {profile.numbers}
    var card:Color {light ? .white.opacity(0.86):Color(white:0.15)}
    var textColor:Color {light ? Color(white:0.12):.white}
    var secondary:Color {textColor.opacity(0.65)}
    func panel<V:View>(@ViewBuilder _ content:()->V)->some View {
        VStack(alignment:.leading,spacing:12,content:content).padding(20).frame(maxWidth:.infinity,alignment:.leading).background(card,in:RoundedRectangle(cornerRadius:20))
    }
    var identity:some View {
        VStack(spacing:9) {
            Art(link:profile.avatar).frame(width:104,height:104).clipShape(Circle()).overlay(Circle().stroke(.white,lineWidth:5))
                .overlay(alignment:.bottomTrailing) {
                    if data.online {Circle().fill(.green).frame(width:17,height:17).overlay(Circle().stroke(.white,lineWidth:3)).padding(5)}
                }
            Text(profile.name).font(.system(size:26,weight:.bold))
            HStack {
                Text(String(data.score)).font(.headline).foregroundStyle(light ? Color(red:0.17,green:0.48,blue:0.23):.green).padding(.horizontal,9).padding(.vertical,3).overlay(RoundedRectangle(cornerRadius:6).stroke(.green.opacity(0.6)))
                Text("Anixart  ·  #"+String(profile.id)).foregroundStyle(secondary)
            }
            if !profile.status.isEmpty {Text(profile.status).font(.title3).lineLimit(2)}
            HStack {
                HStack(spacing:-8) {
                    ForEach(data.avatars.indices,id:\.self) { i in Art(link:data.avatars[i]).frame(width:27,height:27).clipShape(Circle()).overlay(Circle().stroke(.white,lineWidth:2)) }
                }
                Text(L("\(data.friends) do‘st", "\(data.friends) friends", "Друзей \(data.friends)")).font(.headline)
            }
        }.frame(maxWidth:.infinity).padding(.bottom,15).background(card.clipShape(RoundedRectangle(cornerRadius:24)).padding(.top,50))
    }
    var gauge:some View {
        ZStack(alignment:.bottom) {
            Canvas { ctx,size in
                let p = CGPoint(x:size.width/2,y:size.height-10)
                let r = min(size.width/2-12,size.height-22)
                let indices = counts.indices.filter{counts[$0]>0}
                let delta = 0.158
                let free = Double.pi-delta*Double(max(0,indices.count-1))
                var angle = Double.pi
                for i in indices {
                    let span = free*Double(counts[i])/Double(max(total,1))
                    var path = Path()
                    path.addArc(center:p,radius:r,startAngle:.radians(angle),endAngle:.radians(angle+span),clockwise:false)
                    ctx.stroke(path,with:.color(colors[i]),style:StrokeStyle(lineWidth:15,lineCap:.round))
                    angle += span+delta
                }
            }.frame(height:145)
            VStack(spacing:2) {
                Text("\(total)").font(.system(size:36,weight:.bold,design:.rounded))
                Text("anime").foregroundStyle(secondary)
            }.padding(.bottom,7)
        }
    }
    var listPanel:some View {
        panel {
            Text(L("Ro‘yxatlar", "Lists", "Списки")).font(.title2.bold())
            gauge
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12) {
                ForEach(counts.indices,id:\.self) {i in
                    Button {select(i+4)} label:{
                        HStack(spacing:7) {
                            Circle().fill(colors[i]).frame(width:10,height:10)
                            Text(Extras.names[i]).foregroundStyle(secondary)
                            Text("\(counts[i])").bold()
                            Spacer()
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    func metric(_ number:String,_ name:String)->some View {
        panel {
            Text(number).font(.system(size:24,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.7)
            Text(name).foregroundStyle(secondary)
        }
    }
    var chart:some View {
        let all = data.days
        let end = max(0,all.count-offset)
        let days = Array(all[max(0,end-10)..<end])
        let highest = max(1,days.map(\.count).max() ?? 1)
        return panel {
            HStack {
                Text(L("Kunlik ko‘rishlar", "Daily views", "Динамика просмотра")).font(.title2.bold())
                Spacer()
                if let first = days.first { Text(first.date,format:.dateTime.year()).foregroundStyle(secondary) }
                Button {offset += 10} label:{Image(systemName:"chevron.left").padding(6)}.disabled(end<=10)
                Button {offset = max(0,offset-10)} label:{Image(systemName:"chevron.right").padding(6)}.disabled(offset == 0)
            }.buttonStyle(.plain)
            if days.isEmpty { Text(L("Hozircha ma’lumot yo‘q", "No data yet", "Пока нет данных")).foregroundStyle(secondary) }
            else {
                HStack(alignment:.bottom,spacing:6) {
                    ForEach(days.indices,id:\.self) { i in
                        let day = days[i]
                        VStack(spacing:5) {
                            Spacer(minLength:0)
                            Text("\(day.count)").font(.headline)
                            RoundedRectangle(cornerRadius:5).fill(Color(red:0.94,green:0.29,blue:0.38))
                                .frame(maxWidth:35).frame(height:max(4,100*CGFloat(day.count)/CGFloat(highest)))
                            Text(day.date,format:.dateTime.day(.twoDigits).month(.twoDigits)).font(.caption.monospacedDigit()).foregroundStyle(secondary)
                        }.frame(maxWidth:.infinity).help(day.date.formatted(date:.long,time:.omitted))
                    }
                }.frame(height:150)
            }
        }
    }
    var body:some View {
        HStack(alignment:.top,spacing:14) {
            VStack(spacing:12) {
                identity
                listPanel
            }.frame(width:370)
            VStack(spacing:12) {
                HStack {
                    Text(L("Statistika", "Statistics", "Статистика")).font(.title.bold())
                    Spacer()
                    Button {light.toggle()} label:{Image(systemName:light ? "moon.fill":"sun.max.fill").padding(8)}.buttonStyle(.plain).help(L("Ko‘rinishni almashtirish", "Switch appearance", "Сменить тему"))
                }
                HStack(spacing:12) {
                    metric(data.episodes.formatted(.number.grouping(.automatic)),L("ko‘rilgan qism", "episodes watched", "серий просмотрено"))
                    metric(L("≈ \(data.minutes/1440) kun \(data.minutes%1440/60) soat", "≈ \(data.minutes/1440) d \(data.minutes%1440/60) h", "≈ \(data.minutes/1440) дн. \(data.minutes%1440/60) ч"),L("ko‘rish vaqti", "watch time", "время просмотра"))
                }
                panel {
                    ForEach(0..<3,id:\.self) {i in
                        VStack(alignment:.leading,spacing:3) {
                            Text([L("Janrlar", "Genres", "Жанры"),L("Auditoriya", "Audience", "Аудитория"),L("Mavzu", "Theme", "Тематика")][i]).foregroundStyle(secondary)
                            Text(data.interests[i].isEmpty ? "—":data.interests[i]).font(.system(size:15,weight:.medium))
                        }
                    }
                }
                chart
            }
        }.foregroundStyle(textColor).padding(18).background(LinearGradient(colors:light ? [Color(red:0.98,green:0.91,blue:0.83),Color(red:0.97,green:0.94,blue:0.94),Color(red:0.98,green:0.86,blue:0.87)]:[Color(white:0.20),Color(white:0.11)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:26))
    }
}

#endif
