-- =====================================================================
-- Zugriffsstatistik ohne Personendaten
--
-- Gezählt wird nur «was, an welchem Tag, wie oft» plus der letzte
-- Zeitpunkt. Keine IP-Adressen, keine Benutzer- oder Sitzungs-IDs,
-- keine Inhalte. Die Zahlen bleiben bestehen, wenn Sitzungen gelöscht
-- werden.
-- =====================================================================

create table private.usage_daily (
  day      date        not null,
  event    text        not null check (event in (
             'aufruf_start', 'aufruf_brett', 'aufruf_sitzung', 'aufruf_datenschutz',
             'sitzung_erstellt', 'beitritt_coach', 'beitritt_teilnehmer'
           )),
  count    integer     not null default 0,
  last_at  timestamptz not null default now(),
  primary key (day, event)
);
comment on table private.usage_daily is 'Anonyme Tageszähler (keine Personendaten).';
revoke all on private.usage_daily from public, anon, authenticated;

-- Zählt ein Ereignis für den heutigen Tag (Zeitzone Europe/Zurich).
create or replace function private.usage_hit(p_event text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.usage_daily as u (day, event, count, last_at)
  values ((now() at time zone 'Europe/Zurich')::date, p_event, 1, now())
  on conflict (day, event) do update set count = u.count + 1, last_at = now();
$$;
revoke execute on function private.usage_hit(text) from public, anon, authenticated;

-- Seitenaufrufe aus dem Browser (anon). Nur feste Seitennamen; maximal
-- 5000 Aufrufe pro Seite und Tag, damit niemand die Zahlen aufblähen kann.
create or replace function public.record_visit(p_page text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event text := 'aufruf_' || p_page;
begin
  if p_page not in ('start', 'brett', 'sitzung', 'datenschutz') then
    return;
  end if;
  if exists (
    select 1 from private.usage_daily
    where day = (now() at time zone 'Europe/Zurich')::date and event = v_event and count >= 5000
  ) then
    return;
  end if;
  perform private.usage_hit(v_event);
end;
$$;
revoke execute on function public.record_visit(text) from public;
grant execute on function public.record_visit(text) to anon, authenticated;

-- Serverseitige Ereignisse (Edge Functions mit Service-Role)
create or replace function public.record_usage(p_event text)
returns void
language sql
security definer
set search_path = ''
as $$ select private.usage_hit(p_event) $$;
revoke execute on function public.record_usage(text) from public, anon, authenticated;
grant execute on function public.record_usage(text) to service_role;

-- Auswertung: im SQL Editor  select * from private.usage_overview;
create or replace view private.usage_overview as
select
  day                                                                         as tag,
  coalesce(sum(count) filter (where event like 'aufruf_%'), 0)::int            as seitenaufrufe,
  coalesce(sum(count) filter (where event = 'aufruf_sitzung'), 0)::int         as aufrufe_sitzungslink,
  coalesce(sum(count) filter (where event = 'aufruf_brett'), 0)::int           as aufrufe_lokales_brett,
  coalesce(sum(count) filter (where event = 'sitzung_erstellt'), 0)::int       as sitzungen_erstellt,
  coalesce(sum(count) filter (where event = 'beitritt_teilnehmer'), 0)::int    as beitritte_klienten,
  to_char(max(last_at) at time zone 'Europe/Zurich', 'YYYY-MM-DD HH24:MI')    as zuletzt
from private.usage_daily
group by day
order by day desc;
revoke all on private.usage_overview from public, anon, authenticated;
