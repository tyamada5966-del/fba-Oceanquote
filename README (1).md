# 船便DDP 簡易見積りツール — 社内デプロイ手順

単一HTML（`index.html`）なので、静的サイトとしてそのまま公開できます。
「後日修正」は `index.html` を直して再デプロイ（Git push で自動）。
レート改定をコードを触らず行いたくなったら、後述の **Supabase** でレートを外出しします。

---

## 構成

```
deploy/
├─ index.html        … 見積りツール本体（これだけで動きます）
├─ vercel.json       … セキュリティヘッダ等の設定
├─ supabase_rates.sql … （将来用）レートをDB管理する場合のスキーマ
└─ README.md         … この手順書
```

---

## ステップ1：Vercel に公開する

### 方法A：GitHub 連携（推奨・後日修正が一番ラク）
1. GitHub に新規プライベートリポジトリを作成。
2. この `deploy/` の中身（index.html, vercel.json）をリポジトリ直下に push。
3. https://vercel.com にログイン →「Add New… → Project」→ 該当リポジトリを Import。
4. Framework Preset は **Other**（静的）。そのまま **Deploy**。
5. 以降、`index.html` を編集して push するたびに **自動で再デプロイ** されます。

### 方法B：Vercel CLI（GitHub を使わない場合）
```bash
npm i -g vercel
cd deploy
vercel          # 初回：プロジェクト作成（プレビューURL発行）
vercel --prod   # 本番公開
```
修正後はもう一度 `vercel --prod` で更新。

### 独自ドメイン（任意）
Vercel の Project → Settings → Domains で `quote.globalbrand.co.jp` 等を追加し、
表示される DNS（CNAME 等）を御社ドメインに設定。HTTPS は自動付与されます。

---

## ステップ2：社内限定にする（アクセス制限）

公開URLは誰でも見られるため、社内用なら必ず制限をかけます。プラン要件は各サービスで変わるので最新を確認してください。選択肢：

- **Cloudflare Access（Zero Trust）**：ドメインの前段でメール認証ゲートをかける。小規模なら無料枠あり。Vercel と独立で使えて手軽。
- **Vercel の Deployment Protection**：Password / Vercel ログイン / 特定IP許可など（上位プランの機能）。
- **Supabase Auth でログイン画面を付ける**（ステップ3と一体。下記）。
- **簡易パスコードゲート**：`passcode-gate.html` の手法（下記「補足」）。※あくまで簡易ロックで、本格的な認証ではありません。社外秘の原価・利益率を守る用途には Cloudflare Access 等を推奨。

> 補足：このツールは原価レートや利益（O/F ÷0.9）の計算式が**ソースに含まれます**。社外に出したくない情報なので、社内用は必ずアクセス制限をかけてください。お客様公開用にするなら、原価・利益・実費単価を画面とコードから外した「公開版」を別途作るのが安全です。

---

## ステップ3（任意・後日）：Supabase でレートを外出し＆ログイン

「為替・BAF・EPS・燃油・O/F・FCL/地域レート」などを **DBで管理**すると、
レート改定が **テーブル編集だけ**（再デプロイ不要）で済みます。

1. https://supabase.com でプロジェクト作成。
2. SQL Editor で `supabase_rates.sql` を実行（`rates` テーブル＋初期値を作成）。
3. Project Settings → API から **Project URL** と **anon key** を取得。
4. `index.html` の `<head>` に supabase-js を読み込み、起動時にレートを取得して
   既定値へ反映（読み取り専用。社内編集は Supabase の Table Editor で）。

```html
<!-- index.html の </head> 直前に追加 -->
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>
<script>
  window.SUPABASE_URL = "https://xxxx.supabase.co";
  window.SUPABASE_ANON_KEY = "（anon public key）";
</script>
```

```js
// 計算スクリプトの先頭付近に追加：DBのレートで R / FCL / REGION の既定を上書き
async function loadRates(){
  try{
    const sb = supabase.createClient(window.SUPABASE_URL, window.SUPABASE_ANON_KEY);
    const { data } = await sb.from('rates').select('key,value');
    if(!data) return;
    const m = Object.fromEntries(data.map(r=>[r.key, r.value]));
    if(m.fx)   document.getElementById('fx').value   = m.fx;
    if(m.eps)  document.getElementById('eps').value  = m.eps;
    if(m.fuel) document.getElementById('fuel').value = m.fuel;
    if(m.of)   document.getElementById('of').value   = m.of;
    // 必要に応じて FCL / REGION / R も上書き
  }catch(e){ /* 失敗時はコードの既定値のまま */ }
}
loadRates();
```

> ポイント：DB取得に失敗してもコード内の既定値で動くようにしておくと安全です（フォールバック）。
> anon key はブラウザに出ます。`rates` は **読み取りのみ公開**（RLSで select 許可・更新は不可）にし、編集は管理者が Supabase 上で行う運用が無難です。

### ログイン（任意）
社員ログインを付けるなら Supabase Auth（メール＋パスワード/マジックリンク）でゲートを作り、
未ログイン時はツールを表示しない構成にします。これだけで「社内限定」を満たせます。

---

## 後日修正のワークフロー（まとめ）

- 機能・表示の修正 → `index.html` を編集 → push（or `vercel --prod`）で即反映。
- レート改定（Supabase導入後）→ Supabase の `rates` テーブルを編集（再デプロイ不要）。
- レート改定（Supabase未導入）→ `index.html` 内の `R` / `FCL` / `REGION` 定数を編集 → 再デプロイ。

## 推奨の進め方

1. まず **ステップ1**（Vercel静的公開）で動かす。
2. 社内限定が必要なら **ステップ2**（Cloudflare Access が手軽）。
3. レート更新を内製で回したくなったら **ステップ3**（Supabase）。
