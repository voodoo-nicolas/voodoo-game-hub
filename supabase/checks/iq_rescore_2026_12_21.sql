-- IQ Test: repair the scores of finished tests that held questions with a second right answer
-- (2026-12-21; players: CAMINO / CAMION, the snake is the only one with no legs, sentences with two
-- right orders). Run by the owner in the Supabase SQL editor (Claude has no production access),
-- AFTER the Edge Functions of the same date are deployed.
--
-- What it does: every WRONG answer to one of those questions is left out, and the section is scored
-- again with the maths of supabase/functions/_shared/irt.ts + engine.ts scoreIQ. Nobody can lose:
-- right answers stay, a section is only rewritten if its score goes UP, its number of answers is
-- kept, its margin (se) never grows and a test is never newly flagged. Practice tests are repaired
-- in their stored result only. Blitz / Daily / duel points are not touched.
-- Same rules as supabase/functions/_shared/unfair.ts (_tests/unfair_test.ts compares the lists).
--
-- Run STEP 1, look at the list, then STEP 2. STEP 3 undoes it. Each step on its own:
-- select its lines and press Run. Everything lives in the schema iq_fix_20261221, which the app
-- can't reach.

-- ================================================================ STEP 1: work it out (no score changes)
begin;
create schema iq_fix_20261221;
revoke all on schema iq_fix_20261221 from public;
set local search_path = iq_fix_20261221, public;

-- the other right answers per word / sentence
create table also_right as
select g.gid, w.key as asked, w.value as others
from jsonb_each($j${
 "anagram": {
  "bird": [
   "drib"
  ],
  "bridge": [
   "begird"
  ],
  "brush": [
   "burhs",
   "shrub"
  ],
  "flame": [
   "fleam"
  ],
  "king": [
   "gink"
  ],
  "kitchen": [
   "chetnik",
   "thicken"
  ],
  "mountain": [
   "antimuon"
  ],
  "picture": [
   "cuprite"
  ],
  "treasure": [
   "austerer"
  ],
  "tree": [
   "rete",
   "teer"
  ],
  "umbrella": [
   "umbellar"
  ],
  "winter": [
   "twiner"
  ],
  "ballena": [
   "aballen",
   "balenla",
   "llenaba"
  ],
  "bosque": [
   "boques"
  ],
  "caballo": [
   "blocala",
   "bollaca"
  ],
  "cabeza": [
   "cazabe"
  ],
  "camino": [
   "camion",
   "comian",
   "comina",
   "minoca",
   "nomica"
  ],
  "campo": [
   "compa"
  ],
  "carretera": [
   "acerrarte",
   "carrearte",
   "carretear",
   "tarrecera",
   "terracear"
  ],
  "chocolate": [
   "chocatelo",
   "cochatelo"
  ],
  "ciudad": [
   "acudid",
   "aducid",
   "cuidad"
  ],
  "conejo": [
   "encojo",
   "oncejo"
  ],
  "cuchara": [
   "acuchar",
   "cachuar",
   "cauchar",
   "chucara"
  ],
  "escalera": [
   "acareles",
   "aceleras",
   "acerales",
   "acerelas",
   "aclarese",
   "arecelas",
   "caersela",
   "calesera",
   "careales",
   "careelas",
   "carlease",
   "clarease",
   "creasela",
   "escalare",
   "esclarea",
   "laceares",
   "lacearse",
   "lacerase",
   "recaelas",
   "recalase",
   "recesala",
   "resacale",
   "resecala"
  ],
  "esqueleto": [
   "estoquele",
   "toquesele"
  ],
  "estrella": [
   "lastrele",
   "restalle",
   "retalles",
   "sellarte",
   "talleres",
   "trallese"
  ],
  "hospital": [
   "hoplitas"
  ],
  "invierno": [
   "vinieron"
  ],
  "libro": [
   "birlo",
   "briol",
   "libor"
  ],
  "madera": [
   "adarme",
   "ademar",
   "adrame",
   "amerad",
   "aradme",
   "ardame",
   "madrea",
   "maread",
   "medara",
   "merada",
   "ramead",
   "reamad",
   "redama",
   "remada"
  ],
  "mariposa": [
   "airampos",
   "aparimos",
   "aporisma",
   "arimaspo",
   "pairamos",
   "pariamos",
   "piaramos"
  ],
  "mono": [
   "nomo"
  ],
  "naranja": [
   "najaran"
  ],
  "nieve": [
   "envie",
   "viene",
   "vinee"
  ],
  "nube": [
   "buen",
   "nebu"
  ],
  "pescado": [
   "cospead",
   "descopa",
   "pecados"
  ],
  "pozo": [
   "zopo"
  ],
  "puente": [
   "entupe",
   "puntee",
   "puteen"
  ],
  "queso": [
   "soque"
  ],
  "silla": [
   "illas",
   "lilas"
  ],
  "sombrero": [
   "borremos",
   "robremos"
  ],
  "taza": [
   "zata"
  ],
  "temporada": [
   "adoptarme",
   "atrompead",
   "empotrada",
   "trampeado",
   "trompeada"
  ],
  "tomate": [
   "motate",
   "moteta",
   "tatemo"
  ],
  "tormenta": [
   "montarte",
   "tramonte"
  ]
 },
 "unscramble": {
  "The bus to town leaves at noon.": [
   "The bus leaves to town at noon."
  ],
  "The baker sold bread to all the neighbours.": [
   "The baker sold all the bread to neighbours.",
   "The baker sold the bread to all neighbours."
  ],
  "I forgot my umbrella on the train.": [
   "I forgot the umbrella on my train."
  ],
  "She always reads a story before going to bed.": [
   "She reads a story always before going to bed."
  ],
  "Not only did she win the race, but she also broke the record.": [
   "Not only did she win the race, but also she broke the record."
  ],
  "She not only speaks French but also writes it.": [
   "She speaks not only French but also writes it.",
   "She not only writes French but also speaks it.",
   "She writes not only French but also speaks it."
  ],
  "What surprised me most was how quiet the city was.": [
   "What most surprised me was how quiet the city was."
  ],
  "Ella toma un vaso de agua.": [
   "Ella de un vaso toma agua.",
   "Ella toma de un vaso agua."
  ],
  "El colectivo al centro sale al mediodía.": [
   "El colectivo sale al centro al mediodía."
  ],
  "Nuestra profesora nos tomó un examen difícil el viernes.": [
   "Nuestra profesora nos tomó un difícil examen el viernes."
  ],
  "Él terminó la tarea antes de la cena.": [
   "Él la tarea terminó antes de la cena."
  ],
  "La película que vimos ayer era larguísima.": [
   "La película que ayer vimos era larguísima."
  ],
  "El tren llegó tarde por la tormenta.": [
   "El tren tarde llegó por la tormenta."
  ],
  "La científica que descubrió la vacuna ganó un premio.": [
   "La vacuna que descubrió la científica ganó un premio."
  ],
  "No solo ganó la carrera, sino que también rompió el récord.": [
   "No solo ganó la carrera, sino que rompió también el récord.",
   "No ganó solo la carrera, sino que también rompió el récord.",
   "No ganó solo la carrera, sino que rompió también el récord."
  ],
  "Cuando terminó la película, todos nos quedamos en silencio.": [
   "Cuando terminó la película, nos quedamos todos en silencio."
  ],
  "Aunque estudié mucho, el examen me pareció complicado.": [
   "Aunque estudié mucho, me pareció el examen complicado."
  ],
  "La casa donde nací queda lejos del centro.": [
   "La casa donde nací lejos queda del centro."
  ]
 }
}$j$::jsonb) g(gid, m), jsonb_each(g.m) w;

create table standout as select unnest(array['whale', 'bat', 'penguin', 'ostrich', 'snake', 'cobra', 'turtle', 'eel', 'shark', 'ant', 'ballena', 'murciélago', 'pingüino', 'avestruz', 'serpiente', 'tortuga', 'anguila', 'tiburón', 'hormiga']) as w;

create function unfair(p_gid text, k jsonb, p_d int) returns boolean language plpgsql stable as $f$
declare why text := k->>'why'; m text[];
begin
  if p_gid in ('oddword', 'oddquick') then
    if coalesce((k->'key'->>'rev')::int, 1) >= 2 then return false; end if;
    if why is null then return p_d >= 8; end if;
    if exists (select 1 from unnest(array['a whale is a mammal', 'a spider has 8', 'a salamander is', 'a shark is a fish', 'bamboo is a giant', 'la ballena es un mam', 'la araña tiene 8', 'la salamandra es', 'el tiburón es un pez', 'el bambú es una']) t where position(t in why) > 0) then return true; end if;
    m := regexp_match(why, '^(.*?) (?:are all|son) .*: ([^:]*)\.$');
    return m is not null and m[2] = any(array['mammals', 'birds', 'fish', 'insects', 'reptiles', 'mamíferos', 'aves', 'peces', 'insectos'])
      and exists (select 1 from unnest(string_to_array(m[1], ', ')) x join iq_fix_20261221.standout s on s.w = x);
  end if;
  return exists (
    select 1 from iq_fix_20261221.also_right a, jsonb_array_elements_text(a.others) o
    where a.gid = p_gid and a.asked = k->'key'->'v'->>0 and not (k->'key'->'v') ? o);
end $f$;

-- finished IQ tests with at least one wrong answer to an unfair question
create table hit as
select distinct r.session_id
from public.responses r join public.sessions s on s.id = r.session_id
where r.gid in ('anagram', 'unscramble', 'oddword') and r.u = 0 and r.answered_at is not null
  and s.mode = 'iq' and s.status in ('done', 'abandoned') and unfair(r.gid, r.answer_key, r.d);

-- the answers that count in those tests (older key fixes: session.ts KEY_REV)
create table ans as
select r.session_id, r.sec, r.gid, r.d, r.u, r.conf::text::float8 as conf,
  r.a::text::float8 as a, -2.5 + (r.d - 1) * (5.5::float8 / 9) as b,
  case when coalesce((r.answer_key->>'k')::int, 0) > 0 then 1::float8 / (r.answer_key->>'k')::int else 0 end as c
from public.responses r join hit h using (session_id)
where r.answered_at is not null and r.gid <> 'recall'
  and not (r.u = 0 and unfair(r.gid, r.answer_key, r.d))
  and not (coalesce((r.answer_key->'key'->>'rev')::int, 1) <
        case r.gid when 'topview' then 3 when 'natclass' then 2 when 'natodd' then 2 when 'analogy' then 2 when 'letters' then 2 else 1 end
      and r.d >= case r.gid when 'natclass' then 7 when 'natodd' then 8 when 'analogy' then 10 when 'letters' then 9 else 0 end);

-- ability: EAP on a -4..4 grid with a N(0,1) prior
create table eap as
with g as (select -4 + i * 0.05::float8 as x from generate_series(0, 160) i),
ll as (
  select a.session_id, a.sec, g.x, -g.x * g.x / 2 + sum(case when a.u = 1 then ln(p.p) else ln(1 - p.p) end) as l
  from ans a cross join g
  cross join lateral (select greatest(1e-6::float8, least(1 - 1e-6::float8, a.c + (1 - a.c) / (1 + exp(-a.a * (g.x - a.b))))) as p) p
  group by 1, 2, 3),
w as (select session_id, sec, x, exp(l - max(l) over (partition by session_id, sec)) as w from ll),
m as (select session_id, sec, sum(x * w) / sum(w) as theta from w group by 1, 2)
select m.session_id, m.sec, m.theta, sqrt(sum((w.x - m.theta) ^ 2 * w.w) / sum(w.w)) as se
from m join w using (session_id, sec) group by 1, 2, 3;

-- how well the answers fit (lz), from 15 answers up
create table fit as
select a.session_id, a.sec, count(*)::int as n, avg(a.u)::float8 as acc,
  case when count(*) >= 15 and sum(p.p * (1 - p.p) * ln(p.p / (1 - p.p)) ^ 2) > 0 then
    sum((case when a.u = 1 then ln(p.p) else ln(1 - p.p) end) - (p.p * ln(p.p) + (1 - p.p) * ln(1 - p.p)))
      / sqrt(sum(p.p * (1 - p.p) * ln(p.p / (1 - p.p)) ^ 2)) else 0 end as lz
from ans a join eap e using (session_id, sec)
cross join lateral (select greatest(1e-6::float8, least(1 - 1e-6::float8, a.c + (1 - a.c) / (1 + exp(-a.a * (e.theta - a.b))))) as p) p
group by 1, 2;

-- Intrapersonal: how well confidence tells right from wrong, blended with "Will you remember?"
create table self as
with r as (select a.* from ans a join public.sessions s on s.id = a.session_id where s.scope = 'SELF'),
c as (select session_id, count(*) filter (where u = 1) as nc, count(*) filter (where u = 0) as nw, avg(u)::float8 as acc, avg(coalesce(conf, 0)) as mc from r group by 1),
p as (select x.session_id, sum(case when coalesce(x.conf, 0) > coalesce(y.conf, 0) then 1 when coalesce(x.conf, 0) = coalesce(y.conf, 0) then .5 else 0 end)::float8 as s
      from r x join r y on y.session_id = x.session_id and x.u = 1 and y.u = 0 group by 1),
a as (select c.*, p.s / (c.nc * c.nw) as auc from c left join p using (session_id)),
q as (select a.*, auc / (2 - auc) as q1, 2 * auc * auc / (1 + auc) as q2 from a),
v as (select q.*, sqrt(greatest(1e-6::float8, (auc * (1 - auc) + (nc - 1) * (q1 - auc * auc) + (nw - 1) * (q2 - auc * auc)) / (nc * nw))) as ase from q),
t as (select v.*, coalesce(least(3, greatest(-3, (auc - 0.68) / 0.08)), 0)::float8 as th,
        (case when auc is not null and acc >= 0.35 and nc >= 3 and nw >= 3 then least(1.5, greatest(0.2, ase / 0.08)) else 1.5 end)::float8 as tse from v),
k as (select s.id as session_id, count(*) as kn, avg(abs((e->>'g')::float8 - (e->>'s')::float8) / (e->>'n')::float8) as err
      from public.sessions s join hit h on h.session_id = s.id, jsonb_array_elements(coalesce(s.state->'recall', '[]'::jsonb)) e group by 1),
z as (select t.*, k.kn, least(3, greatest(-3, (0.2 - k.err) / 0.1))::float8 as rt, least(1.5, greatest(0.5, 1.5 / sqrt(k.kn)))::float8 as rse from t left join k using (session_id))
select session_id, acc, auc, mc - acc as bias, th as conf_theta,
  case when kn is null then th else (th / (tse * tse) + rt / (rse * rse)) / (1 / (tse * tse) + 1 / (rse * rse)) end as theta,
  case when kn is null then tse else 1 / sqrt(1 / (tse * tse) + 1 / (rse * rse)) end as se
from z;

-- one line per section whose score goes up
create table fix as
with n as (
  select e.session_id, e.sec, e.theta, e.se, f.lz, f.acc, null::float8 as auc, null::float8 as bias, null::float8 as conf_theta
  from eap e join fit f using (session_id, sec) join public.sessions s on s.id = e.session_id where s.scope <> 'SELF'
  union all select session_id, 'SELF', theta, se, 0, acc, auc, bias, conf_theta from self)
select n.*, s.user_id, s.ranked, (s.result->'secs'->n.sec->>'theta')::float8 as old_theta,
  least(n.se, (s.result->'secs'->n.sec->>'se')::float8) as new_se,
  coalesce((s.result->'secs'->n.sec->>'misfit')::boolean, false) and n.lz < -2.5 as new_misfit
from n join public.sessions s on s.id = n.session_id
where n.theta > (s.result->'secs'->n.sec->>'theta')::float8 + 1e-9;

-- the rows as they are now, for STEP 3
create table old_scores as select ss.* from public.section_scores ss join fix f on f.session_id = ss.session_id and f.sec = ss.sec;
create table old_results as select s.id, s.result from public.sessions s where s.id in (select session_id from fix);
commit;

-- the list to look at: score before and after, best improvement first
select p.nick, f.sec as section, f.ranked, s.started_at::date as day,
  round(100 + 15 * f.old_theta) as before, round(100 + 15 * f.theta) as after
from iq_fix_20261221.fix f join public.sessions s on s.id = f.session_id left join public.profiles p on p.id = f.user_id
order by f.ranked desc, f.theta - f.old_theta desc;

-- ================================================================ STEP 2: write the repaired scores
begin;
update public.section_scores ss set theta = f.theta, se = least(ss.se, f.new_se::real), auc = coalesce(f.auc::real, ss.auc), bias = coalesce(f.bias::real, ss.bias),
  flagged = ss.flagged and (f.new_misfit or coalesce((s.result->>'flagged')::boolean, false))
from iq_fix_20261221.fix f join public.sessions s on s.id = f.session_id
where ss.session_id = f.session_id and ss.sec = f.sec and ss.theta < f.theta::real;

update public.sessions s set result = jsonb_set(s.result, '{secs}', (s.result->'secs') || x.secs) || jsonb_build_object('rescored', to_char(now() at time zone 'utc', 'YYYY-MM-DD'))
from (select f.session_id, jsonb_object_agg(f.sec, (o.result->'secs'->f.sec) || jsonb_build_object('theta', f.theta, 'se', f.new_se, 'acc', f.acc, 'misfit', f.new_misfit)
        || case when f.sec = 'SELF' then jsonb_strip_nulls(jsonb_build_object('auc', f.auc, 'bias', f.bias,
             'confTheta', case when (o.result->'secs'->'SELF') ? 'confTheta' then f.conf_theta end)) else jsonb_build_object('lz', f.lz) end) as secs
      from iq_fix_20261221.fix f join public.sessions o on o.id = f.session_id group by 1) x
where s.id = x.session_id;

-- the whole-test score over Logic, Spatial and Language
update public.sessions s set result = jsonb_set(s.result, '{composite}', jsonb_build_object('theta', c.theta, 'se', c.se))
from (select f.id, sum((v.value->>'theta')::float8) / sqrt(count(*) + count(*) * (count(*) - 1) * 0.5) as theta,
        sqrt(sum((v.value->>'se')::float8 ^ 2)) / sqrt(count(*) + count(*) * (count(*) - 1) * 0.5) as se
      from (select id, result from public.sessions where id in (select session_id from iq_fix_20261221.fix)) f, jsonb_each(f.result->'secs') v
      where v.key in ('LOG', 'SPA', 'LIN') group by 1 having count(*) >= 2) c
where s.id = c.id;
commit;

select count(*) as sections_repaired, count(distinct session_id) as tests, count(distinct user_id) as players from iq_fix_20261221.fix;

-- ================================================================ STEP 3: only to undo STEP 2
-- begin;
-- update public.section_scores ss set theta = o.theta, se = o.se, auc = o.auc, bias = o.bias, flagged = o.flagged
--   from iq_fix_20261221.old_scores o where o.session_id = ss.session_id and o.sec = ss.sec;
-- update public.sessions s set result = o.result from iq_fix_20261221.old_results o where o.id = s.id;
-- commit;
