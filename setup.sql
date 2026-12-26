create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null check (name ~ '^[A-Za-z0-9_]{3,16}$'));
create unique index on public.profiles (lower(name));
create table public.friends (
  a uuid references public.profiles on delete cascade,
  b uuid references public.profiles on delete cascade,
  ok boolean not null default false,
  primary key (a, b));
create table public.messages (
  id bigint generated always as identity primary key,
  sender uuid not null default auth.uid() references public.profiles on delete cascade,
  receiver uuid not null references public.profiles on delete cascade,
  body text check (char_length(body) <= 500),
  image text,
  created_at timestamptz not null default now());

alter table public.profiles enable row level security;
alter table public.friends enable row level security;
alter table public.messages enable row level security;

create function public.new_user() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles values (new.id, new.raw_user_meta_data->>'name');
  return new;
end $$;
create trigger on_signup after insert on auth.users for each row execute function public.new_user();

create function public.is_friend(other uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.friends where ok and
    ((a = auth.uid() and b = other) or (b = auth.uid() and a = other))) $$;

create function public.add_friend(friend_name text) returns void language plpgsql security definer set search_path = '' as $$
declare other uuid;
begin
  if auth.uid() is null then raise exception 'Nicht angemeldet'; end if;
  select id into other from public.profiles where lower(name) = lower(trim(friend_name));
  if other is null or other = auth.uid() then raise exception 'Diesen Namen gibt es nicht'; end if;
  update public.friends set ok = true where a = other and b = auth.uid();
  if not found then
    insert into public.friends (a, b) values (auth.uid(), other) on conflict do nothing;
  end if;
end $$;

revoke execute on function public.new_user(), public.is_friend(uuid), public.add_friend(text) from public, anon;
grant execute on function public.is_friend(uuid), public.add_friend(text) to authenticated;
grant select on public.profiles, public.friends, public.messages to authenticated;
grant insert (receiver, body, image) on public.messages to authenticated;

create policy "eigene und verbundene Namen" on public.profiles for select to authenticated
  using (id = auth.uid() or exists (select 1 from public.friends f
    where (f.a = auth.uid() and f.b = profiles.id) or (f.b = auth.uid() and f.a = profiles.id)));
create policy "eigene Freundschaften" on public.friends for select to authenticated
  using (auth.uid() in (a, b));
create policy "eigene Nachrichten lesen" on public.messages for select to authenticated
  using (auth.uid() in (sender, receiver));
create policy "an Freunde schreiben" on public.messages for insert to authenticated
  with check (sender = auth.uid() and public.is_friend(receiver)
    and (image is null or image like auth.uid()::text || '/' || receiver::text || '/%'));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('fotos', 'fotos', false, 5242880, array['image/png']);
create policy "Foto an Freund hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text
    and public.is_friend(((storage.foldername(name))[2])::uuid));
create policy "eigene Fotos sehen" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and auth.uid()::text in ((storage.foldername(name))[1], (storage.foldername(name))[2]));
