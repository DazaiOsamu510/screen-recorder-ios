# 実機に入れる方法（2026-12-17 調査）

結論：**自分用なら Apple Developer Program（年99ドル）は必須ではない。**
無料Apple Accountでも実機に入れられる。99ドルが要るのは
「他人に配る（TestFlight / App Store）」とき。

## 無料経路の制約（Apple公式）

- 署名（プロビジョニングプロファイル）は**7日で切れる**。切れるとアプリが開かなくなるので再署名・再インストールが要る（データは残る）
- 同時に入れられる自作アプリは**1台あたり3つまで**
- App IDは10個まで（7日で失効して枠が戻る）。このアプリは本体＋Broadcast拡張で**2個**使う
- TestFlight / App Store 配布は不可

出典：Apple Developer「Developer account overview / compare-memberships」
https://developer.apple.com/support/compare-memberships/

## 経路A：Windows PC + Sideloadly（Macなし・現状の本命）

ダーリンのPCは常時起きているので、7日ごとの再署名を自動更新に任せやすい。

1. GitHubにリポジトリを作り、このフォルダをpushする
   （同梱ワークフローが macOS ランナーで署名なしIPAを作り、Artifactsに置く）
2. PCに Sideloadly（sideloadly.io）を入れ、Apple公式サイト版の
   iTunes / iCloud（Microsoft Store版は不可）も入れる
3. iPhoneをUSB接続し、IPAをSideloadlyへドラッグ、無料Apple Accountで署名して入れる
4. iPhone側で「設定 → プライバシーとセキュリティ → デベロッパモード」をオン、
   「設定 → 一般 → VPNとデバイス管理」で開発者を信頼する
5. Sideloadlyの自動更新（バックグラウンド再署名）を有効にする。
   PCが起きていてiPhoneに届く間は7日切れを回避できる

### 絶対に外さない設定

- **App Extensionsを削除しない**。録画の本体はBroadcast拡張そのもので、
  外すとただの設定画面アプリになる（App IDを2個使うのはそのため）
- **Bundle IDを変えない**（jp.novellia.screenrecorder のまま）。
  App Group `group.jp.novellia.screenrecorder` はコードに固定してあるので、
  署名ツールにIDやグループ名を書き換えられると、本体と拡張で保存先が
  食い違って「録画したのに一覧に出ない」になる。
  初回インストールでこのApp Groupを自分の無料チームに登録できれば以後は安定する
- Apple Accountのパスワードをサードパーティ製ツールに入れる形になるため、
  気になる場合はサイドロード専用のApple Accountを分ける

## 経路B：Mac + Xcode（無料）

MacがあればXcodeに無料Apple Accountでサインインし、Personal Teamとして
実機へ直接入れられる。制約は経路Aと同じ7日・3アプリ。
`xcodegen generate` 後、両ターゲットのTeamを選んで実行するだけ。

## 経路C：Apple Developer Program（年99ドル）

- TestFlightで公開リンク配布（最大10,000人、ビルド90日）／App Store公開
- 署名は最大1年、3アプリ制限なし
- 「共有可能」を他人配布の意味でやるならこれが本命。
  Novellia所属ライバーへ配る・一般公開する段階で加入すればよい

## 推奨の順番

1. まず経路Aで自分のiPhone 16eに入れて実機テスト
   （Palmu配信と同時実行、AG03MK2の入力経路、音ズレ、発熱）
2. 動いたら、配る相手が具体化した時点で経路Cへ

## 未検証

- この試作はLinuxで作成し、Xcodeコンパイル・実機動作は未検証。
  まずGitHub Actionsのコンパイル確認を通すこと
- 無料チームでApp Group登録が通るかは初回インストール時に確定する。
  もし弾かれたら、拡張が写真アプリへ直接保存する形へ設計を切り替える
