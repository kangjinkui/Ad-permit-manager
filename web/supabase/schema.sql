create extension if not exists pgcrypto;

create type public.user_role as enum ('staff', 'admin');

create type public.user_status as enum ('pending', 'active', 'rejected');

create type public.permit_kind as enum (
  '벽면이용간판',
  '돌출간판',
  '입간판',
  '지주간판',
  '옥상간판',
  '현수막게시틀',
  '공공시설물이용 광고물',
  '교통수단이용 광고물'
);

create type public.permit_category as enum ('신규', '연장', '내용변경');

create type public.permit_status as enum (
  '접수',
  '공문발송',
  '내용보완',
  '본심의상정예정',
  '서울시심의 상정예정',
  '소심의 상정예정',
  '연장고지서 및 안전점검의뢰',
  '우편발송예정',
  '이메일 발송완료',
  '직접방문수령'
);

create type public.safety_check_status as enum ('대상', '대상아님', '확인필요');

create type public.renewal_target_status as enum ('연장대상', '연장대상 아님');

create type public.record_source_type as enum ('excel', 'manual');

create table if not exists public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  email      text not null unique,
  name       text not null,
  role       public.user_role   not null default 'staff',
  status     public.user_status not null default 'pending',
  department text,
  title      text,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_archived_account_check
    check (archived_at is null or (status = 'rejected' and role = 'staff'))
);

create table if not exists public.permit_records (
  id             uuid primary key default gen_random_uuid(),
  record_no      text not null unique,
  kind           public.permit_kind not null,
  category       public.permit_category not null,
  advertiser     text not null,
  place          text not null,
  content        text not null,
  size_text      text,
  quantity       integer not null default 1 check (quantity > 0),
  status         public.permit_status not null,
  processed_at   date,
  hearing_at     date,
  safety_check   public.safety_check_status not null default '확인필요',
  renewal_target public.renewal_target_status not null default '연장대상 아님',
  phone          text,
  notes          text,
  permit_fee     integer,
  safety_fee     integer,
  width          numeric,
  height         numeric,
  lighting       text check (lighting in ('비조명', '내부조명', '외부조명')),
  sign_faces     jsonb,
  review_opinion text,
  source_type    public.record_source_type not null default 'manual',
  created_by     uuid references public.profiles(id),
  updated_by     uuid references public.profiles(id),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create table if not exists public.permit_status_history (
  id         uuid primary key default gen_random_uuid(),
  permit_no  text not null,
  from_status text,
  to_status  text not null,
  changed_by uuid references public.profiles(id),
  changed_at timestamptz not null default now(),
  note       text
);

create table if not exists public.activity_logs (
  id               uuid primary key default gen_random_uuid(),
  permit_record_id uuid not null references public.permit_records(id) on delete cascade,
  actor_id         uuid references public.profiles(id),
  action_type      text not null,
  before_data      jsonb,
  after_data       jsonb,
  created_at       timestamptz not null default now()
);

create table if not exists public.fee_calculations (
  id                   uuid primary key default gen_random_uuid(),
  permit_record_no     text references public.permit_records(record_no) on delete set null,
  fee_sign_type        text not null,
  permit_kind_snapshot text,
  category_snapshot    text,
  input_data           jsonb not null,
  permit_fee           integer,
  safety_fee           integer,
  total_fee            integer,
  change_fee           integer,
  created_by           uuid references public.profiles(id),
  created_at           timestamptz not null default now()
);

create table if not exists public.permit_reviews (
  id               uuid primary key default gen_random_uuid(),
  permit_record_no text not null unique
                     references public.permit_records(record_no) on delete cascade,
  template_id      text check (template_id is null or template_id in (
                     'T01', 'T02', 'T03', 'T04', 'T05', 'T06', 'T07', 'T08', 'T09'
                   )),
  draft            jsonb not null default '{"fields":{},"checks":{}}'::jsonb
                     check (jsonb_typeof(draft) = 'object'),
  template_version integer not null default 1 check (template_version > 0),
  version          uuid not null default gen_random_uuid(),
  created_by       uuid not null references public.profiles(id),
  updated_by       uuid not null references public.profiles(id),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create table if not exists public.permit_review_attachments (
  id            uuid primary key default gen_random_uuid(),
  review_id     uuid not null references public.permit_reviews(id) on delete restrict,
  object_path   text not null unique,
  original_name text not null check (length(trim(original_name)) between 1 and 255),
  content_type  text not null check (content_type in ('image/jpeg', 'image/png', 'image/webp')),
  size_bytes    bigint not null check (size_bytes between 1 and 5242880),
  state         text not null default 'pending' check (state in ('pending', 'ready')),
  created_by    uuid not null references public.profiles(id),
  created_at    timestamptz not null default now(),
  check (object_path = review_id::text || '/' || id::text || case content_type
    when 'image/jpeg' then '.jpg' when 'image/png' then '.png' else '.webp' end)
);

create index if not exists permit_records_status_idx
  on public.permit_records(status);

create index if not exists permit_records_kind_idx
  on public.permit_records(kind);

create index if not exists permit_records_category_idx
  on public.permit_records(category);

create index if not exists permit_records_processed_at_idx
  on public.permit_records(processed_at desc);

create index if not exists permit_records_hearing_at_idx
  on public.permit_records(hearing_at);

create index if not exists activity_logs_permit_record_id_idx
  on public.activity_logs(permit_record_id, created_at desc);

create index if not exists fee_calculations_permit_record_no_idx
  on public.fee_calculations(permit_record_no, created_at desc);

create index if not exists fee_calculations_created_by_idx
  on public.fee_calculations(created_by, created_at desc);

create index if not exists permit_review_attachments_review_id_idx
  on public.permit_review_attachments(review_id, created_at);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, name, status)
  values (
    new.id,
    new.email,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
      split_part(new.email, '@', 1)
    ),
    'pending'
  )
  on conflict (id) do update
    set email      = excluded.email,
        name       = coalesce(nullif(trim(public.profiles.name), ''), excluded.name),
        updated_at = now();

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute procedure public.set_updated_at();

drop trigger if exists permit_records_set_updated_at on public.permit_records;
create trigger permit_records_set_updated_at
  before update on public.permit_records
  for each row execute procedure public.set_updated_at();

drop trigger if exists permit_reviews_set_updated_at on public.permit_reviews;
create trigger permit_reviews_set_updated_at
  before update on public.permit_reviews
  for each row execute procedure public.set_updated_at();

alter table public.profiles enable row level security;
alter table public.permit_records enable row level security;
alter table public.permit_status_history enable row level security;
alter table public.activity_logs enable row level security;
alter table public.fee_calculations enable row level security;
alter table public.permit_reviews enable row level security;
alter table public.permit_review_attachments enable row level security;

-- profiles: 인증된 사용자는 모든 프로필 읽기 가능
create policy "authenticated users can read profiles"
  on public.profiles
  for select
  to authenticated
  using (true);

-- profiles: 본인 프로필 수정 (일반 프로필 컬럼에만 UPDATE 권한 부여)
create policy "users can update their own profile"
  on public.profiles
  for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- profiles: admin은 모든 사용자의 일반 프로필 수정 가능
create policy "admins can update any profile"
  on public.profiles
  for update
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid())
        and role = 'admin'
        and status = 'active'
    )
  );

create or replace function public.manage_user_account(p_user_id uuid, p_operation text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor_id uuid := auth.uid();
  target public.profiles%rowtype;
begin
  -- 관리자 상태 변경을 직렬화하여 서로를 동시에 비활성화하는 것을 방지한다.
  perform pg_catalog.pg_advisory_xact_lock(358421, 14);

  if not exists (
    select 1 from public.profiles
    where id = actor_id and role = 'admin' and status = 'active' and archived_at is null
  ) then
    raise exception '활성 관리자만 사용자 계정을 관리할 수 있습니다.';
  end if;

  if p_user_id = actor_id then
    raise exception '본인 계정의 상태나 관리자 권한은 변경할 수 없습니다.';
  end if;

  select * into target from public.profiles where id = p_user_id for update;
  if not found then
    raise exception '사용자를 찾을 수 없습니다.';
  end if;

  if target.archived_at is not null and p_operation <> 'restore' then
    raise exception '보관된 계정은 먼저 복원해 주세요.';
  end if;

  case p_operation
    when 'approve' then
      update public.profiles set status = 'active' where id = p_user_id;
    when 'reject' then
      update public.profiles set status = 'rejected' where id = p_user_id;
    when 'grant_admin' then
      if target.status <> 'active' then
        raise exception '활성 사용자에게만 관리자 권한을 부여할 수 있습니다.';
      end if;
      update public.profiles set role = 'admin' where id = p_user_id;
    when 'revoke_admin' then
      update public.profiles set role = 'staff' where id = p_user_id;
    when 'archive' then
      update public.profiles
      set status = 'rejected', role = 'staff', archived_at = pg_catalog.now()
      where id = p_user_id;
    when 'restore' then
      if target.archived_at is null then
        raise exception '보관된 계정만 복원할 수 있습니다.';
      end if;
      update public.profiles set archived_at = null where id = p_user_id;
    else
      raise exception '지원하지 않는 계정 관리 작업입니다.';
  end case;
end;
$$;

-- 일반 프로필 편집과 권한·상태 변경에 서로 다른 접근 권한을 적용한다.
revoke update on public.profiles from public, anon, authenticated;
revoke update (role, status, archived_at) on public.profiles from public, anon, authenticated;
grant update (name, department, title) on public.profiles to authenticated;

revoke execute on function public.manage_user_account(uuid, text) from public, anon, authenticated;
grant execute on function public.manage_user_account(uuid, text) to authenticated;

-- permit_records: active 사용자만 읽기
create policy "active users can read permits"
  on public.permit_records
  for select
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

-- permit_records: active 사용자만 등록
create policy "active users can insert permits"
  on public.permit_records
  for insert
  to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

-- permit_records: active 사용자만 수정
create policy "active users can update permits"
  on public.permit_records
  for update
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  )
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

-- permit_records: admin만 삭제
create policy "active users can delete permits"
  on public.permit_records
  for delete
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid())
        and status = 'active'
    )
  );

create policy "active users can read history"
  on public.permit_status_history
  for select
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can insert history"
  on public.permit_status_history
  for insert
  to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can delete history"
  on public.permit_status_history
  for delete
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

-- activity_logs: active 사용자 읽기/쓰기
create policy "active users can read activity logs"
  on public.activity_logs
  for select
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can insert activity logs"
  on public.activity_logs
  for insert
  to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can read fee calculations"
  on public.fee_calculations
  for select
  to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can insert fee calculations"
  on public.fee_calculations
  for insert
  to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can read permit reviews"
  on public.permit_reviews for select to authenticated
  using (
    exists (
      select 1 from public.permit_records p
      where p.record_no = permit_reviews.permit_record_no
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can insert permit reviews"
  on public.permit_reviews for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and updated_by = (select auth.uid())
    and exists (
      select 1 from public.permit_records p
      where p.record_no = permit_reviews.permit_record_no
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can update permit reviews"
  on public.permit_reviews for update to authenticated
  using (
    exists (
      select 1 from public.permit_records p
      where p.record_no = permit_reviews.permit_record_no
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  )
  with check (
    updated_by = (select auth.uid())
    and exists (
      select 1 from public.permit_records p
      where p.record_no = permit_reviews.permit_record_no
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can read review attachments"
  on public.permit_review_attachments for select to authenticated
  using (
    exists (
      select 1 from public.permit_reviews r
      join public.permit_records p on p.record_no = r.permit_record_no
      where r.id = permit_review_attachments.review_id
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "uploaders can finalize review attachments"
  on public.permit_review_attachments for update to authenticated
  using (
    state = 'pending'
    and created_by = (select auth.uid())
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  )
  with check (
    state = 'ready'
    and created_by = (select auth.uid())
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can insert review attachments"
  on public.permit_review_attachments for insert to authenticated
  with check (
    state = 'pending'
    and created_by = (select auth.uid())
    and exists (
      select 1 from public.permit_reviews r
      join public.permit_records p on p.record_no = r.permit_record_no
      where r.id = permit_review_attachments.review_id
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

create policy "active users can delete review attachments"
  on public.permit_review_attachments for delete to authenticated
  using (
    exists (
      select 1 from public.permit_reviews r
      join public.permit_records p on p.record_no = r.permit_record_no
      where r.id = permit_review_attachments.review_id
    )
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and status = 'active'
    )
  );

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'permit-review-attachments',
  'permit-review-attachments',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Upload and remove operations also read object rows. The uploader can see pending
-- objects, and staff can see abandoned pending rows when cleaning up a permit.
create policy "active users can read review attachment objects"
  on storage.objects for select to authenticated
  using (
    storage.objects.bucket_id = 'permit-review-attachments'
    and exists (
      select 1
      from public.permit_review_attachments a
      join public.permit_reviews r on r.id = a.review_id
      join public.permit_records p on p.record_no = r.permit_record_no
      join public.profiles profile on profile.id = (select auth.uid())
      where a.object_path = storage.objects.name
        and (a.state = 'ready' or a.created_by = (select auth.uid())
             or a.created_at < now() - interval '15 minutes')
        and profile.status = 'active'
    )
  );

create policy "active users can upload review attachment objects"
  on storage.objects for insert to authenticated
  with check (
    storage.objects.bucket_id = 'permit-review-attachments'
    and exists (
      select 1
      from public.permit_review_attachments a
      join public.permit_reviews r on r.id = a.review_id
      join public.permit_records p on p.record_no = r.permit_record_no
      join public.profiles profile on profile.id = (select auth.uid())
      where a.object_path = storage.objects.name
        and a.created_by = (select auth.uid())
        and a.state = 'pending'
        and profile.status = 'active'
    )
  );

create policy "active users can delete review attachment objects"
  on storage.objects for delete to authenticated
  using (
    storage.objects.bucket_id = 'permit-review-attachments'
    and exists (
      select 1
      from public.permit_review_attachments a
      join public.permit_reviews r on r.id = a.review_id
      join public.permit_records p on p.record_no = r.permit_record_no
      join public.profiles profile on profile.id = (select auth.uid())
      where a.object_path = storage.objects.name and profile.status = 'active'
    )
  );
