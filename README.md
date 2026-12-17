# 画録アプリ試作（iPhone / 自分の配信録画用）

Palmu配信を同じiPhoneで録画するための軽量アプリ試作。
iOS標準画面収録で「配信中に録画でき、声も入る」ことは確認済みの前提で、
標準機能にない以下を足す。

- HEVC・ビットレート指定（6 / 12 / 20 Mbps、既定12Mbps・30fps・端末解像度そのまま）
- アプリ音声とマイク（入力ミックス）を別トラックで保存（AAC 48kHz・256kbps ×2）
- 10分ごとの分割保存（落ちても全損しない。5 / 10 / 30分 / 分割なし）
- マーカー記録（アプリ内ボタン / ショートカット・アクションボタン割当用のAppIntent）
- 録画一覧から共有シートでそのまま送れる
- サーバー送信なし。保存先はApp Groupコンテナ内のみ

運用メモ：画録はコメント欄なしの方が編集しやすいため、Palmu側でコメント欄を
切った状態で録る前提。

## 構成

- `App/` … SwiftUI本体（設定・録画開始ピッカー・録画一覧・共有・マーカー）
- `BroadcastExtension/` … ReplayKit Broadcast Upload Extension。
  映像・アプリ音声・マイク音声のサンプルバッファを受け、AVAssetWriterで
  その場でHEVC/AACへエンコードしながらファイルへ書く（メモリに溜めない）
- `Shared/` … App Group ID・設定キー・保存先・マーカー追記の共通コード
- `project.yml` … XcodeGen用プロジェクト定義
- `.github/workflows/build.yml` … macOSランナーでのコンパイル確認用CI

Bundle ID（仮）: `jp.novellia.screenrecorder`
拡張: `jp.novellia.screenrecorder.broadcast`
App Group（仮）: `group.jp.novellia.screenrecorder`

## ビルド方法

### A. Macがある場合
1. `brew install xcodegen`
2. このフォルダで `xcodegen generate`
3. 生成された `ScreenRecorder.xcodeproj` をXcodeで開く
4. 両ターゲットのSigning & Capabilitiesで自分のTeamを選び、
   App Groupを登録済みのものに合わせる
5. 実機へインストールして動作確認

### B. Macがない場合（現状の想定）
GitHub ActionsのmacOSランナーでビルドする。
同梱ワークフローはまず「署名なしコンパイル確認」までを行う。
実機配布（TestFlight）には以下が別途必要。

- Apple Developer Program登録（年間99ドル）
- App ID 2件（本体・拡張）とApp Groupの登録
- 配布用証明書とプロビジョニングプロファイル（GitHub Secretsへ登録）
- App Store Connect APIキー（TestFlightアップロード用）

TestFlightは公開リンクで最大10,000人まで配れるが、ビルドは90日で期限切れ。
長期配布はApp Store公開が前提。

## 実機テスト項目

- [ ] Palmu配信中に録画開始して映像・音声が途切れない
- [ ] 自分の声（入力ミックス）がマイク側トラックに入っている
- [ ] AG03MK2接続時、入力がミキサー側になっている（内蔵マイクに切り替わらない）
- [ ] BGM・効果音・ギフト音が入っている
- [ ] 音ズレがない（10分・30分時点でも）
- [ ] 分割ファイルが途切れなくつながる
- [ ] 発熱とバッテリー消費（1時間配信想定）
- [ ] 録画ファイルが写真／ファイル／LINE等へ共有できる
- [ ] マーカー時刻が録画と対応している

## 既知の制限・未検証点

- この試作はLinux環境で作成しており、**実機・Xcodeでのコンパイル未検証**。
  まずCIかMacでコンパイルを通し、エラーがあれば直す前提。
- 保護された映像（DRM）は黒画面になる。通知も映るので集中モード推奨。
- マイク入力の経路（USBミキサー優先になるか）はiOSとPalmu側の挙動次第で要実機確認。
- Live Activity表示、共有用圧縮版の自動生成、写真アプリへの直接保存は次段階。

## 次段階の候補

- Live Activityで経過時間・容量・マーカー
- 共有用圧縮版（1080p相当・低ビットレート）の自動生成
- マーカー前後30秒の切り抜き書き出し
- 録画終了後の自動文字起こし連携（東ノベ素材探し用）
