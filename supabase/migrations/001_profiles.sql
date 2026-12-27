create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null,
  avatar_url text,
  bio text not null default '',
  interests text not null default '',
  status text not null default 'pending'
    check (status in ('pending', 'active')),
  role text not null default 'user'
    check (role in ('user', 'owner')),
  verified boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_nickname_length
    check (char_length(nickname) between 3 and 24),
  constraint profiles_nickname_format
    check (nickname ~ '^[A-Za-z0-9_]+$'),
  constraint profiles_bio_length
    check (char_length(bio) <= 160),
  constraint profiles_interests_length
    check (char_length(interests) <= 500),
  constraint profiles_avatar_url_length
    check (avatar_url is null or char_length(avatar_url) <= 500)
);

create unique index profiles_nickname_unique_idx
  on public.profiles (lower(nickname));

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_nickname text;
begin
  requested_nickname := new.raw_user_meta_data ->> 'nickname';
  if requested_nickname is null
    or requested_nickname !~ '^[A-Za-z0-9_]{3,24}$' then
    requested_nickname := 'user_' || substr(new.id::text, 1, 8);
  end if;
  begin
    insert into public.profiles (id, nickname)
    values (new.id, requested_nickname);
  exception when unique_violation then
    insert into public.profiles (id, nickname)
    values (new.id, 'user_' || substr(new.id::text, 1, 8));
  end;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.set_updated_at()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;

create policy "authenticated users can view profiles"
on public.profiles for select to authenticated
using (true);

create policy "users can insert own profile"
on public.profiles for insert to authenticated
with check (auth.uid() = id);

create policy "users can update own profile"
on public.profiles for update to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

revoke all on public.profiles from anon, authenticated;

grant select on public.profiles to authenticated;
grant insert (id, nickname, avatar_url, bio, interests)
  on public.profiles to authenticated;
grant update (nickname, avatar_url, bio, interests)
  on public.profiles to authenticated;
