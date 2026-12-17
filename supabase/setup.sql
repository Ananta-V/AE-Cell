-- Fresh Supabase project only. Already applied to xnuubxqhpyxkfhrvupju.
begin;
-- ae_private_registration_intake
create schema ae_private;
revoke all on schema ae_private from public, anon, authenticated;
create table ae_private.registrations (
 id uuid primary key default gen_random_uuid(),
 created_at timestamptz not null default now(),
 full_name text not null check (char_length(full_name) between 1 and 120 and full_name !~ '[<>[:cntrl:]]' and full_name ~ '[^[:space:]]'),
 email text not null unique check (char_length(email)<=254 and email ~ '^[a-z0-9_+%-]+([.][a-z0-9_+%-]+)*@[a-z0-9]([a-z0-9-]*[a-z0-9])?([.][a-z0-9]([a-z0-9-]*[a-z0-9])?)*[.][a-z]{2,63}$')
);
alter table ae_private.registrations enable row level security;
revoke all on ae_private.registrations from public,anon,authenticated;
create function public.ae_register(p_name text,p_email text) returns void language sql security definer set search_path='' as $$
 insert into ae_private.registrations(full_name,email) values (btrim(regexp_replace(p_name,'[[:space:]]+',' ','g')),lower(btrim(p_email))) on conflict(email) do nothing;
$$;
revoke all on function public.ae_register(text,text) from public,anon,authenticated;
grant execute on function public.ae_register(text,text) to anon,authenticated;

-- complete_ae_cell_form
lock table ae_private.registrations in access exclusive mode;
drop function public.ae_register(text,text);
alter table ae_private.registrations rename column full_name to leader_name;
alter table ae_private.registrations
 add chapter_name text not null,
 add college text not null,
 add phone text not null check(phone ~ '^\+[1-9][0-9]{6,14}$'),
 add entrepreneurship_definition text not null,
 add reason_to_join_ecell text not null,
 add is_current_leader boolean not null check(is_current_leader),
 add contact_consent boolean not null check(contact_consent);
create function ae_private.clean_field(v text,lim integer) returns text language plpgsql immutable set search_path='' as $$
declare clean text := btrim(regexp_replace(normalize(v), '[[:space:] ]+',' ','g'));
begin
 if clean is null or length(clean) not between 1 and lim or clean ~ '[<>[:cntrl:]\u200B\u202A-\u202E\u2066-\u2069\uFEFF]' then
 raise exception 'Invalid registration field' using errcode='22023'; end if;
 return clean;
end $$;
create function public.ae_register(leader_name text,chapter_name text,college text,email text,phone text,entrepreneurship_definition text,reason_to_join_ecell text,is_current_leader boolean,contact_consent boolean)
returns void language sql security definer set search_path='' as $$
 insert into ae_private.registrations(leader_name,chapter_name,college,email,phone,entrepreneurship_definition,reason_to_join_ecell,is_current_leader,contact_consent)
 values(ae_private.clean_field($1,120),ae_private.clean_field($2,160),ae_private.clean_field($3,160),lower(btrim($4)),regexp_replace(ae_private.clean_field($5,24),'[ ()-]','','g'),ae_private.clean_field($6,1500),ae_private.clean_field($7,1500),$8,$9)
 on conflict do nothing;
$$;
revoke all on function public.ae_register from public,anon,authenticated;
grant execute on function public.ae_register to anon,authenticated;
notify pgrst,'reload schema';

-- validate_all_registration_writes_and_restrict_rpc
create function ae_private.normalize_registration() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 new.leader_name:=ae_private.clean_field(new.leader_name,120);
 new.chapter_name:=ae_private.clean_field(new.chapter_name,160);
 new.college:=ae_private.clean_field(new.college,160);
 new.entrepreneurship_definition:=ae_private.clean_field(new.entrepreneurship_definition,1500);
 new.reason_to_join_ecell:=ae_private.clean_field(new.reason_to_join_ecell,1500);
 new.email:=lower(ae_private.clean_field(new.email,254));
 new.phone:=ae_private.clean_field(new.phone,24);
 if new.phone !~ '^\+[0-9 ()-]+$' then raise exception 'Invalid phone' using errcode='22023'; end if;
 new.phone:=regexp_replace(new.phone,'[ ()-]','','g');
 return new;
end $$;
revoke execute on function ae_private.normalize_registration from public,anon,authenticated;
create trigger normalize_registration before insert or update on ae_private.registrations for each row execute function ae_private.normalize_registration();
grant usage on schema ae_private to anon,authenticated;
revoke all on function ae_private.clean_field(text,integer) from public;
grant execute on function ae_private.clean_field(text,integer) to anon,authenticated;
grant insert(leader_name,chapter_name,college,email,phone,entrepreneurship_definition,reason_to_join_ecell,is_current_leader,contact_consent) on ae_private.registrations to anon,authenticated;
create policy registration_intake on ae_private.registrations for insert to anon,authenticated with check (is_current_leader and contact_consent);
create or replace function public.ae_register(leader_name text,chapter_name text,college text,email text,phone text,entrepreneurship_definition text,reason_to_join_ecell text,is_current_leader boolean,contact_consent boolean)
returns void language sql security invoker set search_path='' as $$
 insert into ae_private.registrations(leader_name,chapter_name,college,email,phone,entrepreneurship_definition,reason_to_join_ecell,is_current_leader,contact_consent)
 values($1,$2,$3,$4,$5,$6,$7,$8,$9) on conflict do nothing;
$$;
comment on table ae_private.registrations is 'AE-CELL chapter registrations. The first submission per normalized email is retained. Contact only for registration and launch follow-up.';
notify pgrst,'reload schema';
commit;
