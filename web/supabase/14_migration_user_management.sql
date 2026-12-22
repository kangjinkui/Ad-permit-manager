-- 기존 업무 기록을 보존하면서 계정 보관과 관리자 권한 변경을 지원한다.
begin;

alter table public.profiles
  add column if not exists archived_at timestamptz;

alter table public.profiles
  drop constraint if exists profiles_archived_account_check;
alter table public.profiles
  add constraint profiles_archived_account_check
  check (archived_at is null or (status = 'rejected' and role = 'staff'));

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

commit;
