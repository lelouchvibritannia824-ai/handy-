create table public.signals (
  id bigint generated always as identity primary key,
  sender uuid not null default auth.uid() references public.profiles on delete cascade,
  receiver uuid not null references public.profiles on delete cascade,
  data jsonb not null check (pg_column_size(data) < 60000),
  created_at timestamptz not null default now());
alter table public.signals enable row level security;
grant select, delete on public.signals to authenticated;
grant insert (receiver, data) on public.signals to authenticated;
create policy "Signale lesen" on public.signals for select to authenticated using (receiver = auth.uid());
create policy "Signale senden" on public.signals for insert to authenticated
  with check (sender = auth.uid() and public.is_friend(receiver));
create policy "Signale aufraeumen" on public.signals for delete to authenticated using (receiver = auth.uid());
