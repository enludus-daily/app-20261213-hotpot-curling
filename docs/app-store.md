# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.035 |
| アプリ名 | なべカーリング / Hot Pot Curling |
| サポート URL | https://github.com/enludus-daily/app-20261213-hotpot-curling/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261213-hotpot-curling/blob/main/PRIVACY.md |
| 年齢区分の答え | 暴力・ギャンブル・Web 閲覧・生成 AI・ユーザー生成コンテンツ：すべてなし（4+ の見込み。本人が入力） |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・効果音・占いなどではなく、物理と注文のある 30 皿のパズルゲーム
- 既存のアプリとの意味のある違い：鍋のゲームは仕分け・並べ替え型ばかりで、具をすべらせて止める型はない。カーリングのアプリは競技のまま
- 長く使える価値（4.2）：30 皿（どれも星 3 の投げ方を確かめた）と、日替わりの今夜の一皿、具ごとに違う手ざわり
- 他社の名前・商標・見た目を使っていないか：名前・説明・キーワードに他社のゲーム名を入れていない。絵はすべて Canvas で自作、音はアプリの中で合成
- Apple Intelligence：使わない

## 収益の道筋

- 買い切りの Pro ¥480（`docs/products.json`。形と値段の理由は README の「課金」）

## App プライバシーの答え（下書き。申告は本人）

- データの収集：**なし**（通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ。英語と `_ja` の日本語）。

## 本人がすること

- [ ] App Store Connect に枠 035 の App を作る（まだ無いので、TestFlight・products・metadata は未実施）
- [ ] App プライバシーを申告する
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
