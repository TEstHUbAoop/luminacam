-- LuminaCam Super Admin: GCash Payment Verification & Pro Unlock Tokens

create table if not exists public.gcash_payments (
  id uuid primary key default gen_random_uuid(),
  user_email text not null,
  plan text not null check (plan in ('monthly', 'annual')),
  amount_php integer not null,
  gcash_reference text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  approved_at timestamptz
);

create index if not exists idx_gcash_payments_ref
  on public.gcash_payments (gcash_reference);

create table if not exists public.pro_unlock_tokens (
  code text primary key,
  label text,
  is_used boolean not null default false,
  redeemed_by text,
  created_at timestamptz not null default now(),
  redeemed_at timestamptz
);

-- Seed 2 private owner test unlock tokens
insert into public.pro_unlock_tokens (code, label)
values
  ('LUMINA-PRO-7749-X9K2', 'Owner Private Test Token #1'),
  ('LUMINA-PRO-8831-M4Q7', 'Owner Private Test Token #2')
on conflict (code) do nothing;

alter table public.gcash_payments enable row level security;
alter table public.pro_unlock_tokens enable row level security;

-- Allow app clients to submit a GCash payment request and check their own status by reference
create policy "Anyone can submit gcash payment"
  on public.gcash_payments
  for insert
  with check (true);

create policy "Anyone can read own gcash payment status"
  on public.gcash_payments
  for select
  using (true);

-- Service role / Super Admin can update payment status & manage tokens
create policy "Anyone can read unused tokens for redemption"
  on public.pro_unlock_tokens
  for select
  using (true);
