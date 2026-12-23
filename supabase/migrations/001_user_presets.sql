-- LuminaCam Cloud Presets Schema
-- Stores custom Photographic Styles + Instagram LUT + Beauty recipes per user.

create extension if not exists "pgcrypto";

create table if not exists public.user_presets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  style_id text not null default 'standard',
  tone_value double precision not null default 0.0 check (tone_value between -50.0 and 50.0),
  color_value double precision not null default 0.0 check (color_value between -50.0 and 50.0),
  lut_id text not null default 'none',
  lut_intensity double precision not null default 0.85 check (lut_intensity between 0.0 and 1.0),
  beauty_settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_user_presets_user_id_created
  on public.user_presets (user_id, created_at desc);

-- Enable Row Level Security (RLS)
alter table public.user_presets enable row level security;

-- Users can only read their own presets
create policy "Users can view own presets"
  on public.user_presets
  for select
  using (auth.uid() = user_id);

-- Users can only insert presets owned by themselves
create policy "Users can insert own presets"
  on public.user_presets
  for insert
  with check (auth.uid() = user_id);

-- Users can only update their own presets
create policy "Users can update own presets"
  on public.user_presets
  for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Users can only delete their own presets
create policy "Users can delete own presets"
  on public.user_presets
  for delete
  using (auth.uid() = user_id);
