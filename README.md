# Pilip 🐬

A tiny cozy social network — post, like, comment.
Built as one static `index.html` (no build tools) + Supabase.

## What's inside

- **Sign up / log in** — email + password (Supabase Auth) + a display name and a spirit-emoji avatar
- **Feed** — latest 100 posts, auto-refreshes every 20 seconds
- **Composer** — up to 500 characters with a live counter
- **Emoji reactions** — six reactions (🐬 💗 ✨ 🥛 😂 😮) with live counters, yours glow
- **Comments** — expandable threads on every post
- Milky style, English, Georgia serif — matches the Wonygism family of sites

Supabase project: `https://zwlcrzxjgbdtkoitrzay.supabase.co` (publishable key is in `index.html`).

## Setup (one-time)

### 1. Run the SQL in the Pilip project

Supabase dashboard → project `zwlcrzxjgbdtkoitrzay` → **SQL Editor** → paste and run:

```sql
-- posts (with emoji avatars)
create table if not exists public.posts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  username text not null,
  avatar text not null default '🐬',
  body text not null,
  created_at timestamptz not null default now()
);

-- reactions (one emoji per user per post, many kinds)
create table if not exists public.reactions (
  id bigint generated always as identity primary key,
  post_id bigint not null references public.posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 8),
  created_at timestamptz not null default now(),
  unique (post_id, user_id, emoji)
);

-- comments (with emoji avatars)
create table if not exists public.comments (
  id bigint generated always as identity primary key,
  post_id bigint not null references public.posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  username text not null,
  avatar text not null default '🐬',
  body text not null,
  created_at timestamptz not null default now()
);

alter table public.posts enable row level security;
alter table public.reactions enable row level security;
alter table public.comments enable row level security;

-- posts: everyone reads, logged-in users post (own rows only)
create policy "posts_select" on public.posts for select to anon, authenticated using (true);
create policy "posts_insert" on public.posts for insert to authenticated
  with check (auth.uid() = user_id and char_length(body) between 1 and 500 and char_length(username) between 1 and 40);
create policy "posts_delete" on public.posts for delete to authenticated using (auth.uid() = user_id);

-- reactions: everyone reads, logged-in users react (own rows only)
create policy "reactions_select" on public.reactions for select to anon, authenticated using (true);
create policy "reactions_insert" on public.reactions for insert to authenticated with check (auth.uid() = user_id);
create policy "reactions_delete" on public.reactions for delete to authenticated using (auth.uid() = user_id);

-- comments: everyone reads, logged-in users comment (own rows only)
create policy "comments_select" on public.comments for select to anon, authenticated using (true);
create policy "comments_insert" on public.comments for insert to authenticated
  with check (auth.uid() = user_id and char_length(body) between 1 and 300 and char_length(username) between 1 and 40);
create policy "comments_delete" on public.comments for delete to authenticated using (auth.uid() = user_id);

grant insert, select, update, delete on table public.posts to anon, authenticated;
grant insert, select, update, delete on table public.reactions to anon, authenticated;
grant insert, select, update, delete on table public.comments to anon, authenticated;
```

### 2. Check Auth settings

Supabase dashboard → **Authentication → URL Configuration**:
- **Site URL** — set it to the final address of the site (e.g. `https://<your-worker>.workers.dev/`) so email-confirmation links work.
- Optional for easy testing: **Authentication → Providers → Email** → turn **off** "Confirm email" (then new accounts can log in right away).

### 3. Deploy

Upload `index.html` to Cloudflare Workers (**Upload assets** → one file) and open the site.

## Troubleshooting

- **Feed says "Could not load the feed"** — the SQL from step 1 was not run yet.
- **401 / "Invalid API key"** — re-copy the publishable key from Supabase → Settings → API Keys and paste it into `index.html` (`SUPABASE_PUBLISHABLE_KEY`).
