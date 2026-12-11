alter table public.direct_messages
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid;

drop policy if exists direct_messages_update_participants_soft_delete
  on public.direct_messages;
create policy direct_messages_update_participants_soft_delete
on public.direct_messages
for update to authenticated
using (
  (select auth.uid()) is not null
  and (
    (select auth.uid()) = sender_id
    or (select auth.uid()) = receiver_id
  )
)
with check (
  (select auth.uid()) is not null
  and (
    (select auth.uid()) = sender_id
    or (select auth.uid()) = receiver_id
  )
);

revoke update on table public.direct_messages from authenticated;
grant update (body, edited_at, deleted_at, deleted_by)
  on table public.direct_messages to authenticated;

create or replace function public.guard_direct_message_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public, auth
as $function$
declare
  v_user uuid := auth.uid();
  v_soft_deleting boolean;
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  v_soft_deleting := old.deleted_at is null and new.deleted_at is not null;

  if old.deleted_at is not null then
    if new.deleted_at is distinct from old.deleted_at
       or new.deleted_by is distinct from old.deleted_by
       or new.body is distinct from old.body
       or new.edited_at is distinct from old.edited_at then
      raise exception 'Deleted messages cannot be changed';
    end if;
  elsif v_soft_deleting then
    if (v_user <> old.sender_id and v_user <> old.receiver_id)
       or new.deleted_by is distinct from v_user then
      raise exception 'Only a chat participant can delete this message'
        using errcode = '42501';
    end if;

    if old.sender_id <> v_user
       and (new.body is distinct from old.body
         or new.edited_at is distinct from old.edited_at) then
      raise exception 'Only the sender can edit a message'
        using errcode = '42501';
    end if;

    new.body := 'تم حذف الرسالة';
    new.edited_at := null;
  else
    if new.deleted_at is distinct from old.deleted_at
       or new.deleted_by is distinct from old.deleted_by then
      raise exception 'Invalid message deletion state';
    end if;

    if old.sender_id <> v_user
       and (new.body is distinct from old.body
         or new.edited_at is distinct from old.edited_at) then
      raise exception 'Only the sender can edit a message'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$function$;

drop trigger if exists direct_messages_guard_update
  on public.direct_messages;
create trigger direct_messages_guard_update
before update on public.direct_messages
for each row execute function public.guard_direct_message_update();
