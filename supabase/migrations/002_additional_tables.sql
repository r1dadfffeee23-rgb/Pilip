create table public.communities (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 60),
  description text not null default '',
  avatar_url text,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create unique index communities_name_unique_idx
  on public.communities (lower(name));

create table public.community_members (
  community_id uuid not null references public.communities(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member'
    check (role in ('member', 'moderator')),
  joined_at timestamptz not null default now(),
  primary key (community_id, user_id)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(content) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index messages_community_created_idx
  on public.messages (community_id, created_at);

create table public.stickers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  image_url text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  category text not null default 'clothing',
  price numeric(10,2) not null check (price >= 0),
  image_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.user_items (
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete cascade,
  quantity integer not null default 1 check (quantity > 0),
  acquired_at timestamptz not null default now(),
  primary key (user_id, item_id)
);

create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete restrict,
  quantity integer not null check (quantity > 0),
  total_price numeric(10,2) not null check (total_price >= 0),
  status text not null default 'pending'
    check (status in ('pending', 'completed', 'cancelled')),
  created_at timestamptz not null default now()
);

create table public.games (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  description text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.game_progress (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  game_id uuid not null references public.games(id) on delete cascade,
  score integer not null default 0 check (score >= 0),
  completed boolean not null default false,
  played_at timestamptz not null default now()
);

create index game_progress_user_game_idx
  on public.game_progress (user_id, game_id, played_at desc);

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 100),
  description text not null default '',
  is_public boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.project_files (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  path text not null check (char_length(path) between 1 and 255),
  content text not null default '',
  created_at timestamptz not null default now(),
  unique (project_id, path)
);

alter table public.communities enable row level security;
alter table public.community_members enable row level security;
alter table public.messages enable row level security;
alter table public.stickers enable row level security;
alter table public.items enable row level security;
alter table public.user_items enable row level security;
alter table public.purchases enable row level security;
alter table public.games enable row level security;
alter table public.game_progress enable row level security;
alter table public.projects enable row level security;
alter table public.project_files enable row level security;

create policy "communities are viewable" on public.communities
for select to authenticated using (true);

create policy "users can create communities" on public.communities
for insert to authenticated with check (auth.uid() = created_by);

create policy "community creators can update communities" on public.communities
for update to authenticated
using (auth.uid() = created_by)
with check (auth.uid() = created_by);

create policy "community creators can delete communities" on public.communities
for delete to authenticated using (auth.uid() = created_by);

create policy "memberships are viewable" on public.community_members
for select to authenticated using (true);

create policy "users can join communities" on public.community_members
for insert to authenticated
with check (auth.uid() = user_id and role = 'member');

create policy "users can leave communities" on public.community_members
for delete to authenticated using (auth.uid() = user_id);

create policy "messages are viewable by members" on public.messages
for select to authenticated
using (
  exists (
    select 1 from public.community_members cm
    where cm.community_id = messages.community_id
      and cm.user_id = auth.uid()
  )
);

create policy "members can send messages" on public.messages
for insert to authenticated
with check (
  auth.uid() = author_id and
  exists (
    select 1 from public.community_members cm
    where cm.community_id = messages.community_id
      and cm.user_id = auth.uid()
  )
);

create policy "users can delete own messages" on public.messages
for delete to authenticated using (auth.uid() = author_id);

create policy "active stickers are viewable" on public.stickers
for select to authenticated using (is_active = true);

create policy "active items are viewable" on public.items
for select to authenticated using (is_active = true);

create policy "users can view own inventory" on public.user_items
for select to authenticated using (auth.uid() = user_id);

create policy "users can view own purchases" on public.purchases
for select to authenticated using (auth.uid() = user_id);

create policy "active games are viewable" on public.games
for select to authenticated using (is_active = true);

create policy "game progress is viewable" on public.game_progress
for select to authenticated using (true);

create policy "users can save own game progress" on public.game_progress
for insert to authenticated with check (auth.uid() = user_id);

create policy "users can update own game progress" on public.game_progress
for update to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

create policy "projects are viewable" on public.projects
for select to authenticated
using (auth.uid() = owner_id or is_public = true);

create policy "users can create projects" on public.projects
for insert to authenticated with check (auth.uid() = owner_id);

create policy "owners can update projects" on public.projects
for update to authenticated
using (auth.uid() = owner_id)
with check (auth.uid() = owner_id);

create policy "owners can delete projects" on public.projects
for delete to authenticated using (auth.uid() = owner_id);

create policy "project files are viewable" on public.project_files
for select to authenticated
using (
  exists (
    select 1 from public.projects p
    where p.id = project_files.project_id
      and (p.owner_id = auth.uid() or p.is_public = true)
  )
);

create policy "owners can add project files" on public.project_files
for insert to authenticated
with check (
  exists (
    select 1 from public.projects p
    where p.id = project_files.project_id
      and p.owner_id = auth.uid()
  )
);

create policy "owners can update project files" on public.project_files
for update to authenticated
using (
  exists (
    select 1 from public.projects p
    where p.id = project_files.project_id
      and p.owner_id = auth.uid()
  )
)
with check (
  exists (
    select 1 from public.projects p
    where p.id = project_files.project_id
      and p.owner_id = auth.uid()
  )
);

create policy "owners can delete project files" on public.project_files
for delete to authenticated
using (
  exists (
    select 1 from public.projects p
    where p.id = project_files.project_id
      and p.owner_id = auth.uid()
  )
);

revoke all on public.communities, public.community_members, public.messages,
  public.stickers, public.items, public.user_items, public.purchases,
  public.games, public.game_progress, public.projects, public.project_files
  from anon;

grant select, insert, update, delete on
  public.communities, public.community_members, public.messages,
  public.game_progress, public.projects, public.project_files
  to authenticated;

grant select on public.stickers, public.items, public.games to authenticated;
grant select on public.user_items, public.purchases to authenticated;

grant all on public.communities, public.community_members, public.messages,
  public.stickers, public.items, public.user_items, public.purchases,
  public.games, public.game_progress, public.projects, public.project_files
  to service_role;
