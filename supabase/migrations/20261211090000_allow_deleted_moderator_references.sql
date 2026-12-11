alter table public.chat_user_mutes
  alter column created_by drop not null;

alter table public.chat_user_mutes
  drop constraint if exists chat_user_mutes_created_by_fkey;

alter table public.chat_user_mutes
  add constraint chat_user_mutes_created_by_fkey
  foreign key (created_by) references auth.users(id) on delete set null;

alter table public.chat_user_bans
  alter column created_by drop not null;

alter table public.chat_user_bans
  drop constraint if exists chat_user_bans_created_by_fkey;

alter table public.chat_user_bans
  add constraint chat_user_bans_created_by_fkey
  foreign key (created_by) references auth.users(id) on delete set null;
