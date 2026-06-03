-- 船便DDP 見積りツール：レート管理テーブル（将来オプション）
-- Supabase SQL Editor で実行。レートを画面（コード）ではなくDBで管理するための最小スキーマ。

create table if not exists public.rates (
  key         text primary key,
  value       numeric not null,
  label       text,
  updated_at  timestamptz not null default now()
);

-- 初期値（現状ツールの既定値）。改定時はこの行を編集すればOK（再デプロイ不要）。
insert into public.rates (key, value, label) values
  ('fx',    155,   '為替 USD→JPY 既定'),
  ('of',    55,    'O/F 単価 $/WM（LCL）'),
  ('eps',   65,    'EPS 単価 $/WM（LCL）'),
  ('fuel',  26.5,  '燃油 %（米国配送に対して）'),
  ('markup_div', 0.9, '利益：O/F を÷0.9（=約10%上乗せ）')
on conflict (key) do update set value = excluded.value, label = excluded.label, updated_at = now();

-- 行レベルセキュリティ：anon は「読み取りのみ」許可。更新は管理者が Supabase 上で実施。
alter table public.rates enable row level security;

drop policy if exists "rates_read_anon" on public.rates;
create policy "rates_read_anon"
  on public.rates for select
  to anon
  using (true);

-- 更新ポリシーは作らない（= anon からの書き込み不可）。
-- 編集は Supabase ダッシュボードの Table Editor、または service_role キーを持つ管理者のみ。

-- 任意：見積履歴を残したい場合の例（必要になったら有効化）
-- create table if not exists public.quotes (
--   id          uuid primary key default gen_random_uuid(),
--   created_at  timestamptz not null default now(),
--   created_by  text,
--   mode        text,           -- 'ltl' / 'container'
--   view        text,           -- 'simple' / 'detail'
--   region      text,
--   category    text,
--   input       jsonb,          -- 入力値一式
--   total_jpy   numeric,
--   per_unit_jpy numeric
-- );
