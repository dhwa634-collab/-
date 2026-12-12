alter table public.direct_messages
  add column if not exists hidden_for uuid[] not null default '{}'::uuid[];

grant update (hidden_for)
  on table public.direct_messages to authenticated;

create or replace function public.guard_direct_message_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public, auth
as $function$
declare
  v_user uuid := auth.uid();
  v_soft_deleting boolean;
  v_local_hiding boolean;
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  v_local_hiding := new.hidden_for is distinct from old.hidden_for;
  if v_local_hiding then
    if old.deleted_at is not null
       or (v_user <> old.sender_id and v_user <> old.receiver_id)
       or new.hidden_for is distinct from
          array_append(coalesce(old.hidden_for, '{}'::uuid[]), v_user)
       or new.deleted_at is distinct from old.deleted_at
       or new.deleted_by is distinct from old.deleted_by
       or new.body is distinct from old.body
       or new.edited_at is distinct from old.edited_at then
      raise exception 'Only a participant may hide a message for themselves'
        using errcode = '42501';
    end if;
    return new;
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

create or replace function public.hide_direct_messages_for_me(
  p_message_ids uuid[]
)
returns setof uuid
language plpgsql
set search_path = pg_catalog, public, auth
as $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  return query
    update public.direct_messages dm
       set hidden_for = array_append(
         coalesce(dm.hidden_for, '{}'::uuid[]), v_user
       )
     where dm.id = any(coalesce(p_message_ids, '{}'::uuid[]))
       and (dm.sender_id = v_user or dm.receiver_id = v_user)
       and dm.deleted_at is null
       and not (coalesce(dm.hidden_for, '{}'::uuid[]) @> array[v_user])
    returning dm.id;
end;
$function$;

revoke all on function public.hide_direct_messages_for_me(uuid[]) from public;
grant execute on function public.hide_direct_messages_for_me(uuid[])
  to authenticated;
