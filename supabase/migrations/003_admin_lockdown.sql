-- LuminaCam: lock admin tables to the Super Admin Google account only.
-- Super Admin = Google-verified email rickcabugnason21@gmail.com

create or replace function public.is_super_admin()
returns boolean
language sql
stable
as $$
  select coalesce(auth.jwt() ->> 'email', '') = 'rickcabugnason21@gmail.com'
     and coalesce((auth.jwt() -> 'user_metadata' ->> 'email_verified')::boolean, false);
$$;

-- Remove the old wide-open policies
drop policy if exists "Anyone can submit gcash payment" on public.gcash_payments;
drop policy if exists "Anyone can read own gcash payment status" on public.gcash_payments;
drop policy if exists "Anyone can read unused tokens for redemption" on public.pro_unlock_tokens;

-- GCash payments: anyone may submit (pending only); only admin can read/update/delete
create policy "submit pending gcash payment" on public.gcash_payments
  for insert with check (status = 'pending');
create policy "admin reads gcash payments" on public.gcash_payments
  for select using (public.is_super_admin());
create policy "admin updates gcash payments" on public.gcash_payments
  for update using (public.is_super_admin()) with check (public.is_super_admin());
create policy "admin deletes gcash payments" on public.gcash_payments
  for delete using (public.is_super_admin());

-- Tokens: admin only (users redeem through the function below)
create policy "admin manages tokens" on public.pro_unlock_tokens
  for all using (public.is_super_admin()) with check (public.is_super_admin());

-- Users check their own GCash status by reference number (no table read access needed)
create or replace function public.gcash_status(p_ref text)
returns text
language sql
security definer
set search_path = public
as $$
  select status from public.gcash_payments where gcash_reference = p_ref order by created_at desc limit 1;
$$;

-- Users redeem a token; the code never has to be readable by clients
create or replace function public.redeem_pro_token(p_code text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  hit text;
begin
  update public.pro_unlock_tokens
     set is_used = true, redeemed_at = now(), redeemed_by = coalesce(auth.jwt() ->> 'email', 'anonymous')
   where code = upper(trim(p_code)) and is_used = false
  returning code into hit;
  return hit is not null;
end;
$$;

grant execute on function public.gcash_status(text) to anon, authenticated;
grant execute on function public.redeem_pro_token(text) to anon, authenticated;
