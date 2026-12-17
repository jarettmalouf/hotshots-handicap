-- Hot Shots Handicap database. Paste all of this into Supabase > SQL Editor > New query, then Run.

create table if not exists profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null,
  idx numeric,
  low numeric,
  n int default 0,
  recent jsonb default '[]'::jsonb,
  following uuid[] default '{}',
  updated_at timestamptz default now()
);
alter table profiles enable row level security;
create policy "Golfers can see all profiles" on profiles for select to authenticated using (true);
create policy "Golfers create their own profile" on profiles for insert to authenticated with check (auth.uid() = id);
create policy "Golfers update their own profile" on profiles for update to authenticated using (auth.uid() = id);

create table if not exists rounds (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  course_id text not null,
  score int not null check (score between 18 and 200),
  holes int[],
  nine text check (nine in ('front','back')),
  score_type text not null default 'H' check (score_type in ('H','A','C')),
  stats jsonb,
  played_on date not null,
  note text,
  created_at timestamptz default now()
);
alter table rounds enable row level security;
create policy "Golfers manage their own rounds" on rounds for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create table if not exists user_courses (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  cid text not null,
  name text not null,
  par int not null default 72,
  rating numeric not null default 72,
  slope int not null default 113 check (slope between 55 and 155),
  gone boolean default false,
  sort int,
  primary key (user_id, cid)
);
alter table user_courses enable row level security;
create policy "Golfers manage their own courses" on user_courses for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Loadout (added Dec 2026)
alter table rounds add column if not exists character text;
alter table rounds add column if not exists club text;
alter table rounds add column if not exists ball text;
alter table rounds add column if not exists season text default 'Summer';

-- Rounds posted for playing partners (Dec 2026). The poster drops a round in; the partner's app imports it into their own rounds.
alter table rounds add column if not exists played_with jsonb;
alter table rounds add column if not exists posted_by uuid;
create table if not exists shared_rounds (
  id uuid primary key default gen_random_uuid(),
  posted_by uuid not null default auth.uid() references auth.users on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  round jsonb not null,
  imported boolean not null default false,
  created_at timestamptz default now()
);
alter table shared_rounds enable row level security;
create policy "Post rounds for partners" on shared_rounds for insert to authenticated with check (posted_by = auth.uid() and user_id <> auth.uid());
create policy "See rounds you sent or received" on shared_rounds for select to authenticated using (user_id = auth.uid() or posted_by = auth.uid());
create policy "Mark received rounds imported" on shared_rounds for update to authenticated using (user_id = auth.uid());

-- Course fingerprints (Dec 2026): each course's hole handicap and par order, learned from labelled scorecards, shared by all golfers.
create table if not exists course_cards (
  id uuid primary key default gen_random_uuid(),
  cid text not null,
  hc jsonb not null,
  par jsonb,
  created_by uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz default now()
);
alter table course_cards enable row level security;
create policy "Read course fingerprints" on course_cards for select to authenticated using (true);
create policy "Add course fingerprints" on course_cards for insert to authenticated with check (created_by = auth.uid());
