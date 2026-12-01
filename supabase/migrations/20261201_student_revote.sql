-- v5: Run in Supabase SQL Editor AFTER the existing v4 migration.
-- This does NOT erase any existing votes when installed.
-- Students may cancel ONLY their own submitted ballot, and ONLY while voting is open.
-- The Edge Function verifies the student's opaque session and calls this with service_role.

create or replace function public.cancel_art_ballot(p_student uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_phase text;
begin
  -- Protect the entire operation from a simultaneous change to the voting phase.
  select phase into v_phase
  from public.settings
  where id = 1
  for share;

  if v_phase is distinct from 'voting' then
    raise exception '투표 진행 중에만 제출을 취소할 수 있습니다.';
  end if;

  -- Serialize cancellations for the same student.
  perform 1 from public.students where id = p_student for update;
  if not found then
    raise exception '등록되지 않은 학생입니다.';
  end if;

  if not exists (
    select 1 from public.vote_submissions where student_id = p_student
  ) then
    raise exception '취소할 최종 제출 기록이 없습니다.';
  end if;

  delete from public.votes where voter_id = p_student;
  delete from public.vote_submissions where student_id = p_student;
end;
$$;

revoke all on function public.cancel_art_ballot(uuid) from public, anon, authenticated;
grant execute on function public.cancel_art_ballot(uuid) to service_role;
