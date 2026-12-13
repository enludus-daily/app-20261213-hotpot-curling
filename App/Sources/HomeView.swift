import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if sizeClass == .regular {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) {
                                dailyCard
                                stats
                            }
                            dishGrid
                        }
                    } else {
                        dailyCard
                        stats
                        dishGrid
                    }
                    pantryLink
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: 980)
                .frame(maxWidth: .infinity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            continueBar
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("なべカーリング")
                    .font(Theme.title(34))
                    .foregroundStyle(Theme.rice)
                Text("具をすべらせて、鍋のまんなかへ")
                    .font(Theme.body)
                    .foregroundStyle(Theme.frost)
            }
            Spacer()
            Button {
                app.showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.rice)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.panelHigh))
            }
            .accessibilityLabel(Text("設定"))
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, 8)
    }

    private var dailyCard: some View {
        let dish = app.dailyDish
        let rec = app.progress.dailyBest[app.today]
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                PotIcon(style: app.potStyle, size: 92)
                VStack(alignment: .leading, spacing: 6) {
                    Text("今夜の一皿")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.brothLight)
                    Text(dish.name(japanese: locale.isJapanese))
                        .font(Theme.heading(24))
                        .foregroundStyle(Theme.rice)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    HStack(spacing: 6) {
                        ForEach(dish.orderList, id: \.kind) { item in
                            HStack(spacing: 2) {
                                KindIcon(kind: item.kind, size: 24)
                                Text("×\(item.count)")
                                    .font(Theme.number(14))
                                    .foregroundStyle(Theme.rice)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            HStack {
                Label {
                    Text("続けて \(app.progress.streak(today: app.today)) 日")
                } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.broth)
                }
                .font(Theme.label)
                .foregroundStyle(Theme.rice)
                Spacer()
                if let rec {
                    StarRow(stars: rec.stars, size: 15)
                    Text("\(rec.points) 点")
                        .font(Theme.number(16))
                        .foregroundStyle(Theme.brothLight)
                } else {
                    Text("まだ今夜はひと皿も")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.frost)
                }
            }
            weekDots
            Button {
                app.open(dish)
            } label: {
                Label(rec == nil ? L("今夜の一皿をはじく") : L("もう一度はじく"), systemImage: "flame")
            }
            .buttonStyle(BrothButtonStyle())
            .accessibilityIdentifier("main.daily")
        }
        .padding(16)
        .icePlate(radius: Theme.radiusL, fill: Theme.panel)
    }

    /// この 7 日の湯気（今夜の一皿を遊んだ日）
    private var weekDots: some View {
        HStack(spacing: 8) {
            ForEach((0..<7).reversed(), id: \.self) { back in
                let day = app.today - back
                let rec = app.progress.dailyBest[day]
                VStack(spacing: 3) {
                    Circle()
                        .fill(rec == nil ? Theme.night.opacity(0.6) : (rec!.stars == 3 ? Theme.brothLight : Theme.broth.opacity(0.7)))
                        .overlay(Circle().strokeBorder(back == 0 ? Theme.rice : Theme.frost.opacity(0.3), lineWidth: back == 0 ? 2 : 1))
                        .frame(width: 22, height: 22)
                    Text(back == 0 ? L("今夜") : L("\(back) 日前"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.frost)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 10) {
            stat(value: "\(app.progress.totalStars)", unit: "/ 90", title: "集めた星")
            stat(value: "\(app.progress.totalCenters)", unit: "", title: "煮えごろ")
            stat(value: "\(app.progress.dishesServed)", unit: "", title: "盛りつけた皿")
        }
    }

    private func stat(value: String, unit: String, title: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: value).font(Theme.number(24)).foregroundStyle(Theme.brothLight)
                Text(verbatim: unit).font(Theme.caption).foregroundStyle(Theme.frost)
            }
            Text(title).font(Theme.caption).foregroundStyle(Theme.frost)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .icePlate(radius: Theme.radiusM, fill: Theme.panel)
    }

    private var dishGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("30 の皿")
                    .font(Theme.heading(20))
                    .foregroundStyle(Theme.rice)
                Spacer()
                if !app.isPro {
                    Button {
                        app.showPaywall = true
                    } label: {
                        Label("11〜30 は Pro", systemImage: "lock.fill")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.brothLight)
                    }
                    .accessibilityIdentifier("home.pro")
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(Catalog.dishes) { dish in
                    DishCell(dish: dish)
                }
            }
        }
        .padding(14)
        .icePlate(radius: Theme.radiusL, fill: Theme.panel)
    }

    private var pantryLink: some View {
        Button {
            app.path.append(.pantry)
        } label: {
            HStack(spacing: 10) {
                HStack(spacing: -6) {
                    ForEach(Kind.allCases.prefix(4), id: \.self) { KindIcon(kind: $0, size: 30) }
                }
                Text("具の手ざわり")
                    .font(Theme.label)
                    .foregroundStyle(Theme.rice)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.frost)
            }
            .padding(14)
            .icePlate(radius: Theme.radiusM, fill: Theme.panel)
        }
        .accessibilityIdentifier("home.pantry")
    }

    private var continueBar: some View {
        let id = app.progress.nextDish(count: Catalog.dishes.count)
        let dish = Catalog.dish(id)
        return Button {
            app.open(dish)
        } label: {
            HStack {
                Image(systemName: dish.isPro && !app.isPro ? "lock.fill" : "play.fill")
                Text("第 \(id) 皿「\(dish.name(japanese: locale.isJapanese))」")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(BrothButtonStyle(prominent: false))
        .accessibilityIdentifier("main.continue")
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Theme.night.opacity(0.92).ignoresSafeArea())
    }
}

struct DishCell: View {
    @Environment(AppModel.self) private var app
    let dish: Dish

    var body: some View {
        let open = app.progress.isUnlocked(dish.id)
        let locked = dish.isPro && !app.isPro
        Button {
            app.open(dish)
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    PotIcon(style: app.potStyle, size: 46, steam: false)
                        .opacity(open && !locked ? 1 : 0.35)
                    if locked {
                        Image(systemName: "lock.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.rice)
                    } else {
                        Text("\(dish.id)")
                            .font(Theme.number(15))
                            .foregroundStyle(open ? Theme.ink : Theme.rice)
                    }
                }
                StarRow(stars: app.progress.stars(dish.id), size: 9)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.night.opacity(open ? 0.35 : 0.15)))
        }
        .disabled(!open && !locked)
        .accessibilityLabel(Text("第 \(dish.id) 皿"))
        .accessibilityIdentifier("dish.\(dish.id)")
    }
}

struct StarRow: View {
    let stars: Int
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<3, id: \.self) { k in
                Image(systemName: k < stars ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(k < stars ? Theme.brothLight : Theme.frost.opacity(0.45))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("星 \(stars)"))
    }
}
