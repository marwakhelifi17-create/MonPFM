-- MonPFM : à coller dans Supabase > SQL Editor > New query > Run
create table if not exists public.groups (
  code text primary key,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.members (
  user_id uuid not null references auth.users(id) on delete cascade,
  code text not null,
  name text not null,
  emoji text not null default 'f',
  primary key (user_id, code)
);

alter table public.members alter column emoji set default 'f';

alter table public.groups enable row level security;
alter table public.members enable row level security;

-- Fonction "security definer" : évite la récursion des règles RLS
create or replace function public.is_member(c text) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (select 1 from public.members where code = c and user_id = auth.uid());
$$;

drop policy if exists "members_select" on public.members;
create policy "members_select" on public.members for select to authenticated using (public.is_member(code));
drop policy if exists "members_insert" on public.members;
create policy "members_insert" on public.members for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "members_update" on public.members;
create policy "members_update" on public.members for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "members_delete" on public.members;
create policy "members_delete" on public.members for delete to authenticated using (user_id = auth.uid());

drop policy if exists "groups_select" on public.groups;
create policy "groups_select" on public.groups for select to authenticated using (public.is_member(code));
drop policy if exists "groups_insert" on public.groups;
create policy "groups_insert" on public.groups for insert to authenticated with check (public.is_member(code));
drop policy if exists "groups_update" on public.groups;
create policy "groups_update" on public.groups for update to authenticated using (public.is_member(code)) with check (public.is_member(code));

-- =====================================================================
-- V3 : profils étudiant / enseignant, encadrement, messagerie, rendez-vous, documents
-- (exécuter tout le fichier : il peut être relancé sans risque)
-- =====================================================================

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('student', 'teacher')),
  email text not null default '',
  full_name text not null,
  school text not null default '',
  filiere text not null default '',
  study_year text not null default '',
  supervisor_name text not null default '',
  supervisor_email text not null default '',
  department text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.messages (
  id bigint generated always as identity primary key,
  code text not null,
  sender_id uuid not null default auth.uid(),
  sender_name text not null default '',
  sender_role text not null default 'student',
  body text not null,
  created_at timestamptz not null default now()
);
create index if not exists messages_code_idx on public.messages (code, created_at);

create table if not exists public.appointments (
  id bigint generated always as identity primary key,
  code text not null,
  title text not null,
  starts_at timestamptz not null,
  duration_min int not null default 60,
  place text not null default '',
  visio boolean not null default false,
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now()
);

create table if not exists public.documents (
  id bigint generated always as identity primary key,
  code text not null,
  kind text not null check (kind in ('avancement', 'appreciation', 'final', 'autre')),
  title text not null,
  path text not null,
  note text not null default '',
  uploaded_by uuid not null default auth.uid(),
  uploader_name text not null default '',
  uploader_role text not null default 'student',
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.messages enable row level security;
alter table public.appointments enable row level security;
alter table public.documents enable row level security;

-- Un compte ne peut pas changer de rôle après sa création.
create or replace function public.keep_role() returns trigger language plpgsql as $$
begin
  new.role := old.role;
  return new;
end $$;
drop trigger if exists profiles_keep_role on public.profiles;
create trigger profiles_keep_role before update on public.profiles for each row execute function public.keep_role();

-- L'utilisateur connecté est-il un enseignant ?
create or replace function public.is_teacher() returns boolean
language sql security definer set search_path = public stable as $$
  select exists (select 1 from public.profiles where user_id = auth.uid() and role = 'teacher');
$$;

-- L'enseignant connecté encadre-t-il le groupe c ? (un étudiant du groupe l'a désigné par son email)
create or replace function public.is_supervisor(c text) returns boolean
language sql security definer set search_path = public stable as $$
  select public.is_teacher() and exists (
    select 1 from public.members m join public.profiles p on p.user_id = m.user_id
    where m.code = c and p.role = 'student' and p.supervisor_email <> ''
      and lower(p.supervisor_email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

create or replace function public.can_access(c text) returns boolean
language sql security definer set search_path = public stable as $$
  select public.is_member(c) or public.is_supervisor(c);
$$;

-- Le compte « other » est-il un binôme, ou un étudiant que j'encadre ?
create or replace function public.shares_group(other uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (
    select 1 from public.members a join public.members b on a.code = b.code
    where a.user_id = auth.uid() and b.user_id = other
  ) or exists (
    select 1 from public.members m where m.user_id = other and public.is_supervisor(m.code)
  );
$$;

-- Groupes encadrés par l'enseignant connecté.
create or replace function public.supervised_groups() returns table (code text, data jsonb, updated_at timestamptz)
language sql security definer set search_path = public stable as $$
  select g.code, g.data, g.updated_at from public.groups g where public.is_supervisor(g.code) order by g.updated_at desc;
$$;

drop policy if exists "profiles_select" on public.profiles;
create policy "profiles_select" on public.profiles for select to authenticated
  using (user_id = auth.uid() or public.shares_group(user_id));
drop policy if exists "profiles_insert" on public.profiles;
create policy "profiles_insert" on public.profiles for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "profiles_update" on public.profiles;
create policy "profiles_update" on public.profiles for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- L'encadrant consulte (lecture seule) le projet et les membres des groupes qu'il encadre.
drop policy if exists "groups_select" on public.groups;
create policy "groups_select" on public.groups for select to authenticated using (public.can_access(code));
drop policy if exists "members_select" on public.members;
create policy "members_select" on public.members for select to authenticated using (public.can_access(code));

drop policy if exists "messages_select" on public.messages;
create policy "messages_select" on public.messages for select to authenticated using (public.can_access(code));
drop policy if exists "messages_insert" on public.messages;
create policy "messages_insert" on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and public.can_access(code));

drop policy if exists "appointments_select" on public.appointments;
create policy "appointments_select" on public.appointments for select to authenticated using (public.can_access(code));
drop policy if exists "appointments_insert" on public.appointments;
create policy "appointments_insert" on public.appointments for insert to authenticated
  with check (created_by = auth.uid() and public.can_access(code));
drop policy if exists "appointments_delete" on public.appointments;
create policy "appointments_delete" on public.appointments for delete to authenticated using (public.can_access(code));

drop policy if exists "documents_select" on public.documents;
create policy "documents_select" on public.documents for select to authenticated using (public.can_access(code));
drop policy if exists "documents_insert" on public.documents;
create policy "documents_insert" on public.documents for insert to authenticated
  with check (uploaded_by = auth.uid() and public.can_access(code));
drop policy if exists "documents_delete" on public.documents;
create policy "documents_delete" on public.documents for delete to authenticated using (uploaded_by = auth.uid());

-- Fichiers : bucket privé, un dossier par groupe (« PFA-XXXXX/fichier.pdf »).
insert into storage.buckets (id, name, public) values ('documents', 'documents', false) on conflict (id) do nothing;
drop policy if exists "docs_read" on storage.objects;
create policy "docs_read" on storage.objects for select to authenticated
  using (bucket_id = 'documents' and public.can_access((storage.foldername(name))[1]));
drop policy if exists "docs_write" on storage.objects;
create policy "docs_write" on storage.objects for insert to authenticated
  with check (bucket_id = 'documents' and public.can_access((storage.foldername(name))[1]));
drop policy if exists "docs_delete" on storage.objects;
create policy "docs_delete" on storage.objects for delete to authenticated
  using (bucket_id = 'documents' and owner = auth.uid());
