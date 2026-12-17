-- voseá — Supabase schema
--
-- In your Supabase project: Database → SQL Editor → New query, paste this
-- whole file, and click Run. It creates the "verbs" and "words" tables and
-- the row-level security policies that keep each signed-in user's rows
-- private to them (nobody, including you as project owner, can query
-- another user's rows through the public API — RLS enforces this at the
-- database level). Every statement is safe to run again later (create-if-
-- not-exists tables/indexes, drop-then-recreate policies), so re-running
-- this whole file after a future update won't error on things that already
-- exist.

create extension if not exists pgcrypto;

create table if not exists public.verbs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  infinitive text not null,
  definition text default '',
  type text default '-ar',
  irregular boolean not null default false,
  pattern text default '',
  reflexive boolean not null default false,
  transitivity text not null default 'transitivo',
  preposicion text default '',
  auxiliar boolean not null default false,
  gustar_like boolean not null default false,
  known boolean not null default false,
  known_forms jsonb not null default '{}'::jsonb,
  forms_en jsonb not null default '{}'::jsonb,
  forms_en_sig text not null default '',
  forms jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.verbs enable row level security;

-- Each policy checks the row's user_id against the calling user's own id
-- (auth.uid()), so a signed-in user can only ever see or touch their own rows.
-- "drop ... if exists" first makes this whole file safe to run again.
drop policy if exists "select own verbs" on public.verbs;
create policy "select own verbs" on public.verbs
  for select using (auth.uid() = user_id);

drop policy if exists "insert own verbs" on public.verbs;
create policy "insert own verbs" on public.verbs
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own verbs" on public.verbs;
create policy "update own verbs" on public.verbs
  for update using (auth.uid() = user_id);

drop policy if exists "delete own verbs" on public.verbs;
create policy "delete own verbs" on public.verbs
  for delete using (auth.uid() = user_id);

create index if not exists verbs_user_id_idx on public.verbs (user_id);

-- ---------------------------------------------------------------------------
-- Irregularity tags — replaces the old plain "irregular" true/false column
-- with one of four kinds, so "type" (ending class: -ar/-er/-ir) and
-- "irregularity" (what KIND of irregular, if any) no longer both try to
-- express "irregular" and collide in the UI. "reflexive" stays its own
-- separate flag, unaffected by this.
--   regular            — follows the standard -ar/-er/-ir pattern throughout
--   cambio de raíz     — regular endings, but the stressed stem vowel
--                        changes (e→ie, o→ue, e→i) in the "boot" forms
--   irregular (yo)     — only the "yo" form breaks the pattern; other
--                        persons stay regular (or nearly so)
--   irregular (total)  — doesn't fit a single clean pattern across most
--                        tenses (ser, ir, haber, and their compounds)
-- ---------------------------------------------------------------------------

alter table public.verbs add column if not exists irregularity text not null default 'regular';

-- Backfill the correct tag for the 42 starter verbs, since the old boolean
-- can't tell us *which* kind of irregular a verb was. This updates by
-- infinitive, so it corrects rows from the starter seed regardless of when
-- they were added; a custom verb you've added yourself that isn't in this
-- list keeps the 'regular' default until you set it from the edit form.
update public.verbs set irregularity = 'irregular (total)'
  where infinitive in ('ser', 'ir', 'irse', 'haber', 'ver');
update public.verbs set irregularity = 'cambio de raíz'
  where infinitive in ('tener', 'poder', 'decir', 'venir', 'querer', 'seguir', 'encontrar', 'llover', 'nevar');
update public.verbs set irregularity = 'irregular (yo)'
  where infinitive in ('estar', 'hacer', 'saber', 'conocer', 'nacer', 'dar', 'poner', 'parecer');
-- everything else (including spelling-only changes like llegar/practicar/creer,
-- and the participle-only escribir) defaults to 'regular', which is already
-- what the column default gives them.

-- "type" used to have a 4th value, "irregular", as a catch-all for verbs
-- that didn't fit -ar/-er/-ir cleanly — but every Spanish infinitive really
-- does end in one of those three, so this straightens out the 4 starter
-- verbs that had been tagged that way.
update public.verbs set type = '-er' where infinitive in ('ser', 'haber');
update public.verbs set type = '-ir' where infinitive in ('ir', 'irse');

alter table public.verbs drop column if exists irregular;

-- ---------------------------------------------------------------------------
-- New tenses/moods: pretérito imperfecto de subjuntivo ("subjPasado", e.g.
-- "hablara") and the affirmative imperative ("imperativo": vos/usted/
-- nosotros/ustedes, e.g. "hablá"). Both live as extra keys inside the
-- existing "forms" jsonb column, so no new columns are needed — this just
-- merges the correct values into each of the 42 starter verbs you already
-- have saved, matched by infinitive. "haber" gets a subjPasado but no
-- imperativo (there is no natural everyday command form for it), and the
-- impersonal weather verbs ("llover", "nevar") get only the one impersonal
-- subjPasado form, since you cannot command the weather. A custom verb
-- you added yourself keeps working exactly as before; it just will not
-- have these two new rows filled in until you add them from the edit form.
-- ---------------------------------------------------------------------------

update public.verbs set forms = forms || '{"subjPasado":{"yo":"fuera","vos":"fueras","el":"fuera","nosotros":"fuéramos","ellos":"fueran"},"imperativo":{"vos":"sé","usted":"sea","nosotros":"seamos","ustedes":"sean"}}'::jsonb where infinitive = 'ser';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"estuviera","vos":"estuvieras","el":"estuviera","nosotros":"estuviéramos","ellos":"estuvieran"},"imperativo":{"vos":"está","usted":"esté","nosotros":"estemos","ustedes":"estén"}}'::jsonb where infinitive = 'estar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"tuviera","vos":"tuvieras","el":"tuviera","nosotros":"tuviéramos","ellos":"tuvieran"},"imperativo":{"vos":"tené","usted":"tenga","nosotros":"tengamos","ustedes":"tengan"}}'::jsonb where infinitive = 'tener';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"hiciera","vos":"hicieras","el":"hiciera","nosotros":"hiciéramos","ellos":"hicieran"},"imperativo":{"vos":"hacé","usted":"haga","nosotros":"hagamos","ustedes":"hagan"}}'::jsonb where infinitive = 'hacer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"pudiera","vos":"pudieras","el":"pudiera","nosotros":"pudiéramos","ellos":"pudieran"},"imperativo":{"vos":"podé","usted":"pueda","nosotros":"podamos","ustedes":"puedan"}}'::jsonb where infinitive = 'poder';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"dijera","vos":"dijeras","el":"dijera","nosotros":"dijéramos","ellos":"dijeran"},"imperativo":{"vos":"decí","usted":"diga","nosotros":"digamos","ustedes":"digan"}}'::jsonb where infinitive = 'decir';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"fuera","vos":"fueras","el":"fuera","nosotros":"fuéramos","ellos":"fueran"},"imperativo":{"vos":"andá","usted":"vaya","nosotros":"vamos","ustedes":"vayan"}}'::jsonb where infinitive = 'ir';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"viniera","vos":"vinieras","el":"viniera","nosotros":"viniéramos","ellos":"vinieran"},"imperativo":{"vos":"vení","usted":"venga","nosotros":"vengamos","ustedes":"vengan"}}'::jsonb where infinitive = 'venir';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"quisiera","vos":"quisieras","el":"quisiera","nosotros":"quisiéramos","ellos":"quisieran"},"imperativo":{"vos":"queré","usted":"quiera","nosotros":"queramos","ustedes":"quieran"}}'::jsonb where infinitive = 'querer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"me levantara","vos":"te levantaras","el":"se levantara","nosotros":"nos levantáramos","ellos":"se levantaran"},"imperativo":{"vos":"levantate","usted":"se levante","nosotros":"nos levantemos","ustedes":"se levanten"}}'::jsonb where infinitive = 'levantarse';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"hubiera","vos":"hubieras","el":"hubiera","nosotros":"hubiéramos","ellos":"hubieran"}}'::jsonb where infinitive = 'haber';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"corriera","vos":"corrieras","el":"corriera","nosotros":"corriéramos","ellos":"corrieran"},"imperativo":{"vos":"corré","usted":"corra","nosotros":"corramos","ustedes":"corran"}}'::jsonb where infinitive = 'correr';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"viera","vos":"vieras","el":"viera","nosotros":"viéramos","ellos":"vieran"},"imperativo":{"vos":"ve","usted":"vea","nosotros":"veamos","ustedes":"vean"}}'::jsonb where infinitive = 'ver';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"subiera","vos":"subieras","el":"subiera","nosotros":"subiéramos","ellos":"subieran"},"imperativo":{"vos":"subí","usted":"suba","nosotros":"subamos","ustedes":"suban"}}'::jsonb where infinitive = 'subir';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"supiera","vos":"supieras","el":"supiera","nosotros":"supiéramos","ellos":"supieran"},"imperativo":{"vos":"sabé","usted":"sepa","nosotros":"sepamos","ustedes":"sepan"}}'::jsonb where infinitive = 'saber';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"conociera","vos":"conocieras","el":"conociera","nosotros":"conociéramos","ellos":"conocieran"},"imperativo":{"vos":"conocé","usted":"conozca","nosotros":"conozcamos","ustedes":"conozcan"}}'::jsonb where infinitive = 'conocer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"usara","vos":"usaras","el":"usara","nosotros":"usáramos","ellos":"usaran"},"imperativo":{"vos":"usá","usted":"use","nosotros":"usemos","ustedes":"usen"}}'::jsonb where infinitive = 'usar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"naciera","vos":"nacieras","el":"naciera","nosotros":"naciéramos","ellos":"nacieran"},"imperativo":{"vos":"nacé","usted":"nazca","nosotros":"nazcamos","ustedes":"nazcan"}}'::jsonb where infinitive = 'nacer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"nadara","vos":"nadaras","el":"nadara","nosotros":"nadáramos","ellos":"nadaran"},"imperativo":{"vos":"nadá","usted":"nade","nosotros":"nademos","ustedes":"naden"}}'::jsonb where infinitive = 'nadar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"comiera","vos":"comieras","el":"comiera","nosotros":"comiéramos","ellos":"comieran"},"imperativo":{"vos":"comé","usted":"coma","nosotros":"comamos","ustedes":"coman"}}'::jsonb where infinitive = 'comer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"diera","vos":"dieras","el":"diera","nosotros":"diéramos","ellos":"dieran"},"imperativo":{"vos":"da","usted":"dé","nosotros":"demos","ustedes":"den"}}'::jsonb where infinitive = 'dar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"llegara","vos":"llegaras","el":"llegara","nosotros":"llegáramos","ellos":"llegaran"},"imperativo":{"vos":"llegá","usted":"llegue","nosotros":"lleguemos","ustedes":"lleguen"}}'::jsonb where infinitive = 'llegar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"pasara","vos":"pasaras","el":"pasara","nosotros":"pasáramos","ellos":"pasaran"},"imperativo":{"vos":"pasá","usted":"pase","nosotros":"pasemos","ustedes":"pasen"}}'::jsonb where infinitive = 'pasar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"debiera","vos":"debieras","el":"debiera","nosotros":"debiéramos","ellos":"debieran"},"imperativo":{"vos":"debé","usted":"deba","nosotros":"debamos","ustedes":"deban"}}'::jsonb where infinitive = 'deber';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"pusiera","vos":"pusieras","el":"pusiera","nosotros":"pusiéramos","ellos":"pusieran"},"imperativo":{"vos":"poné","usted":"ponga","nosotros":"pongamos","ustedes":"pongan"}}'::jsonb where infinitive = 'poner';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"pareciera","vos":"parecieras","el":"pareciera","nosotros":"pareciéramos","ellos":"parecieran"},"imperativo":{"vos":"parecé","usted":"parezca","nosotros":"parezcamos","ustedes":"parezcan"}}'::jsonb where infinitive = 'parecer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"quedara","vos":"quedaras","el":"quedara","nosotros":"quedáramos","ellos":"quedaran"},"imperativo":{"vos":"quedá","usted":"quede","nosotros":"quedemos","ustedes":"queden"}}'::jsonb where infinitive = 'quedar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"creyera","vos":"creyeras","el":"creyera","nosotros":"creyéramos","ellos":"creyeran"},"imperativo":{"vos":"creé","usted":"crea","nosotros":"creamos","ustedes":"crean"}}'::jsonb where infinitive = 'creer';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"hablara","vos":"hablaras","el":"hablara","nosotros":"habláramos","ellos":"hablaran"},"imperativo":{"vos":"hablá","usted":"hable","nosotros":"hablemos","ustedes":"hablen"}}'::jsonb where infinitive = 'hablar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"llevara","vos":"llevaras","el":"llevara","nosotros":"lleváramos","ellos":"llevaran"},"imperativo":{"vos":"llevá","usted":"lleve","nosotros":"llevemos","ustedes":"lleven"}}'::jsonb where infinitive = 'llevar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"dejara","vos":"dejaras","el":"dejara","nosotros":"dejáramos","ellos":"dejaran"},"imperativo":{"vos":"dejá","usted":"deje","nosotros":"dejemos","ustedes":"dejen"}}'::jsonb where infinitive = 'dejar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"siguiera","vos":"siguieras","el":"siguiera","nosotros":"siguiéramos","ellos":"siguieran"},"imperativo":{"vos":"seguí","usted":"siga","nosotros":"sigamos","ustedes":"sigan"}}'::jsonb where infinitive = 'seguir';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"encontrara","vos":"encontraras","el":"encontrara","nosotros":"encontráramos","ellos":"encontraran"},"imperativo":{"vos":"encontrá","usted":"encuentre","nosotros":"encontremos","ustedes":"encuentren"}}'::jsonb where infinitive = 'encontrar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"llamara","vos":"llamaras","el":"llamara","nosotros":"llamáramos","ellos":"llamaran"},"imperativo":{"vos":"llamá","usted":"llame","nosotros":"llamemos","ustedes":"llamen"}}'::jsonb where infinitive = 'llamar';
update public.verbs set forms = jsonb_set(forms, '{impersonal,subjPasado}', '"lloviera"'::jsonb) where infinitive = 'llover';
update public.verbs set forms = jsonb_set(forms, '{impersonal,subjPasado}', '"nevara"'::jsonb) where infinitive = 'nevar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"me fuera","vos":"te fueras","el":"se fuera","nosotros":"nos fuéramos","ellos":"se fueran"},"imperativo":{"vos":"andate","usted":"se vaya","nosotros":"vámonos","ustedes":"se vayan"}}'::jsonb where infinitive = 'irse';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"me llamara","vos":"te llamaras","el":"se llamara","nosotros":"nos llamáramos","ellos":"se llamaran"},"imperativo":{"vos":"llamate","usted":"se llame","nosotros":"nos llamemos","ustedes":"se llamen"}}'::jsonb where infinitive = 'llamarse';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"aprendiera","vos":"aprendieras","el":"aprendiera","nosotros":"aprendiéramos","ellos":"aprendieran"},"imperativo":{"vos":"aprendé","usted":"aprenda","nosotros":"aprendamos","ustedes":"aprendan"}}'::jsonb where infinitive = 'aprender';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"practicara","vos":"practicaras","el":"practicara","nosotros":"practicáramos","ellos":"practicaran"},"imperativo":{"vos":"practicá","usted":"practique","nosotros":"practiquemos","ustedes":"practiquen"}}'::jsonb where infinitive = 'practicar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"estudiara","vos":"estudiaras","el":"estudiara","nosotros":"estudiáramos","ellos":"estudiaran"},"imperativo":{"vos":"estudiá","usted":"estudie","nosotros":"estudiemos","ustedes":"estudien"}}'::jsonb where infinitive = 'estudiar';
update public.verbs set forms = forms || '{"subjPasado":{"yo":"escribiera","vos":"escribieras","el":"escribiera","nosotros":"escribiéramos","ellos":"escribieran"},"imperativo":{"vos":"escribí","usted":"escriba","nosotros":"escribamos","ustedes":"escriban"}}'::jsonb where infinitive = 'escribir';

-- ---------------------------------------------------------------------------
-- Three more verb tags:
--   transitivity  — transitivo / intransitivo / ambos (takes a direct object,
--                   doesn't, or commonly does both — e.g. "comer algo" vs.
--                   "¿comiste?")
--   preposicion   — a fixed preposition the verb idiomatically pairs with,
--                   where the preposition changes or narrows the meaning
--                   (creer EN algo, dejar DE hacer algo, ir A + infinitivo).
--                   Free text, blank when there's no single fixed one.
--   auxiliar      — true for verbs that combine with an infinitive/gerundio/
--                   participio to build another construction rather than
--                   standing alone (haber + participio, ir a + infinitivo,
--                   estar + gerundio, poder/deber/querer + infinitivo,
--                   tener que + infinitivo, ser + participio for the passive).
-- ---------------------------------------------------------------------------

alter table public.verbs add column if not exists transitivity text not null default 'transitivo';
alter table public.verbs add column if not exists preposicion text default '';
alter table public.verbs add column if not exists auxiliar boolean not null default false;

update public.verbs set transitivity = 'intransitivo'
  where infinitive in ('ser', 'estar', 'ir', 'venir', 'levantarse', 'haber', 'correr', 'nacer', 'nadar',
                        'llegar', 'parecer', 'quedar', 'llover', 'nevar', 'irse', 'llamarse');
update public.verbs set transitivity = 'ambos'
  where infinitive in ('subir', 'comer', 'pasar', 'hablar');
-- everything else (decir, tener, hacer, poder, querer, ver, saber, conocer,
-- usar, dar, deber, poner, creer, llevar, dejar, seguir, encontrar, llamar,
-- aprender, practicar, estudiar, escribir) keeps the 'transitivo' default.

update public.verbs set preposicion = 'a' where infinitive in ('ir', 'llegar', 'subir', 'aprender');
update public.verbs set preposicion = 'de' where infinitive = 'dejar';
update public.verbs set preposicion = 'en' where infinitive in ('quedar', 'creer');
update public.verbs set preposicion = 'por' where infinitive = 'pasar';

update public.verbs set auxiliar = true
  where infinitive in ('ser', 'estar', 'tener', 'poder', 'ir', 'querer', 'haber', 'deber');

-- ---------------------------------------------------------------------------
-- gustar_like — a fourth tag for "gustar-type" verbs: grammatically regular
-- (or ordinarily irregular) verbs that conjugate normally in every person,
-- but that are typically USED with the liked/affected thing as the subject
-- and the person as an indirect-object pronoun (me/te/le/nos/les) instead
-- of as the subject — "Me gusta el café," not "Yo gusto el café." The
-- conjugation table doesn't capture that, which is exactly why this is a
-- separate filterable flag rather than a value inside "irregularity" or
-- "transitivity".
-- ---------------------------------------------------------------------------

alter table public.verbs add column if not exists gustar_like boolean not null default false;

update public.verbs set gustar_like = true
  where infinitive in ('gustar', 'encantar', 'apasionar', 'interesar', 'molestar', 'fascinar',
                        'faltar', 'doler', 'importar', 'parecer', 'aburrir', 'sorprender');

-- ---------------------------------------------------------------------------
-- also_personal_use — only meaningful when gustar_like is also true. Some
-- gustar-type verbs (parecer being the clearest example: "Me parece
-- interesante" is dative, but "Vos parecés cansado" is an equally common
-- use of the exact same stored forms, with the experiencer as the
-- grammatical SUBJECT rather than a dative object) genuinely have both
-- readings in everyday use, unlike gustar/doler/etc. which are dative-only
-- in practice. This flag lets the detail card offer a personal-use/dative-
-- use tab for just those verbs, without touching the stored forms or
-- gustar_like itself. Defaults to false for every verb, gustar-type or
-- not — an explicit per-verb opt-in, not a blanket change.
--
-- Named "personal" rather than "normal": both constructions are equally
-- grammatical, so calling one of them "normal" wrongly implies the other
-- (dative) is somehow deficient. "Personal" names the actual grammatical
-- distinction — the experiencer surfaces as a personal subject instead of
-- a dative object — without ranking one use over the other.
-- ---------------------------------------------------------------------------

alter table public.verbs add column if not exists also_personal_use boolean not null default false;

-- One-time rename from an earlier column called also_normal_use, for
-- accounts that already ran that version of this file. Safe to run
-- whether or not that column ever existed.
do $$
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'verbs' and column_name = 'also_normal_use'
  ) then
    execute 'update public.verbs set also_personal_use = also_normal_use';
    execute 'alter table public.verbs drop column also_normal_use';
  end if;
end $$;

update public.verbs set also_personal_use = true where infinitive = 'parecer';

-- ---------------------------------------------------------------------------
-- Vocabulario — general words (nouns, adjectives, adverbs...), kept separate
-- from verb conjugations. Same private-per-user pattern as "verbs" above.
-- ---------------------------------------------------------------------------

create table if not exists public.words (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  word text not null,
  definition text default '',
  part_of_speech text default 'sustantivo',
  gender text default '',
  notes text default '',
  example text default '',
  known boolean not null default false,
  created_at timestamptz not null default now()
);

-- for accounts whose "words" table predates the notes/example columns
alter table public.words add column if not exists notes text default '';
alter table public.words add column if not exists example text default '';

alter table public.words enable row level security;

drop policy if exists "select own words" on public.words;
create policy "select own words" on public.words
  for select using (auth.uid() = user_id);

drop policy if exists "insert own words" on public.words;
create policy "insert own words" on public.words
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own words" on public.words;
create policy "update own words" on public.words
  for update using (auth.uid() = user_id);

drop policy if exists "delete own words" on public.words;
create policy "delete own words" on public.words
  for delete using (auth.uid() = user_id);

create index if not exists words_user_id_idx on public.words (user_id);

-- ---------------------------------------------------------------------------
-- Frases — short common phrases/expressions, kept separate from single-word
-- vocabulary. Verbs get grammatical tags (irregularity, transitivity...);
-- words get part_of_speech/gender; a phrase doesn't have a single part of
-- speech or grammatical gender, so instead of stretching "words" to cover
-- it, phrases get their own facets — the ones actually useful for filtering
-- a phrase collection:
--   function  — its communicative role: saludo / despedida / cortesía /
--               acuerdo / desacuerdo / sorpresa / pregunta / muletilla /
--               otro. This is the phrase equivalent of a word's
--               part_of_speech — the one facet that organizes the content.
--   register  — neutro / coloquial / lunfardo. Genuinely useful in Buenos
--               Aires specifically, where textbook Spanish and everyday
--               street Spanish diverge a lot.
--   idiomatic + literal — mirrors the also_personal_use pattern above
--               (a boolean flag, plus a field only meaningful when it's
--               true): idiomatic marks a phrase whose meaning isn't
--               guessable word-by-word (e.g. "ni en pedo"), and literal
--               holds the word-by-word gloss for just those, blank
--               otherwise.
-- Same private-per-user RLS pattern as verbs/words above.
-- ---------------------------------------------------------------------------

create table if not exists public.phrases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  phrase text not null,
  definition text default '',
  function text not null default 'otro',
  register text not null default 'neutro',
  idiomatic boolean not null default false,
  literal text default '',
  notes text default '',
  example text default '',
  known boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.phrases enable row level security;

drop policy if exists "select own phrases" on public.phrases;
create policy "select own phrases" on public.phrases
  for select using (auth.uid() = user_id);

drop policy if exists "insert own phrases" on public.phrases;
create policy "insert own phrases" on public.phrases
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own phrases" on public.phrases;
create policy "update own phrases" on public.phrases
  for update using (auth.uid() = user_id);

drop policy if exists "delete own phrases" on public.phrases;
create policy "delete own phrases" on public.phrases
  for delete using (auth.uid() = user_id);

create index if not exists phrases_user_id_idx on public.phrases (user_id);

-- ---------------------------------------------------------------------------
-- Self-assessed mastery flag ("known" / "sabido" — 2026-09-28, mason's
-- wife's ask while drilling flashcards off an imported list). Deliberately
-- binary, not a spectrum: an item is either marked known ("Sabido") or not
-- yet, with "not yet" as the default for every existing and future row.
-- Reuses the same boolean-flag filter machinery as reflexive/auxiliar/
-- gustar_like/idiomatic above (app.js's flagOk()-based "Sabido" chip), and
-- is set from a single on/off toggle under each flashcard and on each
-- detail page (app.js's setItemKnown()).
--
-- This is per-person PROGRESS, not part of the content. It needs no table
-- of its own: every verbs/words/phrases row already belongs to exactly one
-- user (RLS above), so each person's "known" lives on their own copy. The
-- only way content crosses between accounts is via list_items snapshots
-- (sharing a list, then importing it), and app.js strips "known" out of
-- every snapshot and every shared-list import (listSnapshot()), so the
-- recipient always starts at "todavía no". The one-time update at the end
-- of this block cleans any snapshot written by the first version of this
-- feature, before that stripping existed.
--
-- The three `create table` blocks above already include this column
-- directly for a brand-new install; these three statements are what
-- actually add it to an existing database like this one.
-- ---------------------------------------------------------------------------

alter table public.verbs add column if not exists known boolean not null default false;
alter table public.words add column if not exists known boolean not null default false;
alter table public.phrases add column if not exists known boolean not null default false;

-- Per-form marks for verbs (2026-09-28, same day): a verb flashcard is one
-- conjugated form, so its Sabido toggle marks just that form, stored here as
-- { "<formKey>": true } — e.g. {"presente|yo": true, "imperativo|vos": true,
-- "gerundio": true}. Independent of `known` above (the whole-verb mark); a
-- card counts as known if either is set. Per-person progress like `known`,
-- so also stripped from list snapshots (app.js listSnapshot()).
alter table public.verbs add column if not exists known_forms jsonb not null default '{}'::jsonb;

-- English for each conjugated form (2026-09-28): { "<formKey>": "I have" },
-- same keys as known_forms, written by the verb-gloss Edge Function via
-- app.js (generateVerbGloss) so a verb flashcard's answer side can show
-- "(I have)" under "tengo" instead of the infinitive's definition.
-- forms_en_sig fingerprints the forms/definition the glosses were made
-- from; the app regenerates only when it no longer matches. Unlike known /
-- known_forms this is CONTENT, not progress, so it's kept in list
-- snapshots — a shared verb arrives with its English already filled in.
alter table public.verbs add column if not exists forms_en jsonb not null default '{}'::jsonb;
alter table public.verbs add column if not exists forms_en_sig text not null default '';

-- Usage notes + an example sentence for verbs (added 2026-10-01), the same
-- two optional fields words and phrases already have. mason: verbs need a
-- note/example "to help indicate alternative usage as with the
-- vocabulary" — a verb's definition is its everyday meaning, and the
-- sense a list uses it in (correr un perfil, picar topes) goes here.
alter table public.verbs add column if not exists notes text default '';
alter table public.verbs add column if not exists example text default '';

-- Shared, app-wide "truth" for verb English (2026-09-28, mason: "the first
-- instance of a verb on the server is truth and the translated
-- conjugations use that version of the infinitive definition (even if the
-- user has entered a different definition on their account)"). One row per
-- (infinitive, mode) — mode 'gustar' when the card shows "me parece / me
-- parecen", 'personal' when it shows "parezco" — holding the definition of
-- whoever created it first plus the English for every form seen so far.
-- The verb-gloss Edge Function reads it first and only asks Claude for
-- forms it doesn't have yet (always with the canonical definition); each
-- account then keeps its own copy in verbs.forms_en above.
-- No RLS policies on purpose: only the Edge Function (service role, which
-- bypasses RLS) can read or write it — so no app user can change the
-- truth. To correct a bad gloss, edit the row here in the dashboard (Table
-- Editor → verb_gloss_canon), then bump VERB_GLOSS_VERSION in app.js so
-- every account's stored copy refreshes from it (cache hits, no cost).
create table if not exists public.verb_gloss_canon (
  infinitive_key text not null,
  mode text not null default 'personal' check (mode in ('personal', 'gustar')),
  definition text not null default '',
  glosses jsonb not null default '{}'::jsonb,
  forms_es jsonb not null default '{}'::jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (infinitive_key, mode)
);

alter table public.verb_gloss_canon enable row level security;

-- Insert-or-merge in one atomic statement. `excluded.glosses || c.glosses`
-- lets EXISTING keys win (jsonb || takes the right-hand value on a
-- clash), so the first gloss stored for a form is never overwritten, even
-- if two requests race. The definition is only ever set on insert.
create or replace function public.verb_gloss_merge(
  p_key text, p_mode text, p_definition text, p_glosses jsonb, p_forms_es jsonb, p_user uuid
) returns public.verb_gloss_canon
language sql
as $$
  insert into public.verb_gloss_canon as c (infinitive_key, mode, definition, glosses, forms_es, created_by)
  values (p_key, p_mode, coalesce(p_definition, ''), coalesce(p_glosses, '{}'::jsonb), coalesce(p_forms_es, '{}'::jsonb), p_user)
  on conflict (infinitive_key, mode) do update
    set glosses = excluded.glosses || c.glosses,
        forms_es = excluded.forms_es || c.forms_es,
        updated_at = now()
  returning *;
$$;

revoke all on function public.verb_gloss_merge(text, text, text, jsonb, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.verb_gloss_merge(text, text, text, jsonb, jsonb, uuid) to service_role;

-- One-time cleanup (safe to re-run — matches nothing once clean): remove
-- "known" from any list snapshot that captured it. `data - 'known'` drops
-- that one key from the jsonb and leaves everything else untouched. Must run
-- AFTER the list_items table exists; it's declared further down in this
-- file, so on a brand-new install this runs against a table that doesn't
-- exist yet — hence the to_regclass() guard.
do $$
begin
  if to_regclass('public.list_items') is not null then
    update public.list_items set data = data - 'known' - 'known_forms'
      where data ? 'known' or data ? 'known_forms';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Shared lists — a named, curated subset of your own verbs/words that you can
-- hand to someone else (your wife, a friend) via a link, without giving them
-- any access to the rest of your account.
--
-- Sharing works on SNAPSHOTS, not live references: when you add a verb/word
-- to a list, its data is copied into list_items.data as-is at that moment.
-- This keeps the RLS story simple (a shared list never has to reach into
-- your private "verbs"/"words" tables to render), and it means a shared list
-- is a stable, intentional set rather than a moving target that changes
-- underneath the recipient if you later edit your own copy.
--
-- Recipients read a list through the get_shared_list() function below, NOT
-- through a table policy — see the comment above that function for why.
-- ---------------------------------------------------------------------------

create table if not exists public.lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  owner_label text default '',
  share_token text not null unique default encode(gen_random_bytes(16), 'hex'),
  share_enabled boolean not null default true,
  created_at timestamptz not null default now()
);

-- Lists originally had a "kind" column restricting a list to only verbs or
-- only words. Dropped: a list is just a named bag of list_items, and each
-- item already carries its own item_type ('verb'/'word'), so a single list
-- (e.g. "Cocina") can hold both the verbs and the vocabulary that matter for
-- that setting. Safe to run even on a fresh install, where the column was
-- never created in the first place.
alter table public.lists drop column if exists kind;

alter table public.lists enable row level security;

-- Only the owner can see/manage their own lists through the normal table
-- policies. This is deliberately NOT where sharing happens (see above).
drop policy if exists "select own lists" on public.lists;
create policy "select own lists" on public.lists
  for select using (auth.uid() = user_id);

drop policy if exists "insert own lists" on public.lists;
create policy "insert own lists" on public.lists
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own lists" on public.lists;
create policy "update own lists" on public.lists
  for update using (auth.uid() = user_id);

drop policy if exists "delete own lists" on public.lists;
create policy "delete own lists" on public.lists
  for delete using (auth.uid() = user_id);

create index if not exists lists_user_id_idx on public.lists (user_id);

create table if not exists public.list_items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.lists(id) on delete cascade,
  item_type text not null check (item_type in ('verb', 'word')),
  data jsonb not null,
  created_at timestamptz not null default now()
);

-- Widen the item_type check to allow 'phrase' too, for accounts whose
-- list_items table was created before phrases existed. Postgres won't let
-- an existing check constraint be altered in place, so the old one is
-- dropped and recreated with the extra value — safe to run whether or not
-- the table was just created fresh above (which already gets the wider
-- constraint some Postgres versions don't accept as identical, hence
-- re-stating it explicitly rather than assuming the inline check already
-- matches).
alter table public.list_items drop constraint if exists list_items_item_type_check;
alter table public.list_items add constraint list_items_item_type_check
  check (item_type in ('verb', 'word', 'phrase'));

alter table public.list_items enable row level security;

-- A list_item's own row has no user_id, so its policies check ownership by
-- looking up the parent list instead.
drop policy if exists "select own list items" on public.list_items;
create policy "select own list items" on public.list_items
  for select using (exists (
    select 1 from public.lists l where l.id = list_id and l.user_id = auth.uid()
  ));

drop policy if exists "insert own list items" on public.list_items;
create policy "insert own list items" on public.list_items
  for insert with check (exists (
    select 1 from public.lists l where l.id = list_id and l.user_id = auth.uid()
  ));

drop policy if exists "delete own list items" on public.list_items;
create policy "delete own list items" on public.list_items
  for delete using (exists (
    select 1 from public.lists l where l.id = list_id and l.user_id = auth.uid()
  ));

create index if not exists list_items_list_id_idx on public.list_items (list_id);

-- Reading a SHARED list (one you don't own) deliberately does NOT go through
-- a table-level RLS policy. A policy like "using (share_enabled = true)"
-- would make every enabled shared list on the whole site readable by anyone
-- holding the anon key, not just people who were actually given the link —
-- RLS can't tell "the caller filtered by the right token" from "the caller
-- listed the whole table," it only sees the row. A security-definer function
-- that takes the token as an argument and does the equality check itself
-- doesn't have that problem: it only ever returns the one list matching the
-- exact token you pass in, so knowing the (long, random) token is genuinely
-- required, the same way a link with a secret path segment would be.
-- Postgres won't let create-or-replace change a function's return columns,
-- so the old (kind-including) signature is dropped first — safe to run
-- whether or not that version was ever installed.
drop function if exists public.get_shared_list(text);

create function public.get_shared_list(p_token text)
returns table (
  list_id uuid,
  list_name text,
  owner_label text,
  item_type text,
  data jsonb
)
language sql
security definer
set search_path = public
stable
as $$
  select l.id, l.name, l.owner_label, i.item_type, i.data
  from public.lists l
  join public.list_items i on i.list_id = l.id
  where l.share_token = p_token and l.share_enabled = true;
$$;

grant execute on function public.get_shared_list(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Per-user app settings. For now this is just the UI language — separate
-- from the language of your verbs/vocabulary, which always stays Spanish
-- (that's the material being studied). This only controls the app's own
-- instructional text: labels, buttons, badges/tags, empty states, and so
-- on, so a newer learner can read the interface itself in English while a
-- more advanced one can keep it in Castellano.
--
-- One row per user, so user_id is the primary key here (not a separate id
-- column with a user_id foreign key like the other tables) — there's only
-- ever one settings row per person, upserted in place rather than inserted
-- fresh each time.
-- ---------------------------------------------------------------------------

create table if not exists public.user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  lang text not null default 'en' check (lang in ('en', 'es')),
  updated_at timestamptz not null default now()
);

-- Changed 2026-09-26 (mason's ask): the app's default UI language is now
-- English, not Spanish. This only matters for a signed-in account that has
-- never touched Settings, and only sets what a brand-new row gets — it does
-- NOT touch any row that already exists (so it won't silently flip anyone's
-- already-chosen language preference). The `create table if not exists`
-- above won't re-run against an existing database, hence this separate
-- `alter column ... set default`, safe to re-run. See app.js's
-- LANG_LOCAL_KEY/loadUserSettings() for the two matching client-side
-- defaults that changed alongside this one.
alter table public.user_settings alter column lang set default 'en';

-- Added 2026-09-25, alongside moving the flashcard voice picker into the
-- Settings modal: which Azure Rioplatense voice (see the tts-cache bucket
-- below) a person hears is now an account-level preference synced the same
-- way `lang` is, rather than a device-only localStorage value — see
-- setTtsVoice()/loadUserSettings() in app.js.
alter table public.user_settings
  add column if not exists tts_voice text not null default 'elena' check (tts_voice in ('elena', 'tomas'));

alter table public.user_settings enable row level security;

drop policy if exists "select own settings" on public.user_settings;
create policy "select own settings" on public.user_settings
  for select using (auth.uid() = user_id);

drop policy if exists "insert own settings" on public.user_settings;
create policy "insert own settings" on public.user_settings
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own settings" on public.user_settings;
create policy "update own settings" on public.user_settings
  for update using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Text-to-speech audio cache (added 2026-09-25). Holds one .mp3 per unique
-- (voice, text) pair ever spoken by the app — see supabase/functions/tts/
-- and the project brief's "Planned feature: Text-to-speech" section for the
-- full design. No table is needed for this: the Edge Function content-
-- addresses each clip by a hash of voice+text as its Storage path, so the
-- existence of that path IS the cache entry.
--
-- Marked public so a cached clip's URL can be played directly by <audio>/
-- new Audio() with no auth round-trip — Supabase serves a public bucket's
-- objects without checking storage.objects RLS at all, which is why no
-- select policy is added below. No insert/update/delete policy is added
-- either: the only writer is the tts Edge Function, which uses the
-- service-role/secret key and so bypasses RLS entirely — ordinary users
-- (anon or authenticated) get no direct write access to this bucket.
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('tts-cache', 'tts-cache', true)
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Backup / delete / restore of a person's own content (added 2026-10-01,
-- mason: "If the user backs up it creates a restorable version of their
-- content on the server including 'known' tags. If they delete then it
-- deletes their content in the app but not their restore. If they restore
-- and they have content in the app that is redundant then the user has to
-- choose if it should overwrite with the restore or prefer the 'active'
-- content.") Settings → Respaldo in the app calls the four functions below.
--
-- One backup per person (a new backup replaces the old one). It holds that
-- person's verbs, words, phrases and lists (with their items), including
-- Sabido (known / known_forms) and the stored English per form — unlike a
-- shared list, which never carries known. Settings (language, voice) are
-- not content and are left out. Everything runs in SQL, so each operation
-- is a single transaction: a restore that fails halfway changes nothing.
--
-- The functions are SECURITY INVOKER: they run as the signed-in caller, so
-- the normal per-user RLS policies still apply to every row they touch,
-- and auth.uid() scopes each statement to that person.
--
-- "Redundant" = same infinitive / word / phrase, matched the way the app's
-- import does (case-, accent- and surrounding-space-insensitive, see
-- vosea_norm). Lists are matched by name the same way.
--
-- If a column is ever added to verbs/words/phrases/lists, add it to the
-- column lists in vosea_restore_content() too (backups store whole rows,
-- so older backups simply lack the new key and get its default).
-- ---------------------------------------------------------------------------

create table if not exists public.content_backups (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  data jsonb not null,
  counts jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.content_backups enable row level security;

drop policy if exists "select own backup" on public.content_backups;
create policy "select own backup" on public.content_backups
  for select using (auth.uid() = user_id);

drop policy if exists "insert own backup" on public.content_backups;
create policy "insert own backup" on public.content_backups
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own backup" on public.content_backups;
create policy "update own backup" on public.content_backups
  for update using (auth.uid() = user_id);

drop policy if exists "delete own backup" on public.content_backups;
create policy "delete own backup" on public.content_backups
  for delete using (auth.uid() = user_id);

create or replace function public.vosea_norm(s text)
returns text
language sql
immutable
as $$
  select lower(btrim(translate(coalesce(s, ''),
    'ÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇáàäâãéèëêíìïîóòöôõúùüûñç',
    'AAAAAEEEEIIIIOOOOOUUUUNCaaaaaeeeeiiiiooooouuuunc')));
$$;

-- Current content, as jsonb rows without id / user_id / created_at.
create or replace function public.vosea_backup_content()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v jsonb; w jsonb; p jsonb; l jsonb; c jsonb;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into v from public.verbs x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into w from public.words x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into p from public.phrases x where x.user_id = uid;
  select coalesce(jsonb_agg(jsonb_build_object(
      'name', x.name, 'owner_label', x.owner_label, 'share_token', x.share_token, 'share_enabled', x.share_enabled,
      'items', coalesce((select jsonb_agg(jsonb_build_object('item_type', i.item_type, 'data', i.data) order by i.created_at)
                         from public.list_items i where i.list_id = x.id), '[]'))
      order by x.created_at), '[]') into l from public.lists x where x.user_id = uid;
  c := jsonb_build_object('verbs', jsonb_array_length(v), 'words', jsonb_array_length(w),
                          'phrases', jsonb_array_length(p), 'lists', jsonb_array_length(l));
  -- Never replace a backup with an empty one (e.g. backing up right after
  -- deleting everything would otherwise wipe out the only copy).
  if (c->>'verbs')::int + (c->>'words')::int + (c->>'phrases')::int + (c->>'lists')::int = 0 then
    raise exception 'nothing_to_backup';
  end if;
  insert into public.content_backups (user_id, data, counts, created_at)
  values (uid, jsonb_build_object('version', 1, 'verbs', v, 'words', w, 'phrases', p, 'lists', l), c, now())
  on conflict (user_id) do update set data = excluded.data, counts = excluded.counts, created_at = excluded.created_at;
  return c || jsonb_build_object('created_at', now());
end;
$$;

-- Deletes the caller's verbs, words, phrases and lists (list items go with
-- their lists). The backup is NOT touched.
create or replace function public.vosea_delete_content()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  nv int; nw int; np int; nl int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  delete from public.lists where user_id = uid;   get diagnostics nl = row_count;
  delete from public.verbs where user_id = uid;   get diagnostics nv = row_count;
  delete from public.words where user_id = uid;   get diagnostics nw = row_count;
  delete from public.phrases where user_id = uid; get diagnostics np = row_count;
  return jsonb_build_object('verbs', nv, 'words', nw, 'phrases', np, 'lists', nl);
end;
$$;

-- What a restore would do: the backup's date and counts, plus how many of
-- its items already exist in the app (the ones the person must decide on).
create or replace function public.vosea_restore_preview()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  cv int; cw int; cp int; cl int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then return jsonb_build_object('exists', false); end if;
  select count(*) into cv from jsonb_array_elements(b.data->'verbs') r
    where exists (select 1 from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(r->>'infinitive'));
  select count(*) into cw from jsonb_array_elements(b.data->'words') r
    where exists (select 1 from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(r->>'word'));
  select count(*) into cp from jsonb_array_elements(b.data->'phrases') r
    where exists (select 1 from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(r->>'phrase'));
  select count(*) into cl from jsonb_array_elements(b.data->'lists') r
    where exists (select 1 from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name'));
  return jsonb_build_object('exists', true, 'created_at', b.created_at, 'counts', b.counts,
    'conflicts', jsonb_build_object('verbs', cv, 'words', cw, 'phrases', cp, 'lists', cl));
end;
$$;

-- p_prefer: 'backup' (an item that already exists is overwritten with the
-- backup's version, Sabido included) or 'active' (it is left as it is).
-- Items not in the app are always added. Lists: a missing list is
-- recreated (keeping its old share link when that's still free); a list
-- that exists gets the backup's missing items added, and with 'backup' the
-- items it shares with the backup are replaced by the backup's snapshots.
create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    if n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), notes = coalesce(rw.notes, ''), example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd);
end;
$$;

revoke execute on function public.vosea_backup_content() from public, anon;
revoke execute on function public.vosea_delete_content() from public, anon;
revoke execute on function public.vosea_restore_preview() from public, anon;
revoke execute on function public.vosea_restore_content(text) from public, anon;
grant execute on function public.vosea_backup_content() to authenticated;
grant execute on function public.vosea_delete_content() to authenticated;
grant execute on function public.vosea_restore_preview() to authenticated;
grant execute on function public.vosea_restore_content(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Practice log (2026-10-03)
--
-- One row per card shown in a flashcard deck: what it was, how you answered
-- (the Otra vez / Bien switch under the card, optional), and how you got
-- there (time to flip, time on each face, audio plays, coming back to it).
-- It is the history the coming Progreso tab and "Tu historial" panels are
-- built from, so it starts collecting before any of that UI exists.
--
-- Rows are written by the app in small batches, each with a client-made id,
-- so a batch that is re-sent after a dropped connection is simply ignored
-- the second time (insert ... on conflict do nothing).
--
-- item_key is the item's Spanish text, normalised the same way backups
-- match items (vosea_norm), so history still lines up with a word after a
-- delete + restore gives it a new id.
--
-- Private per user, like everything else. "Borrar contenido" leaves it
-- alone. Since 2026-10-10 it's part of backup/restore (see "Backup
-- includes your progress" at the end).
create table if not exists public.practice_log (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  session_id uuid not null,
  shown_at timestamptz not null,
  item_kind text not null check (item_kind in ('verb', 'word', 'phrase')),
  item_id uuid,
  item_key text not null default '',
  form_key text,
  mode text not null default 'leer',
  direction text,
  pass integer not null default 1,
  position integer not null default 0,
  revisit boolean not null default false,
  grade text check (grade in ('bien', 'otra')),
  grade_auto boolean not null default false,
  grade_changes integer not null default 0,
  flipped boolean not null default false,
  flips integer not null default 0,
  ms_to_flip integer,
  ms_front integer not null default 0,
  ms_back integer not null default 0,
  audio_plays integer not null default 0,
  known_before boolean not null default false,
  known_after boolean not null default false,
  device text,
  created_at timestamptz not null default now()
);

alter table public.practice_log enable row level security;

drop policy if exists "select own practice" on public.practice_log;
create policy "select own practice" on public.practice_log
  for select using (auth.uid() = user_id);

drop policy if exists "insert own practice" on public.practice_log;
create policy "insert own practice" on public.practice_log
  for insert with check (auth.uid() = user_id);

drop policy if exists "delete own practice" on public.practice_log;
create policy "delete own practice" on public.practice_log
  for delete using (auth.uid() = user_id);

create index if not exists practice_log_user_shown_idx on public.practice_log (user_id, shown_at desc);
create index if not exists practice_log_user_item_idx on public.practice_log (user_id, item_kind, item_key);

-- Hablar (2026-10-04): details of a spoken answer, on rows with
-- mode = 'hablar' — what Azure heard, its es-AR pronunciation scores, the
-- grade the app suggested and by which rule, recording length and wait.
-- Combined with `grade` (what you ended up with) and `grade_auto` (whether
-- you left the suggestion as it was), this is what the Bien/Otra vez
-- thresholds get re-tuned from. Never contains audio.
alter table public.practice_log add column if not exists speech jsonb;

-- ---------------------------------------------------------------------------
-- Safety (2026-10-05, from the cost/security risk review —
-- claude/vosea-risk-review.md in the project).

-- 1. Per-account daily counter for the Edge Functions that make paid Claude
--    calls (dle-lookup: 150 lookups a day; verb-gloss: 120 Claude calls a
--    day — cache hits don't count). Only the functions (service role) can
--    touch it: RLS is on with no policies, and the bump function is
--    service-role only. Until this has run, the functions just don't count
--    (they allow the call).
create table if not exists public.api_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null default ((now() at time zone 'utc')::date),
  fn text not null,
  count int not null default 0,
  primary key (user_id, day, fn)
);
alter table public.api_usage enable row level security;

-- Adds one and says whether the account is still within its limit today.
create or replace function public.api_usage_bump(p_user uuid, p_fn text, p_limit int)
returns boolean
language sql
as $$
  with up as (
    insert into public.api_usage as u (user_id, day, fn, count)
    values (p_user, (now() at time zone 'utc')::date, p_fn, 1)
    on conflict (user_id, day, fn) do update set count = u.count + 1
    returning u.count as n
  )
  select n <= p_limit from up;
$$;
revoke all on function public.api_usage_bump(uuid, text, int) from public, anon, authenticated;
grant execute on function public.api_usage_bump(uuid, text, int) to service_role;

-- 2. A shared-list link no longer reveals the owner's email address: only
--    the part before the "@" is returned (the app now stores just that for
--    new lists), and existing lists are cleaned up.
create or replace function public.get_shared_list(p_token text)
returns table (
  list_id uuid,
  list_name text,
  owner_label text,
  item_type text,
  data jsonb
)
language sql
security definer
set search_path = public
stable
as $$
  select l.id, l.name, split_part(coalesce(l.owner_label, ''), '@', 1), i.item_type, i.data
  from public.lists l
  join public.list_items i on i.list_id = l.id
  where l.share_token = p_token and l.share_enabled = true;
$$;
grant execute on function public.get_shared_list(text) to anon, authenticated;

update public.lists set owner_label = split_part(owner_label, '@', 1) where owner_label like '%@%';

-- ---------------------------------------------------------------------------
-- Temas (2026-10-06): practice rows for topics (Números, Precios, La hora,
-- Fechas, and the sentence packs) use item_kind 'topic', item_key = the
-- topic's id ('numeros', 'comparativos', ...) and form_key = the range and
-- value ('cientos:515') or the sentence id ('c07'). The topics themselves
-- are built into the app — no table. Until this has run, topic rows wait on
-- the device (the app sends them last, on their own) and nothing else is
-- held up.
alter table public.practice_log drop constraint if exists practice_log_item_kind_check;
alter table public.practice_log add constraint practice_log_item_kind_check
  check (item_kind in ('verb', 'word', 'phrase', 'topic'));

-- ---------------------------------------------------------------------------
-- Jugar (2026-10-06): la racha and the album.
--
-- user_settings.daily_goal: the racha's daily goal (cards per day). The app
-- offers 10 / 20 / 30 / 50; null means the default (20). Until this column
-- exists the goal is kept on each device.
alter table public.user_settings add column if not exists daily_goal integer;
alter table public.user_settings drop constraint if exists user_settings_daily_goal_check;
alter table public.user_settings add constraint user_settings_daily_goal_check
  check (daily_goal is null or daily_goal between 5 and 200);

-- rewards: one row per reward won. `reason` says what won it and is unique
-- per person, so the same reward can't be counted twice (two devices, a
-- retry):
--   racha:<first day of the racha>:<days>   e.g. racha:2026-10-01:7
--   hablar50:<day> / hablar100:<day>          50 / 100 Bien in one Hablar session
--   combo20:<day>                            20 Bien in a row in Hablar
-- `item_id` is the album item it unlocked (the ids are in app.js's ALBUM);
-- null once the album is complete. The item itself is added to the
-- person's own words / phrases and to their list «Álbum» by the app.
-- New kinds of reward (Contrarreloj records, challenges) will widen the
-- reason check below.
create table if not exists public.rewards (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  reason text not null,
  item_id text,
  earned_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (user_id, reason)
);
alter table public.rewards drop constraint if exists rewards_reason_check;
alter table public.rewards add constraint rewards_reason_check
  check (reason ~ '^(racha:\d{4}-\d{2}-\d{2}:\d{1,4}|hablar(50|100):\d{4}-\d{2}-\d{2}|combo20:\d{4}-\d{2}-\d{2})$');
alter table public.rewards drop constraint if exists rewards_item_id_check;
alter table public.rewards add constraint rewards_item_id_check
  check (item_id is null or item_id ~ '^[a-z0-9-]{1,40}$');

alter table public.rewards enable row level security;

drop policy if exists "select own rewards" on public.rewards;
create policy "select own rewards" on public.rewards
  for select using (auth.uid() = user_id);

drop policy if exists "insert own rewards" on public.rewards;
create policy "insert own rewards" on public.rewards
  for insert with check (auth.uid() = user_id);

drop policy if exists "delete own rewards" on public.rewards;
create policy "delete own rewards" on public.rewards
  for delete using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Game records (2026-10-06): one row per game played on the Jugar tab, so
-- records are per account rather than per device (mason). For now only
-- Partida ('partida'); Contrarreloj will add its own `game` value (and use
-- `scope` for which topic / part of the collection). The app saves a game
-- at Terminar and again when it ends, upserting by id; it keeps a copy on
-- the device and sends anything the server doesn't have yet.
create table if not exists public.game_records (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  game text not null,
  scope text,
  started_at timestamptz not null,
  cards integer not null default 0,
  best integer not null default 0,
  ms bigint not null default 0,
  bien integer not null default 0,
  otra integer not null default 0,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
alter table public.game_records drop constraint if exists game_records_game_check;
alter table public.game_records add constraint game_records_game_check
  check (game in ('partida'));
alter table public.game_records drop constraint if exists game_records_values_check;
alter table public.game_records add constraint game_records_values_check
  check (cards between 0 and 100000 and best between 0 and 100000 and bien between 0 and 100000
         and otra between 0 and 100000 and ms between 0 and 86400000
         and (scope is null or char_length(scope) <= 60));

create index if not exists game_records_user_game_idx on public.game_records (user_id, game);

alter table public.game_records enable row level security;

drop policy if exists "select own game records" on public.game_records;
create policy "select own game records" on public.game_records
  for select using (auth.uid() = user_id);

drop policy if exists "insert own game records" on public.game_records;
create policy "insert own game records" on public.game_records
  for insert with check (auth.uid() = user_id);

drop policy if exists "update own game records" on public.game_records;
create policy "update own game records" on public.game_records
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "delete own game records" on public.game_records;
create policy "delete own game records" on public.game_records
  for delete using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Contrarreloj (2026-10-06): its records go in game_records (game
-- 'contrarreloj', scope "<leer|hablar>:<what>", e.g. "hablar:tema:numeros",
-- "leer:verbos:presente", "hablar:lista:<list id>"; best = Bien in 60 s),
-- and a new record in Hablar can win an album item, with the reward reason
-- "crono:<what>:<day>" (once a day per thing raced).
alter table public.game_records drop constraint if exists game_records_game_check;
alter table public.game_records add constraint game_records_game_check
  check (game in ('partida', 'contrarreloj'));
alter table public.rewards drop constraint if exists rewards_reason_check;
alter table public.rewards add constraint rewards_reason_check
  check (reason ~ '^(racha:\d{4}-\d{2}-\d{2}:\d{1,4}|hablar(50|100):\d{4}-\d{2}-\d{2}|combo20:\d{4}-\d{2}-\d{2}|crono:[a-z0-9:-]{1,48}:\d{4}-\d{2}-\d{2})$');

-- ---------------------------------------------------------------------------
-- Profiles + friends (2026-10-06), the first step towards Te reto.
-- mason: add a friend with a code or an invite link, and they accept; no
-- public directory — nobody can be found by email or name.
--
-- profiles: one per account — a display name (shown to friends, and on
-- your shared lists instead of the email) and a friend code (8 letters /
-- digits, no look-alikes; shown as XXXX-XXXX). Only you can read or change
-- your own row; friends see your name through friends_list().
create table if not exists public.profiles (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  display_name text not null,
  friend_code text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.profiles drop constraint if exists profiles_name_check;
alter table public.profiles add constraint profiles_name_check
  check (char_length(btrim(display_name)) between 1 and 24 and display_name !~ '[[:cntrl:]<>]');
alter table public.profiles drop constraint if exists profiles_code_check;
alter table public.profiles add constraint profiles_code_check
  check (friend_code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8}$');
alter table public.profiles enable row level security;
drop policy if exists "select own profile" on public.profiles;
create policy "select own profile" on public.profiles for select using (auth.uid() = user_id);
drop policy if exists "update own profile" on public.profiles;
create policy "update own profile" on public.profiles for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
-- rows are created by ensure_profile() (it picks the code), not inserted directly
revoke insert on public.profiles from anon, authenticated;
-- only the name can be changed (table-wide UPDATE would let the code be rewritten)
revoke update on public.profiles from anon, authenticated;
grant update (display_name, updated_at) on public.profiles to authenticated;

-- friendships: one row per pair. 'pending' until the addressee accepts.
-- Either side can delete it (cancel, decline, unfriend).
create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester uuid not null references auth.users(id) on delete cascade,
  addressee uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending',
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint friendships_not_self check (requester <> addressee),
  constraint friendships_status_check check (status in ('pending', 'accepted'))
);
create unique index if not exists friendships_pair_idx on public.friendships (least(requester, addressee), greatest(requester, addressee));
alter table public.friendships enable row level security;
drop policy if exists "select own friendships" on public.friendships;
create policy "select own friendships" on public.friendships for select using (auth.uid() in (requester, addressee));
drop policy if exists "delete own friendships" on public.friendships;
create policy "delete own friendships" on public.friendships for delete using (auth.uid() in (requester, addressee));
-- inserts and accepting go through the functions below
revoke insert, update on public.friendships from anon, authenticated;

-- Your profile, created the first time (name = what the app suggests,
-- normally the part of your email before "@"; you can change it).
create or replace function public.ensure_profile(p_name text)
returns public.profiles
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  row public.profiles;
  alphabet text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text;
  tries int := 0;
  nm text := left(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]<>]', '', 'g')), 24);
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into row from public.profiles where user_id = me;
  if found then return row; end if;
  if nm = '' then nm := 'yo'; end if;
  loop
    code := '';
    for i in 1..8 loop code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1); end loop;
    begin
      insert into public.profiles (user_id, display_name, friend_code) values (me, nm, code) returning * into row;
      return row;
    exception when unique_violation then
      tries := tries + 1;
      if tries > 10 then raise; end if;
    end;
  end loop;
end $$;

-- Send a request with someone's code. Returns { result, name }:
--   sent      a new request
--   accepted  they had already asked you, so now you're friends
--   already   a request or friendship already exists
--   self      it's your own code
--   not_found no such code
--   too_many  20 requests of yours are already waiting
create or replace function public.friend_request(p_code text)
returns json
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  other public.profiles;
  f public.friendships;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into other from public.profiles where friend_code = code;
  if not found then return json_build_object('result', 'not_found'); end if;
  if other.user_id = me then return json_build_object('result', 'self'); end if;
  select * into f from public.friendships
    where least(requester, addressee) = least(me, other.user_id) and greatest(requester, addressee) = greatest(me, other.user_id);
  if found then
    if f.status = 'pending' and f.addressee = me then
      update public.friendships set status = 'accepted', responded_at = now() where id = f.id;
      return json_build_object('result', 'accepted', 'name', other.display_name);
    end if;
    return json_build_object('result', 'already', 'name', other.display_name);
  end if;
  if (select count(*) from public.friendships where requester = me and status = 'pending') >= 20 then
    return json_build_object('result', 'too_many');
  end if;
  insert into public.friendships (requester, addressee) values (me, other.user_id);
  return json_build_object('result', 'sent', 'name', other.display_name);
end $$;

-- Accept a request sent to you (decline = delete the row).
create or replace function public.friend_accept(p_id uuid)
returns boolean
language plpgsql security definer set search_path = public as $$
begin
  update public.friendships set status = 'accepted', responded_at = now()
    where id = p_id and addressee = auth.uid() and status = 'pending';
  return found;
end $$;

-- Your friends and requests, with the other person's display name.
create or replace function public.friends_list()
returns table (id uuid, other_id uuid, display_name text, status text, incoming boolean, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select f.id,
         case when f.requester = auth.uid() then f.addressee else f.requester end,
         coalesce(p.display_name, '?'),
         f.status,
         f.addressee = auth.uid(),
         f.created_at
  from public.friendships f
  left join public.profiles p on p.user_id = case when f.requester = auth.uid() then f.addressee else f.requester end
  where auth.uid() in (f.requester, f.addressee)
  order by f.status, p.display_name;
$$;

revoke execute on function public.ensure_profile(text) from public, anon;
revoke execute on function public.friend_request(text) from public, anon;
revoke execute on function public.friend_accept(uuid) from public, anon;
revoke execute on function public.friends_list() from public, anon;
grant execute on function public.ensure_profile(text) to authenticated;
grant execute on function public.friend_request(text) to authenticated;
grant execute on function public.friend_accept(uuid) to authenticated;
grant execute on function public.friends_list() to authenticated;


-- ---------------------------------------------------------------------------
-- Te reto (2026-10-06): challenges between friends. mason's picks: the same
-- cards (up to 20) for both, in Hablar, decided by the automatic grade —
-- more Bien wins, less time breaks a tie; made from Temas or your own cards,
-- which travel inside the challenge (`cards`, like a shared list's
-- snapshot); a weekly score per pair of friends (worked out in the app).
--
-- The sender plays first and sends the challenge with their result
-- (challenge_send); the recipient plays the same cards and submits
-- (challenge_submit) within 7 days. Only the two people can see a row;
-- nobody writes to the table directly.
create table if not exists public.challenges (
  id uuid primary key default gen_random_uuid(),
  sender uuid not null references auth.users(id) on delete cascade,
  recipient uuid not null references auth.users(id) on delete cascade,
  sender_name text not null default '',
  recipient_name text not null default '',
  scope text not null,
  title text not null,
  cards jsonb not null,
  sender_result jsonb not null,
  recipient_result jsonb,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '7 days',
  completed_at timestamptz,
  constraint challenges_not_self check (sender <> recipient)
);
alter table public.challenges drop constraint if exists challenges_shape_check;
alter table public.challenges add constraint challenges_shape_check
  check (char_length(scope) between 1 and 60 and char_length(title) between 1 and 60
         and jsonb_typeof(cards) = 'array' and jsonb_array_length(cards) between 5 and 20
         and octet_length(cards::text) <= 20000);
create index if not exists challenges_sender_idx on public.challenges (sender, created_at desc);
create index if not exists challenges_recipient_idx on public.challenges (recipient, created_at desc);
alter table public.challenges enable row level security;
drop policy if exists "select own challenges" on public.challenges;
create policy "select own challenges" on public.challenges for select using (auth.uid() in (sender, recipient));
revoke insert, update, delete on public.challenges from anon, authenticated;

-- A result: bien = the number of 'b' in grades; grades has one letter per
-- card (b = Bien, o = Otra vez, - = no grade); ms = time taken.
create or replace function public.challenge_result_ok(p_n int, p_bien int, p_ms int, p_grades text)
returns boolean language sql immutable as $$
  select p_grades ~ '^[bo-]+$' and char_length(p_grades) = p_n
     and p_bien = char_length(p_grades) - char_length(replace(p_grades, 'b', ''))
     and p_ms between 0 and 3600000;
$$;

-- Send a challenge to a friend, with your own result. Returns its id.
create or replace function public.challenge_send(p_to uuid, p_scope text, p_title text, p_cards jsonb, p_bien int, p_ms int, p_grades text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  new_id uuid;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  if not exists (select 1 from public.friendships where status = 'accepted'
                 and least(requester, addressee) = least(me, p_to) and greatest(requester, addressee) = greatest(me, p_to)) then
    raise exception 'not_friends';
  end if;
  if jsonb_typeof(p_cards) <> 'array' or not public.challenge_result_ok(jsonb_array_length(p_cards), p_bien, p_ms, p_grades) then
    raise exception 'bad_result';
  end if;
  if (select count(*) from public.challenges where sender = me and recipient_result is null and expires_at > now()) >= 30 then
    raise exception 'too_many_open';
  end if;
  insert into public.challenges (sender, recipient, sender_name, recipient_name, scope, title, cards, sender_result)
  values (me, p_to,
          coalesce((select display_name from public.profiles where user_id = me), ''),
          coalesce((select display_name from public.profiles where user_id = p_to), ''),
          p_scope, p_title, p_cards,
          jsonb_build_object('bien', p_bien, 'ms', p_ms, 'grades', p_grades, 'at', now()))
  returning id into new_id;
  return new_id;
end $$;

-- Play your part of a challenge sent to you (once, before it expires).
create or replace function public.challenge_submit(p_id uuid, p_bien int, p_ms int, p_grades text)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  c public.challenges;
begin
  select * into c from public.challenges where id = p_id and recipient = auth.uid();
  if not found or c.recipient_result is not null or c.expires_at <= now() then return false; end if;
  if not public.challenge_result_ok(jsonb_array_length(c.cards), p_bien, p_ms, p_grades) then raise exception 'bad_result'; end if;
  update public.challenges
    set recipient_result = jsonb_build_object('bien', p_bien, 'ms', p_ms, 'grades', p_grades, 'at', now()), completed_at = now()
    where id = p_id;
  return true;
end $$;

revoke execute on function public.challenge_send(uuid, text, text, jsonb, int, int, text) from public, anon;
revoke execute on function public.challenge_submit(uuid, int, int, text) from public, anon;
grant execute on function public.challenge_send(uuid, text, text, jsonb, int, int, text) to authenticated;
grant execute on function public.challenge_submit(uuid, int, int, text) to authenticated;

-- Winning a challenge can win an album item (once a day per friend):
-- reward reason "reto:<friend's id>:<day>".
alter table public.rewards drop constraint if exists rewards_reason_check;
alter table public.rewards add constraint rewards_reason_check
  check (reason ~ '^(racha:\d{4}-\d{2}-\d{2}:\d{1,4}|hablar(50|100):\d{4}-\d{2}-\d{2}|combo20:\d{4}-\d{2}-\d{2}|crono:[a-z0-9:-]{1,48}:\d{4}-\d{2}-\d{2}|reto:[0-9a-f-]{36}:\d{4}-\d{2}-\d{2})$');

-- ---------------------------------------------------------------------------
-- Backup includes your progress (2026-10-10). mason: "backup and restore
-- should cover the progress a user has made (practice history)".
--
-- A backup (version 2) now also holds the practice history (practice_log),
-- the album rewards and the game records, each row with its id. A restore
-- merges them back by id, so nothing is ever duplicated and history the app
-- already has is left alone; Borrar contenido still doesn't touch history.
-- Version-1 backups simply have none of it. Replaces the three functions
-- of "Backup / delete / restore" above (same names, same grants).
-- ---------------------------------------------------------------------------

create or replace function public.vosea_backup_content()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v jsonb; w jsonb; p jsonb; l jsonb; c jsonb; pr jsonb; rw jsonb; gr jsonb;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into v from public.verbs x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into w from public.words x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into p from public.phrases x where x.user_id = uid;
  select coalesce(jsonb_agg(jsonb_build_object(
      'name', x.name, 'owner_label', x.owner_label, 'share_token', x.share_token, 'share_enabled', x.share_enabled,
      'items', coalesce((select jsonb_agg(jsonb_build_object('item_type', i.item_type, 'data', i.data) order by i.created_at)
                         from public.list_items i where i.list_id = x.id), '[]'))
      order by x.created_at), '[]') into l from public.lists x where x.user_id = uid;
  -- progress (2026-10-10, mason: "backup and restore should cover the
  -- progress a user has made"): the practice history, the album rewards and
  -- the game records, with their ids so a restore never duplicates a row
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.shown_at), '[]') into pr from public.practice_log x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.earned_at), '[]') into rw from public.rewards x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.started_at), '[]') into gr from public.game_records x where x.user_id = uid;
  c := jsonb_build_object('verbs', jsonb_array_length(v), 'words', jsonb_array_length(w),
                          'phrases', jsonb_array_length(p), 'lists', jsonb_array_length(l),
                          'practice', jsonb_array_length(pr), 'rewards', jsonb_array_length(rw), 'records', jsonb_array_length(gr));
  -- Never replace a backup with an empty one (e.g. backing up right after
  -- deleting everything would otherwise wipe out the only copy).
  if (c->>'verbs')::int + (c->>'words')::int + (c->>'phrases')::int + (c->>'lists')::int + (c->>'practice')::int = 0 then
    raise exception 'nothing_to_backup';
  end if;
  insert into public.content_backups (user_id, data, counts, created_at)
  values (uid, jsonb_build_object('version', 2, 'verbs', v, 'words', w, 'phrases', p, 'lists', l, 'practice', pr, 'rewards', rw, 'records', gr), c, now())
  on conflict (user_id) do update set data = excluded.data, counts = excluded.counts, created_at = excluded.created_at;
  return c || jsonb_build_object('created_at', now());
end;
$$;

create or replace function public.vosea_restore_preview()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  cv int; cw int; cp int; cl int; pn int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then return jsonb_build_object('exists', false); end if;
  select count(*) into cv from jsonb_array_elements(b.data->'verbs') r
    where exists (select 1 from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(r->>'infinitive'));
  select count(*) into cw from jsonb_array_elements(b.data->'words') r
    where exists (select 1 from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(r->>'word'));
  select count(*) into cp from jsonb_array_elements(b.data->'phrases') r
    where exists (select 1 from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(r->>'phrase'));
  select count(*) into cl from jsonb_array_elements(b.data->'lists') r
    where exists (select 1 from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name'));
  select count(*) into pn from jsonb_array_elements(coalesce(b.data->'practice', '[]')) r
    where not exists (select 1 from public.practice_log x where x.id = (r->>'id')::uuid);
  return jsonb_build_object('exists', true, 'created_at', b.created_at, 'counts', b.counts, 'practice_new', pn,
    'conflicts', jsonb_build_object('verbs', cv, 'words', cw, 'phrases', cp, 'lists', cl));
end;
$$;

create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
  padd int := 0; radd int := 0; gadd int := 0;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    if n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), notes = coalesce(rw.notes, ''), example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  -- progress (2026-10-10): history only ever grows, so it's merged by id
  -- whatever p_prefer says: rows the app already has are left alone, the
  -- rest come back. Older backups (version 1) have none of this.
  insert into public.practice_log
    select (jsonb_populate_record(null::public.practice_log, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'practice', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics padd = row_count;
  insert into public.rewards
    select (jsonb_populate_record(null::public.rewards, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'rewards', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics radd = row_count;
  insert into public.game_records
    select (jsonb_populate_record(null::public.game_records, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'records', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics gadd = row_count;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd,
                            'practice_added', padd, 'rewards_added', radd, 'records_added', gadd);
end;
$$;

revoke execute on function public.vosea_backup_content() from public, anon;
revoke execute on function public.vosea_restore_preview() from public, anon;
revoke execute on function public.vosea_restore_content(text) from public, anon;
grant execute on function public.vosea_backup_content() to authenticated;
grant execute on function public.vosea_restore_preview() to authenticated;
grant execute on function public.vosea_restore_content(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Uso page + Azure allowance limits (2026-10-10). Same as
-- pending_2026-10-10_uso.sql.
-- ---------------------------------------------------------------------------
-- 1. Who is never limited (and who can open Uso).
--    RLS on, no policies: only the Edge Functions (service role) and the
--    functions below can read it. To add or remove someone later, edit the
--    rows here in the Table Editor.
create table if not exists public.app_owners (
  user_id uuid primary key references auth.users(id) on delete cascade,
  can_view_usage boolean not null default false,
  note text not null default ''
);
alter table public.app_owners enable row level security;
revoke all on public.app_owners from anon, authenticated;

insert into public.app_owners (user_id, can_view_usage, note)
select id, true, 'mason' from auth.users where lower(email) = lower('mason.c.edwards@gmail.com')
on conflict (user_id) do update set can_view_usage = true;

insert into public.app_owners (user_id, can_view_usage, note)
select id, false, 'esposa' from auth.users where lower(email) = lower('CORREO-DE-TU-ESPOSA@ejemplo.com')
on conflict (user_id) do nothing;

-- What the signed-in person is: { exempt, can_view_usage }. The app uses it
-- to show the Uso item in the account menu (the usage function checks
-- app_owners again itself, so hiding the item is not the protection).
create or replace function public.vosea_my_role()
returns jsonb
language sql
security definer
set search_path = public
stable
as $$
  select jsonb_build_object(
    'exempt', o.user_id is not null,
    'can_view_usage', coalesce(o.can_view_usage, false))
  from (select auth.uid() as uid) me
  left join public.app_owners o on o.user_id = me.uid;
$$;
revoke all on function public.vosea_my_role() from public, anon;
grant execute on function public.vosea_my_role() to authenticated;

-- ---------------------------------------------------------------------------
-- 2. The latest official Azure numbers (written by the usage function each
--    time Uso is opened). The limits below start from these and add what
--    voseá has used since. Service role only.
create table if not exists public.usage_snapshot (
  metric text primary key,
  value numeric not null default 0,
  window_start timestamptz not null,
  window_end timestamptz,
  fetched_at timestamptz not null default now()
);
alter table public.usage_snapshot enable row level security;
revoke all on public.usage_snapshot from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. The existing daily caps (dle-lookup 150, verb-gloss 120) never stop
--    the people in app_owners. Their calls are still counted.
create or replace function public.api_usage_bump(p_user uuid, p_fn text, p_limit int)
returns boolean
language sql
as $$
  with up as (
    insert into public.api_usage as u (user_id, day, fn, count)
    values (p_user, (now() at time zone 'utc')::date, p_fn, 1)
    on conflict (user_id, day, fn) do update set count = u.count + 1
    returning u.count as n
  )
  select n <= p_limit or exists (select 1 from public.app_owners o where o.user_id = p_user) from up;
$$;
revoke all on function public.api_usage_bump(uuid, text, int) from public, anon, authenticated;
grant execute on function public.api_usage_bump(uuid, text, int) to service_role;

-- 4. Spending Azure allowance. Called by tts (new audio, in characters),
--    stt (Hablar, in milliseconds of audio) and dle-lookup (translation, in
--    characters) before they call Azure. Returns:
--      'ok'              — go ahead (and it's been counted)
--      'daily_limit'     — this person used their share for today
--      'monthly_reserve' — the month's free allowance is past the reserve
--                          line; only app_owners carry on until it resets
--    People in app_owners always get 'ok'. p_force counts without checking
--    (the second, scoring call of one Hablar card).
--    How much of the month is used: the larger of (a) everything voseá
--    counted since the free month started and (b) the last official Azure
--    number plus what voseá counted since it was read.
create or replace function public.api_usage_spend(
  p_user uuid, p_fn text, p_amount int,
  p_day_limit int, p_month_free bigint, p_reserve_pct int,
  p_force boolean default false)
returns text
language plpgsql
as $$
declare
  today date := (now() at time zone 'utc')::date;
  is_owner boolean;
  used_today bigint;
  s public.usage_snapshot%rowtype;
  have_snap boolean := false;
  win_start timestamptz;
  ours bigint;
  since bigint;
  month_used numeric;
begin
  if p_user is null or p_amount is null or p_amount <= 0 then return 'ok'; end if;
  is_owner := exists (select 1 from public.app_owners o where o.user_id = p_user);
  if not is_owner and not p_force then
    select coalesce(sum(count), 0) into used_today
      from public.api_usage where user_id = p_user and day = today and fn = p_fn;
    if p_day_limit > 0 and used_today + p_amount > p_day_limit then return 'daily_limit'; end if;

    if p_month_free > 0 and p_reserve_pct > 0 then
      select * into s from public.usage_snapshot where metric = p_fn;
      have_snap := found;
      win_start := date_trunc('month', now() at time zone 'utc') at time zone 'utc';
      if have_snap then
        win_start := s.window_start;
        -- that free month is over: a new one started where it ended
        if s.window_end is not null and now() >= s.window_end then
          win_start := s.window_end;
          have_snap := false;
        end if;
      end if;
      select coalesce(sum(count), 0) into ours
        from public.api_usage where fn = p_fn and day >= (win_start at time zone 'utc')::date;
      month_used := ours;
      if have_snap then
        select coalesce(sum(count), 0) into since
          from public.api_usage where fn = p_fn and day >= (s.fetched_at at time zone 'utc')::date;
        month_used := greatest(month_used, s.value + since);
      end if;
      if month_used + p_amount > p_month_free::numeric * p_reserve_pct / 100.0 then return 'monthly_reserve'; end if;
    end if;
  end if;
  insert into public.api_usage as u (user_id, day, fn, count)
  values (p_user, today, p_fn, p_amount)
  on conflict (user_id, day, fn) do update set count = u.count + p_amount;
  return 'ok';
end;
$$;
revoke all on function public.api_usage_spend(uuid, text, int, int, bigint, int, boolean) from public, anon, authenticated;
grant execute on function public.api_usage_spend(uuid, text, int, int, bigint, int, boolean) to service_role;

-- ---------------------------------------------------------------------------
-- 5. The Supabase side of Uso: database and storage size, accounts, and
--    each person's use this month. Called by the usage function (service
--    role) only after it has checked the caller is in app_owners.
create or replace function public.vosea_usage_db(p_since timestamptz)
returns jsonb
language sql
security definer
set search_path = public
stable
as $$
  select jsonb_build_object(
    'db_bytes', pg_database_size(current_database()),
    'storage', coalesce((
      select jsonb_agg(jsonb_build_object('bucket', b.bucket_id, 'bytes', b.bytes, 'files', b.files) order by b.bytes desc)
      from (select bucket_id, sum(coalesce((metadata->>'size')::bigint, 0)) as bytes, count(*) as files
            from storage.objects group by bucket_id) b), '[]'::jsonb),
    'accounts', (select count(*) from auth.users),
    'signed_in', (select count(*) from auth.users where last_sign_in_at >= p_since),
    'practiced', (select count(distinct user_id) from public.practice_log where shown_at >= p_since),
    'people', coalesce((
      select jsonb_agg(p order by (p->>'cards')::bigint desc)
      from (
        select jsonb_build_object(
          'name', coalesce(pr.display_name, split_part(u.email, '@', 1)),
          'exempt', o.user_id is not null,
          'cards', (select count(*) from public.practice_log pl where pl.user_id = u.id and pl.shown_at >= p_since),
          'usage', coalesce((select jsonb_object_agg(a.fn, a.n) from (
              select fn, sum(count) as n from public.api_usage
              where user_id = u.id and day >= (p_since at time zone 'utc')::date group by fn) a), '{}'::jsonb)
        ) as p
        from auth.users u
        left join public.profiles pr on pr.user_id = u.id
        left join public.app_owners o on o.user_id = u.id
        where exists (select 1 from public.api_usage a where a.user_id = u.id and a.day >= (p_since at time zone 'utc')::date)
           or exists (select 1 from public.practice_log pl where pl.user_id = u.id and pl.shown_at >= p_since)
           or o.user_id is not null
      ) x), '[]'::jsonb)
  );
$$;
revoke all on function public.vosea_usage_db(timestamptz) from public, anon, authenticated;
grant execute on function public.vosea_usage_db(timestamptz) to service_role;

-- ---------------------------------------------------------------------------
-- Escenas (2026-10-10). Same as pending_2026-10-10_escenas.sql.
-- 1. game_records also keeps Escenas: game 'escena', scope = the scene id,
--    cards = its turns, best = turns right on the first try.
alter table public.game_records drop constraint if exists game_records_game_check;
alter table public.game_records add constraint game_records_game_check
  check (game in ('partida', 'contrarreloj', 'escena'));

-- 2. The first time a scene is finished wins an album item: reward reason
--    'escena:<scene id>' (once per scene, ever).
alter table public.rewards drop constraint if exists rewards_reason_check;
alter table public.rewards add constraint rewards_reason_check
  check (reason ~ '^(racha:\d{4}-\d{2}-\d{2}:\d{1,4}|hablar(50|100):\d{4}-\d{2}-\d{2}|combo20:\d{4}-\d{2}-\d{2}|crono:[a-z0-9:-]{1,48}:\d{4}-\d{2}-\d{2}|reto:[0-9a-f-]{36}:\d{4}-\d{2}-\d{2}|escena:[a-z0-9-]{1,40})$');

-- ===========================================================================
-- 2026-10-10 — dative verbs: two uses, two definitions (commit 72)
-- ===========================================================================
-- mason: "For the gustar-like verbs, I only identified one verb that was
-- both dative and personal (standard indicative), but of course there are
-- several... We need to make sure we capture the standard and gustar like
-- conjugations for all of them. Furthermore, the definition changes subtly
-- depending on how the verb is used."
--
-- Every dative ("tipo gustar") verb now has both uses in the app: the dative
-- one ("me pasa / me pasan", verbs.definition) and the personal one, with
-- the person as the subject ("paso, pasás…", the new
-- verbs.personal_definition). Each use has its own flashcards; the
-- personal-use ones are keyed "<tense>|<person>|p" in known_forms,
-- forms_en and practice_log.form_key.
--
-- This file:
--   1. adds verbs.personal_definition;
--   2. teaches the restore function about it;
--   3. for these 20 verbs in every account:
--      - a verb that was already dative keeps its definition and gets the
--        personal one (unless it already has one);
--      - a verb that was a plain verb until now (pasar, quedar, tocar…)
--        becomes dative: its definition becomes the dative meaning and the
--        personal one is filled in, and its Sabido marks and practice
--        history move to the personal-use keys, because that's what they
--        were.
--   4. (2026-10-11) verbs.personal_example: each use has its own example
--      too, and the definitions no longer carry an example in parentheses
--      (mason: "you've added the example usage with the definitions instead
--      of examples"). Definitions and examples this file wrote earlier are
--      replaced; ones you wrote yourself are left alone.
-- Safe to run twice: the second run finds every verb already dative.
-- ===========================================================================

alter table public.verbs add column if not exists personal_definition text not null default '';
alter table public.verbs add column if not exists personal_example text not null default '';

create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
  padd int := 0; radd int := 0; gadd int := 0;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    if n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, personal_definition, personal_example, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.personal_definition, ''), coalesce(rv.personal_example, ''), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), personal_definition = coalesce(rv.personal_definition, ''),
        personal_example = coalesce(rv.personal_example, ''),
        known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), notes = coalesce(rw.notes, ''), example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  -- progress (2026-10-10): history only ever grows, so it's merged by id
  -- whatever p_prefer says: rows the app already has are left alone, the
  -- rest come back. Older backups (version 1) have none of this.
  insert into public.practice_log
    select (jsonb_populate_record(null::public.practice_log, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'practice', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics padd = row_count;
  insert into public.rewards
    select (jsonb_populate_record(null::public.rewards, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'rewards', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics radd = row_count;
  insert into public.game_records
    select (jsonb_populate_record(null::public.game_records, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'records', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics gadd = row_count;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd,
                            'practice_added', padd, 'rewards_added', radd, 'records_added', gadd);
end;
$$;

do $$
declare r record; v record;
begin
  -- inf, definition, personal_definition, example, personal_example,
  -- and what the first version of this file (and the import file) wrote:
  -- old definition, old personal_definition, old "dativo / personal" example
  for r in select * from (values
  ('gustar', 'to like', 'to be attractive to, to appeal to (someone)', 'Me gustan las medialunas.', 'Creo que le gustás.',
   'to like (me gusta el café = I like coffee)', 'to be attractive to, to appeal to (someone) (vos me gustás = I like you, I''m into you)', 'Me gustan las medialunas. / Creo que le gustás.'),
  ('encantar', 'to love, to really like', 'to delight, to charm', 'Me encanta Buenos Aires.', 'Tu abuela me encanta: es divina.',
   'to love, to really like (me encanta = I love it)', 'to delight, to charm (vos me encantás = I adore you)', 'Me encanta Buenos Aires. / Tu abuela me encanta: es divina.'),
  ('apasionar', 'to be passionate about', 'to thrill, to inspire (someone)', 'Me apasiona el tango.', 'Cuando habla de fútbol, apasiona a cualquiera.',
   'to be passionate about (me apasiona la música = I''m passionate about music)', 'to thrill, to inspire (someone) (ese profe apasiona a sus alumnos = that teacher inspires his students)', 'Me apasiona el tango. / Cuando habla de fútbol, apasiona a cualquiera.'),
  ('interesar', 'to be interested in', 'to interest (someone)', 'Me interesa la historia argentina.', 'Me parece que le interesás.',
   'to be interested in (me interesa = I''m interested)', 'to interest (someone) (no me interesás = I''m not interested in you)', 'Me interesa la historia argentina. / Me parece que le interesás.'),
  ('molestar', 'to be bothered by', 'to bother, to annoy (someone)', 'Me molesta el humo.', 'Perdón, ¿te molesto un segundo?',
   'to be bothered by (me molesta el ruido = the noise bothers me)', 'to bother, to annoy (someone) (perdón, ¿te molesto? = sorry, am I bothering you?)', 'Me molesta el humo. / Perdón, ¿te molesto un segundo?'),
  ('fascinar', 'to be fascinated by, to love', 'to fascinate (someone)', 'Me fascinan los mercados.', 'Ese mago fascina a los chicos.',
   'to be fascinated by, to love (me fascina = it fascinates me, I love it)', 'to fascinate (someone) (vos me fascinás = you fascinate me)', 'Me fascinan los mercados. / Ese mago fascina a los chicos.'),
  ('faltar', 'to be missing, to be short of', 'to be absent, to miss (an event)', 'Me falta un huevo para la torta.', 'Ayer falté a la clase de español.',
   'to be missing, to be short of (me faltan mil pesos = I''m a thousand pesos short)', 'to be absent, to miss (an event) (falté a clase = I missed class)', 'Me falta un huevo para la torta. / Ayer falté a la clase de español.'),
  ('doler', 'to hurt, to ache', 'to hurt (someone) emotionally', 'Me duelen los pies.', 'Me dolés cuando me hablás así.',
   'to hurt, to ache (me duele la cabeza = my head hurts)', 'to hurt (someone) emotionally (me dolés cuando me hablás así = it hurts me when you talk to me like that)', 'Me duelen los pies. / Me dolés cuando me hablás así.'),
  ('importar', 'to matter, to care', 'to matter (to someone)', 'No me importa el precio.', 'Vos me importás mucho.',
   'to matter, to care (no me importa = I don''t care)', 'to matter (to someone) (vos me importás = I care about you)', 'No me importa el precio. / Vos me importás mucho.'),
  ('parecer', 'to think, to seem (to someone)', 'to seem, to look', 'Me parece que va a llover.', 'Parecés de acá, eh.',
   'to think, to seem (to someone) (me parece bien = I think it''s fine)', 'to seem, to look (parecés de acá = you seem like a local)', 'Me parece que va a llover. / Parecés de acá, eh.'),
  ('aburrir', 'to be bored by', 'to bore (someone)', 'Me aburren las reuniones largas.', 'Perdón, ¿los aburro con esto?',
   'to be bored by (me aburre = it bores me)', 'to bore (someone) (¿te aburro? = am I boring you?)', 'Me aburren las reuniones largas. / Perdón, ¿los aburro con esto?'),
  ('sorprender', 'to be surprised by', 'to surprise (someone)', 'Me sorprendió el precio.', 'Te sorprendí con la torta, ¿no?',
   'to be surprised by (me sorprende = it surprises me)', 'to surprise (someone) (te sorprendí = I surprised you)', 'Me sorprendió el precio. / Quiero sorprender a mi pareja.'),
  ('pasar', 'to happen (to someone)', 'to pass, to come by; to spend (time)', '¿Qué te pasó en la mano?', 'Paso por tu casa a las ocho.',
   'to happen (to someone) (¿qué te pasó? = what happened to you?)', 'to pass, to come by; to spend (time) (pasé por tu casa = I came by your place)', '¿Qué te pasó en la mano? / Paso por tu casa a las ocho.'),
  ('quedar', 'to have left; to fit, to suit', 'to agree (to do something); to end up', 'Ese saco te queda bárbaro.', 'Quedamos en vernos en la esquina a las nueve.',
   'to have left; to fit, to suit (me quedan dos = I have two left; te queda bien = it suits you)', 'to agree (to do something); to end up (quedamos en vernos a las ocho = we agreed to meet at eight)', 'Ese saco te queda bárbaro. / Quedamos en vernos en la esquina a las nueve.'),
  ('tocar', 'to be someone''s turn; to get (by luck or draw)', 'to touch; to play (an instrument)', '¿A quién le toca pagar?', 'Mi vecino toca el piano.',
   'to be someone''s turn; to get (by luck or draw) (te toca a vos = it''s your turn)', 'to touch; to play (an instrument) (toco la guitarra = I play guitar)', '¿A quién le toca pagar? / Mi vecino toca el piano.'),
  ('caer', 'to come across (well or badly) to someone', 'to fall; to show up', 'Tu hermano me cae re bien.', 'Caí a tu casa sin avisar.',
   'to come across (well or badly) to someone (me cae bien = I like him/her)', 'to fall; to show up (caí a la fiesta sin avisar = I showed up at the party unannounced)', 'Tu hermano me cae re bien. / Caí a tu casa sin avisar.'),
  ('preocupar', 'to be worried about', 'to worry (someone)', 'Me preocupa la inflación.', 'Perdón, te preocupé con el mensaje.',
   'to be worried about (me preocupa = it worries me)', 'to worry (someone) (no te quiero preocupar = I don''t want to worry you)', 'Me preocupa la inflación. / No quiero preocupar a mi mamá.'),
  ('costar', 'to be hard (for someone)', 'to cost', 'Me cuesta entender el lunfardo.', '¿Cuánto cuesta el kilo de tomates?',
   'to be hard (for someone) (me cuesta = it''s hard for me)', 'to cost (¿cuánto cuesta? = how much does it cost?)', 'Me cuesta entender el lunfardo. / ¿Cuánto cuesta el kilo de tomates?'),
  ('sobrar', 'to have extra, to be left over', 'to be in the way, to be one too many', 'Nos sobró comida.', 'Me parece que sobramos en esta reunión.',
   'to have extra, to be left over (me sobra tiempo = I have time to spare)', 'to be in the way, to be one too many (acá sobro = I''m in the way here)', 'Nos sobró comida. / Me parece que sobramos en esta reunión.'),
  ('convenir', 'to suit, to be good for', 'to agree (on)', 'Te conviene sacar el turno hoy.', 'Convinimos un precio con el dueño.',
   'to suit, to be good for (me conviene = it''s better for me)', 'to agree (on) (convinimos un precio = we agreed on a price)', 'Te conviene sacar el turno hoy. / Convinimos un precio con el dueño.')
  ) as d(inf, def, pdef, ex, pex, odef, opdef, oex) loop
    for v in select x.id, x.user_id, x.gustar_like, x.known_forms, x.example from public.verbs x where lower(trim(x.infinitive)) = r.inf loop
      if v.gustar_like then
        update public.verbs set definition = r.def where id = v.id and definition = r.odef;
        update public.verbs set personal_definition = r.pdef where id = v.id and personal_definition in ('', r.opdef);
        update public.verbs set example = r.ex where id = v.id and example in ('', r.oex);
        update public.verbs set personal_example = r.pex where id = v.id and personal_example = '';
        update public.verbs set also_personal_use = true where id = v.id;
      else
        -- a plain verb until now: what you had was the personal use
        update public.verbs set
          gustar_like = true, also_personal_use = true,
          definition = r.def, personal_definition = r.pdef,
          personal_example = case when coalesce(v.example, '') <> '' then v.example else r.pex end,
          example = r.ex,
          known_forms = (select coalesce(jsonb_object_agg(case when e.k ~ '^(presente|preterito|imperfecto|futuro|condicional|subjPresente|subjPasado)\|(yo|vos|el|nosotros|ellos)$' then e.k || '|p' else e.k end, e.val), '{}'::jsonb)
                         from jsonb_each(coalesce(v.known_forms, '{}'::jsonb)) as e(k, val))
          where id = v.id;
        update public.practice_log set form_key = form_key || '|p'
          where user_id = v.user_id and item_kind = 'verb' and (item_id = v.id or item_key = r.inf)
            and form_key ~ '^(presente|preterito|imperfecto|futuro|condicional|subjPresente|subjPasado)\|(yo|vos|el|nosotros|ellos)$';
      end if;
    end loop;
  end loop;
end $$;

-- every other dative verb (one you added yourself) gets both uses too
update public.verbs set also_personal_use = true where gustar_like and not also_personal_use;


-- ===========================================================================
-- 2026-10-11 — voice diagnostics, opt-in (commit 81)
-- ===========================================================================
-- mason: "would it be of value to 'log' more information about the
-- recordings, their stt results, etc across users (opt in only) to help
-- improve the stt and audio scoring?" — "Yeah let's build it!"
--
-- Graded answers were already in practice_log (heard, scores, rule), but
-- failures never were: "no grabó nada", recognition errors, timeouts. This
-- logs every speaking attempt — in Escenas and in Hablar — for the people
-- who turn it on in Settings ("Ayudar a mejorar el reconocimiento de voz",
-- off by default):
--   - user_settings.share_speech_diag: the opt-in.
--   - speech_events: one row per attempt: where (scene turn / card), the
--     outcome, the grade and rule, what was expected and what was heard,
--     the scores, how long the recording was, the device ("iPhone · Safari
--     18"), and the mic details line. NEVER audio.
--   - A row can only be written while its owner has the opt-in on (RLS);
--     anyone can read and delete their own; rows older than 90 days are
--     removed on every insert.
--   - vosea_speech_report(days): for the people in app_owners who can view
--     usage (the Uso page): attempts by device, and the latest 60 attempts.
-- Safe to run twice.
-- ===========================================================================

alter table public.user_settings add column if not exists share_speech_diag boolean not null default false;

create table if not exists public.speech_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  source text not null check (source in ('escena', 'hablar')),
  item text not null default '' check (char_length(item) <= 120),
  outcome text not null check (outcome in ('graded', 'unsure', 'nothing', 'mic_empty', 'mic_silent', 'mic_decode', 'recorder_error', 'stt_error', 'limit', 'timeout')),
  grade text check (grade in ('bien', 'otra')),
  rule text check (char_length(rule) <= 40),
  expected text check (char_length(expected) <= 300),
  heard text check (char_length(heard) <= 500),
  heard_scored text check (char_length(heard_scored) <= 500),
  accuracy real,
  pron real,
  rec_ms integer check (rec_ms between 0 and 120000),
  device jsonb not null default '{}'::jsonb check (pg_column_size(device) < 1000),
  detail text check (char_length(detail) <= 400),
  extra jsonb not null default '{}'::jsonb check (pg_column_size(extra) < 2000)
);
create index if not exists speech_events_created_idx on public.speech_events (created_at);
create index if not exists speech_events_user_idx on public.speech_events (user_id, created_at);

alter table public.speech_events enable row level security;
drop policy if exists "insert own while sharing" on public.speech_events;
create policy "insert own while sharing" on public.speech_events for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from public.user_settings s where s.user_id = auth.uid() and s.share_speech_diag));
drop policy if exists "read own" on public.speech_events;
create policy "read own" on public.speech_events for select to authenticated using (user_id = auth.uid());
drop policy if exists "delete own" on public.speech_events;
create policy "delete own" on public.speech_events for delete to authenticated using (user_id = auth.uid());
revoke all on public.speech_events from anon;
grant select, insert, delete on public.speech_events to authenticated;

-- 90 days, then gone
create or replace function public.speech_events_prune()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from public.speech_events where created_at < now() - interval '90 days';
  return null;
end $$;
drop trigger if exists speech_events_prune on public.speech_events;
create trigger speech_events_prune after insert on public.speech_events
  for each statement execute function public.speech_events_prune();

-- the Uso page's report (owners who can view usage only)
create or replace function public.vosea_speech_report(p_days integer default 30)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  since timestamptz := now() - make_interval(days => greatest(1, least(coalesce(p_days, 30), 90)));
  dev jsonb; rec jsonb; ppl integer;
begin
  if uid is null or not exists (select 1 from public.app_owners o where o.user_id = uid and o.can_view_usage) then
    raise exception 'forbidden';
  end if;
  select coalesce(jsonb_agg(x.j order by x.n desc), '[]'::jsonb) into dev from (
    select count(*) as n, jsonb_build_object(
      'device', coalesce(nullif(e.device->>'label', ''), '?'),
      'n', count(*),
      'graded', count(*) filter (where e.outcome in ('graded', 'unsure')),
      'bien', count(*) filter (where e.grade = 'bien'),
      'nothing', count(*) filter (where e.outcome = 'nothing'),
      'mic', count(*) filter (where e.outcome in ('mic_empty', 'mic_silent', 'mic_decode', 'recorder_error')),
      'errors', count(*) filter (where e.outcome in ('stt_error', 'timeout', 'limit')),
      'accuracy', round(avg(e.accuracy)::numeric, 0)
    ) as j
    from public.speech_events e where e.created_at >= since
    group by coalesce(nullif(e.device->>'label', ''), '?')
  ) x;
  select coalesce(jsonb_agg(q.j order by q.at desc), '[]'::jsonb) into rec from (
    select e.created_at as at, jsonb_build_object(
      'at', e.created_at, 'who', coalesce(split_part(u.email, '@', 1), '?'), 'device', e.device->>'label',
      'source', e.source, 'item', e.item, 'outcome', e.outcome, 'grade', e.grade, 'rule', e.rule,
      'expected', e.expected, 'heard', e.heard, 'heard_scored', e.heard_scored,
      'accuracy', e.accuracy, 'rec_ms', e.rec_ms, 'detail', e.detail
    ) as j
    from public.speech_events e left join auth.users u on u.id = e.user_id
    where e.created_at >= since order by e.created_at desc limit 60
  ) q;
  select count(*) filter (where share_speech_diag) into ppl from public.user_settings;
  return jsonb_build_object('since', since, 'devices', dev, 'recent', rec, 'sharing', ppl);
end $$;
revoke all on function public.vosea_speech_report(integer) from public, anon;
grant execute on function public.vosea_speech_report(integer) to authenticated;

-- ===========================================================================
-- 2026-10-17 — ElevenLabs voices in Escenas (commit 100)
-- ===========================================================================
-- mason: ElevenLabs voices join the pool next to Elena and Tomás, and "show
-- selectable characters for each scene when we have all of their lines".
--
--   - voice_units: one row per finished (voice, scene, role): every line
--     that role can say, in every wording and cast, exists for that voice.
--     `sig` fingerprints the lines and the mood tag; the app only offers a
--     voice for a role when the row's sig matches the scene as it is now
--     (a changed line or tag means the role is not finished any more).
--   - voice_retakes: a line the owner asked to be made again ("otra
--     toma"): which take everyone should hear.
--   - Everyone signed in can read both (the app needs them to know which
--     voices to offer). Only the tts Edge Function writes them, with the
--     service key, after an owner (public.app_owners) asks.
-- Safe to run twice.
-- ===========================================================================

create table if not exists public.voice_units (
  voice text not null check (char_length(voice) <= 40),
  scene text not null check (char_length(scene) <= 60),
  role text not null check (char_length(role) <= 20),
  sig text not null check (char_length(sig) <= 40),
  tag text not null default '' check (char_length(tag) <= 60),
  clips integer not null default 0,
  chars integer not null default 0,
  made_at timestamptz not null default now(),
  primary key (voice, scene, role)
);
alter table public.voice_units enable row level security;
drop policy if exists "read all" on public.voice_units;
create policy "read all" on public.voice_units for select to authenticated using (true);
revoke all on public.voice_units from anon;
grant select on public.voice_units to authenticated;

create table if not exists public.voice_retakes (
  voice text not null check (char_length(voice) <= 40),
  tag text not null default '' check (char_length(tag) <= 60),
  text text not null check (char_length(text) <= 500),
  take integer not null default 1 check (take between 1 and 50),
  made_at timestamptz not null default now(),
  primary key (voice, tag, text)
);
alter table public.voice_retakes enable row level security;
drop policy if exists "read all" on public.voice_retakes;
create policy "read all" on public.voice_retakes for select to authenticated using (true);
revoke all on public.voice_retakes from anon;
grant select on public.voice_retakes to authenticated;

-- ===========================================================================
-- 2026-10-18 — longer voice tags (commit 109)
-- ===========================================================================
-- mason's tag for the English welcome is 85 characters ("friendly,
-- explanatory, strong Argentine Rioplatense accent, speaking American
-- English"); voice_units.tag allowed 60. This raises it to 120 (the tts
-- function allows 120 too). Nothing else changes. Safe to run twice.
-- ===========================================================================

alter table public.voice_units drop constraint if exists voice_units_tag_check;
alter table public.voice_units add constraint voice_units_tag_check check (char_length(tag) <= 120);
alter table public.voice_retakes drop constraint if exists voice_retakes_tag_check;
alter table public.voice_retakes add constraint voice_retakes_tag_check check (char_length(tag) <= 120);

-- ===========================================================================
-- 2026-10-23 — register for words (commit 124)
-- ===========================================================================
-- mason: the lookup should set the coloquial / lunfardo chips, and words
-- had no register (only phrases did). This adds words.register (neutro /
-- coloquial / lunfardo, same values as phrases.register; every existing
-- word starts as neutro) and redefines vosea_restore_content() so a
-- restored backup keeps each word's register. Nothing else changes.
-- Safe to run twice.
-- ===========================================================================

alter table public.words add column if not exists register text not null default 'neutro';
alter table public.words drop constraint if exists words_register_check;
alter table public.words add constraint words_register_check check (register in ('neutro', 'coloquial', 'lunfardo'));

create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
  padd int := 0; radd int := 0; gadd int := 0;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    if n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, personal_definition, personal_example, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.personal_definition, ''), coalesce(rv.personal_example, ''), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), personal_definition = coalesce(rv.personal_definition, ''),
        personal_example = coalesce(rv.personal_example, ''),
        known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, register, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.register, 'neutro'), coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), register = coalesce(rw.register, 'neutro'), notes = coalesce(rw.notes, ''),
        example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  -- progress (2026-10-10): history only ever grows, so it's merged by id
  -- whatever p_prefer says: rows the app already has are left alone, the
  -- rest come back. Older backups (version 1) have none of this.
  insert into public.practice_log
    select (jsonb_populate_record(null::public.practice_log, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'practice', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics padd = row_count;
  insert into public.rewards
    select (jsonb_populate_record(null::public.rewards, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'rewards', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics radd = row_count;
  insert into public.game_records
    select (jsonb_populate_record(null::public.game_records, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'records', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics gadd = row_count;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd,
                            'practice_added', padd, 'rewards_added', radd, 'records_added', gadd);
end;
$$;

-- ===========================================================================
-- 2026-10-23 — live lists (commit 126)
-- ===========================================================================
-- mason: "allow sharing or maintaining of lists, without permanently adding
-- the content to your database… have the content behave as though it is in
-- my content dataset so long as the list is 'on'." His decisions: lists are
-- live; you can keep single items for good; shared ownership with
-- permissions (Dueño / Editor / Lector); a share link only gives Lector;
-- edit access goes to a person picked from Amigos; a list you add starts
-- on; kept items just join your collection; the owner can hand a list to
-- one of its editors. Plan: claude/vosea-live-lists-plan.md.
--
-- What this adds:
--   1. lists.friends_can_see (the list shows in your friends' Biblioteca)
--      and lists.app_wide (in everyone's Biblioteca; only an app owner with
--      can_view_usage can set it, through list_set_app_wide()).
--   2. list_members: one row per person per list, with their role and their
--      own on/off switch. The owner has a row too (role 'owner'), added by a
--      trigger; existing lists get one below. lists.user_id stays the owner.
--   3. Reading and writing a list follows the role:
--        lists       — the owner and members can read; only the owner can
--                      change it (name, owner_label, share_enabled,
--                      friends_can_see), and only through those columns.
--        list_items  — members, and anyone the list is visible to in their
--                      Biblioteca, can read; owner and editors can add,
--                      edit and remove. Each item records who last saved it.
--        list_members — you see your own rows, and an owner sees the rows
--                      of their lists; names come from list_people(). Every
--                      change goes through the functions below.
--   4. item_progress: your Sabido marks for items you have through a list
--      but not in your own collection (keyed like practice_log: kind + the
--      normalised Spanish text). Private per person.
--   5. Functions: list_join_by_token, list_join, library_lists, list_people,
--      list_add_member, list_set_member_role, list_remove_member,
--      list_transfer, list_set_enabled, list_set_app_wide.
--   6. vosea_delete_content() also leaves the lists you were in and clears
--      item_progress.
-- Nothing is copied or deleted from anyone's verbs / words / phrases.
-- Safe to run twice.
-- ===========================================================================

-- 1. lists: who can find it --------------------------------------------------
alter table public.lists add column if not exists friends_can_see boolean not null default false;
alter table public.lists add column if not exists app_wide boolean not null default false;

-- 2. list_members -------------------------------------------------------------
create table if not exists public.list_members (
  list_id uuid not null references public.lists(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'reader',
  enabled boolean not null default true,
  added_at timestamptz not null default now(),
  primary key (list_id, user_id)
);
alter table public.list_members drop constraint if exists list_members_role_check;
alter table public.list_members add constraint list_members_role_check check (role in ('owner', 'editor', 'reader'));
create index if not exists list_members_user_idx on public.list_members (user_id);
alter table public.list_members enable row level security;

-- Every list has its owner as a member (their on/off switch lives there).
create or replace function public.vosea_list_owner_member()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.list_members (list_id, user_id, role, enabled)
  values (new.id, new.user_id, 'owner', true)
  on conflict (list_id, user_id) do update set role = 'owner';
  return new;
end $$;
drop trigger if exists lists_owner_member on public.lists;
create trigger lists_owner_member after insert on public.lists
  for each row execute function public.vosea_list_owner_member();

insert into public.list_members (list_id, user_id, role, enabled)
select l.id, l.user_id, 'owner', true from public.lists l
on conflict (list_id, user_id) do update set role = 'owner';

-- Your role in a list: 'owner', 'editor', 'reader' or null. Security definer
-- so the policies below can use it without looking at each other (which
-- would recurse).
create or replace function public.vosea_list_role(p_list uuid)
returns text language sql stable security definer set search_path = public as $$
  select case
    when exists (select 1 from public.lists l where l.id = p_list and l.user_id = auth.uid()) then 'owner'
    else (select m.role from public.list_members m
          where m.list_id = p_list and m.user_id = auth.uid() and m.role in ('editor', 'reader'))
  end;
$$;

-- Whether a list is in your Biblioteca: app-wide, or a friend's list they
-- made visible to friends.
create or replace function public.vosea_list_visible(p_list uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.lists l
    where l.id = p_list and (
      l.app_wide
      or (l.friends_can_see and exists (
        select 1 from public.friendships f
        where f.status = 'accepted'
          and ((f.requester = auth.uid() and f.addressee = l.user_id)
            or (f.addressee = auth.uid() and f.requester = l.user_id))))));
$$;

-- An app owner who can publish to everyone's Biblioteca.
create or replace function public.vosea_is_publisher()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.app_owners o where o.user_id = auth.uid() and o.can_view_usage);
$$;

-- 3. policies -----------------------------------------------------------------
drop policy if exists "select own lists" on public.lists;
create policy "select own lists" on public.lists
  for select using (auth.uid() = user_id or public.vosea_list_role(id) is not null);

drop policy if exists "insert own lists" on public.lists;
create policy "insert own lists" on public.lists
  for insert with check (auth.uid() = user_id and app_wide = false);

drop policy if exists "update own lists" on public.lists;
create policy "update own lists" on public.lists
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- The owner changes the list only through these columns; who owns it and
-- whether it's app-wide go through list_transfer() / list_set_app_wide().
revoke update on public.lists from anon, authenticated;
grant update (name, owner_label, share_enabled, friends_can_see) on public.lists to authenticated;

alter table public.list_items add column if not exists edited_by_name text not null default '';
alter table public.list_items add column if not exists edited_at timestamptz;

drop policy if exists "select own list items" on public.list_items;
create policy "select own list items" on public.list_items
  for select using (public.vosea_list_role(list_id) is not null or public.vosea_list_visible(list_id));

drop policy if exists "insert own list items" on public.list_items;
create policy "insert own list items" on public.list_items
  for insert with check (public.vosea_list_role(list_id) in ('owner', 'editor'));

drop policy if exists "update list items" on public.list_items;
create policy "update list items" on public.list_items
  for update using (public.vosea_list_role(list_id) in ('owner', 'editor'))
  with check (public.vosea_list_role(list_id) in ('owner', 'editor'));

drop policy if exists "delete own list items" on public.list_items;
create policy "delete own list items" on public.list_items
  for delete using (public.vosea_list_role(list_id) in ('owner', 'editor'));

revoke update on public.list_items from anon, authenticated;
grant update (data) on public.list_items to authenticated;

-- Who saved an item last ("editado por Laura"): the person's display name.
create or replace function public.vosea_list_item_stamp()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    new.edited_by_name := coalesce((select p.display_name from public.profiles p where p.user_id = auth.uid()), '');
    new.edited_at := now();
  end if;
  return new;
end $$;
drop trigger if exists list_items_stamp on public.list_items;
create trigger list_items_stamp before insert or update on public.list_items
  for each row execute function public.vosea_list_item_stamp();

drop policy if exists "select list members" on public.list_members;
create policy "select list members" on public.list_members
  for select using (user_id = auth.uid() or public.vosea_list_role(list_id) = 'owner');
revoke insert, update, delete on public.list_members from anon, authenticated;

-- 4. item_progress --------------------------------------------------------------
create table if not exists public.item_progress (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  item_kind text not null,
  item_key text not null,
  known boolean not null default false,
  known_forms jsonb not null default '{}',
  updated_at timestamptz not null default now(),
  primary key (user_id, item_kind, item_key)
);
alter table public.item_progress drop constraint if exists item_progress_kind_check;
alter table public.item_progress add constraint item_progress_kind_check check (item_kind in ('verb', 'word', 'phrase'));
alter table public.item_progress drop constraint if exists item_progress_shape_check;
alter table public.item_progress add constraint item_progress_shape_check
  check (char_length(item_key) between 1 and 200 and jsonb_typeof(known_forms) = 'object');
alter table public.item_progress enable row level security;
drop policy if exists "select own progress" on public.item_progress;
create policy "select own progress" on public.item_progress for select using (auth.uid() = user_id);
drop policy if exists "insert own progress" on public.item_progress;
create policy "insert own progress" on public.item_progress for insert with check (auth.uid() = user_id);
drop policy if exists "update own progress" on public.item_progress;
create policy "update own progress" on public.item_progress for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "delete own progress" on public.item_progress;
create policy "delete own progress" on public.item_progress for delete using (auth.uid() = user_id);

-- 5. functions --------------------------------------------------------------------
-- A person's display name (profiles is private to its owner).
create or replace function public.vosea_display_name(p_user uuid)
returns text language sql stable security definer set search_path = public as $$
  select coalesce((select display_name from public.profiles where user_id = p_user), '?');
$$;
revoke execute on function public.vosea_display_name(uuid) from public, anon, authenticated;

-- Join a list from its share link, as Lector. { result, list_id }:
--   joined / already (you were in it) / owner (it's yours) / not_found
create or replace function public.list_join_by_token(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); l public.lists;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into l from public.lists where share_token = p_token and share_enabled = true;
  if not found then return json_build_object('result', 'not_found'); end if;
  if l.user_id = me then return json_build_object('result', 'owner', 'list_id', l.id); end if;
  if exists (select 1 from public.list_members where list_id = l.id and user_id = me) then
    update public.list_members set enabled = true where list_id = l.id and user_id = me;
    return json_build_object('result', 'already', 'list_id', l.id);
  end if;
  insert into public.list_members (list_id, user_id, role, enabled) values (l.id, me, 'reader', true);
  return json_build_object('result', 'joined', 'list_id', l.id);
end $$;

-- Join a list from your Biblioteca, as Lector.
create or replace function public.list_join(p_list uuid)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); owner uuid;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select user_id into owner from public.lists where id = p_list;
  if not found or not public.vosea_list_visible(p_list) then
    if owner = me then return json_build_object('result', 'owner', 'list_id', p_list); end if;
    return json_build_object('result', 'not_found');
  end if;
  if owner = me then return json_build_object('result', 'owner', 'list_id', p_list); end if;
  if exists (select 1 from public.list_members where list_id = p_list and user_id = me) then
    update public.list_members set enabled = true where list_id = p_list and user_id = me;
    return json_build_object('result', 'already', 'list_id', p_list);
  end if;
  insert into public.list_members (list_id, user_id, role, enabled) values (p_list, me, 'reader', true);
  return json_build_object('result', 'joined', 'list_id', p_list);
end $$;

-- Your Biblioteca: app-wide lists and your friends' visible lists (not your
-- own), with how many of each kind, and whether you're already in it.
create or replace function public.library_lists()
returns table (list_id uuid, name text, owner_name text, source text,
               n_verbs int, n_words int, n_phrases int, joined boolean)
language sql stable security definer set search_path = public as $$
  select l.id, l.name, public.vosea_display_name(l.user_id),
         case when l.app_wide then 'app' else 'friend' end,
         (select count(*)::int from public.list_items i where i.list_id = l.id and i.item_type = 'verb'),
         (select count(*)::int from public.list_items i where i.list_id = l.id and i.item_type = 'word'),
         (select count(*)::int from public.list_items i where i.list_id = l.id and i.item_type = 'phrase'),
         exists (select 1 from public.list_members m where m.list_id = l.id and m.user_id = auth.uid())
  from public.lists l
  where auth.uid() is not null and l.user_id <> auth.uid() and public.vosea_list_visible(l.id)
  order by (not l.app_wide), lower(l.name);
$$;

-- The people in a list. The owner sees everyone; others see the owner and
-- the editors, plus themselves (Lectores who joined by link may be
-- strangers to each other).
create or replace function public.list_people(p_list uuid)
returns table (user_id uuid, display_name text, role text, is_me boolean, added_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare my_role text := public.vosea_list_role(p_list);
begin
  if my_role is null then return; end if;
  return query
    select m.user_id, public.vosea_display_name(m.user_id), m.role, m.user_id = auth.uid(), m.added_at
    from public.list_members m
    where m.list_id = p_list and (my_role = 'owner' or m.role in ('owner', 'editor') or m.user_id = auth.uid())
    order by case m.role when 'owner' then 0 when 'editor' then 1 else 2 end, lower(public.vosea_display_name(m.user_id));
end $$;

-- How many Lectores a list has (for everyone in it).
create or replace function public.list_reader_count(p_list uuid)
returns int language sql stable security definer set search_path = public as $$
  select case when public.vosea_list_role(p_list) is null then 0
    else (select count(*)::int from public.list_members m where m.list_id = p_list and m.role = 'reader') end;
$$;

-- The owner adds a friend, as Editor or Lector (or changes their role if
-- they're already in it). Result: added / updated / not_friend / not_owner.
create or replace function public.list_add_member(p_list uuid, p_user uuid, p_role text)
returns text language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'sign_in_required'; end if;
  if p_role not in ('editor', 'reader') then raise exception 'bad_role'; end if;
  if public.vosea_list_role(p_list) is distinct from 'owner' then return 'not_owner'; end if;
  if p_user = me then return 'not_friend'; end if;
  if not exists (select 1 from public.friendships f where f.status = 'accepted'
                 and ((f.requester = me and f.addressee = p_user) or (f.addressee = me and f.requester = p_user))) then
    return 'not_friend';
  end if;
  if exists (select 1 from public.list_members where list_id = p_list and user_id = p_user) then
    update public.list_members set role = p_role where list_id = p_list and user_id = p_user;
    return 'updated';
  end if;
  insert into public.list_members (list_id, user_id, role, enabled) values (p_list, p_user, p_role, true);
  return 'added';
end $$;

-- The owner makes someone in the list an Editor or a Lector.
create or replace function public.list_set_member_role(p_list uuid, p_user uuid, p_role text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if p_role not in ('editor', 'reader') then raise exception 'bad_role'; end if;
  if public.vosea_list_role(p_list) is distinct from 'owner' then return false; end if;
  update public.list_members set role = p_role where list_id = p_list and user_id = p_user and role <> 'owner';
  return found;
end $$;

-- The owner removes someone, or you leave a list (an owner can't leave:
-- they delete the list or hand it over first).
create or replace function public.list_remove_member(p_list uuid, p_user uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); my_role text := public.vosea_list_role(p_list);
begin
  if me is null or my_role is null then return false; end if;
  if p_user = me then
    if my_role = 'owner' then return false; end if;
  elsif my_role <> 'owner' then
    return false;
  end if;
  delete from public.list_members where list_id = p_list and user_id = p_user and role <> 'owner';
  return found;
end $$;

-- The owner hands the list to one of its editors; the old owner stays on
-- as an editor.
create or replace function public.list_transfer(p_list uuid, p_user uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null or public.vosea_list_role(p_list) is distinct from 'owner' then return false; end if;
  if not exists (select 1 from public.list_members where list_id = p_list and user_id = p_user and role = 'editor') then
    return false;
  end if;
  update public.lists set user_id = p_user, owner_label = public.vosea_display_name(p_user), app_wide = false
    where id = p_list;
  update public.list_members set role = 'owner' where list_id = p_list and user_id = p_user;
  insert into public.list_members (list_id, user_id, role, enabled) values (p_list, me, 'editor', true)
    on conflict (list_id, user_id) do update set role = 'editor';
  return true;
end $$;

-- Your own on/off switch for a list you're in (owner included).
create or replace function public.list_set_enabled(p_list uuid, p_enabled boolean)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.list_members set enabled = coalesce(p_enabled, true)
    where list_id = p_list and user_id = auth.uid();
  if not found and exists (select 1 from public.lists where id = p_list and user_id = auth.uid()) then
    insert into public.list_members (list_id, user_id, role, enabled) values (p_list, auth.uid(), 'owner', coalesce(p_enabled, true));
    return true;
  end if;
  return found;
end $$;

-- Put one of your lists in everyone's Biblioteca (app owners only).
create or replace function public.list_set_app_wide(p_list uuid, p_on boolean)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if not public.vosea_is_publisher() then return false; end if;
  update public.lists set app_wide = coalesce(p_on, false) where id = p_list and user_id = auth.uid();
  return found;
end $$;

revoke execute on function public.vosea_list_owner_member() from public, anon, authenticated;
revoke execute on function public.vosea_list_item_stamp() from public, anon, authenticated;
revoke execute on function public.list_join_by_token(text) from public, anon;
revoke execute on function public.list_join(uuid) from public, anon;
revoke execute on function public.library_lists() from public, anon;
revoke execute on function public.list_people(uuid) from public, anon;
revoke execute on function public.list_reader_count(uuid) from public, anon;
revoke execute on function public.list_add_member(uuid, uuid, text) from public, anon;
revoke execute on function public.list_set_member_role(uuid, uuid, text) from public, anon;
revoke execute on function public.list_remove_member(uuid, uuid) from public, anon;
revoke execute on function public.list_transfer(uuid, uuid) from public, anon;
revoke execute on function public.list_set_enabled(uuid, boolean) from public, anon;
revoke execute on function public.list_set_app_wide(uuid, boolean) from public, anon;
revoke execute on function public.vosea_is_publisher() from public, anon;
grant execute on function public.list_join_by_token(text) to authenticated;
grant execute on function public.list_join(uuid) to authenticated;
grant execute on function public.library_lists() to authenticated;
grant execute on function public.list_people(uuid) to authenticated;
grant execute on function public.list_reader_count(uuid) to authenticated;
grant execute on function public.list_add_member(uuid, uuid, text) to authenticated;
grant execute on function public.list_set_member_role(uuid, uuid, text) to authenticated;
grant execute on function public.list_remove_member(uuid, uuid) to authenticated;
grant execute on function public.list_transfer(uuid, uuid) to authenticated;
grant execute on function public.list_set_enabled(uuid, boolean) to authenticated;
grant execute on function public.list_set_app_wide(uuid, boolean) to authenticated;
grant execute on function public.vosea_is_publisher() to authenticated;
grant execute on function public.vosea_list_role(uuid) to authenticated;
grant execute on function public.vosea_list_visible(uuid) to authenticated;

-- 6. Borrar contenido also leaves the lists you were in -------------------------
create or replace function public.vosea_delete_content()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  nv int; nw int; np int; nl int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  delete from public.lists where user_id = uid;   get diagnostics nl = row_count;
  perform public.list_remove_member(m.list_id, uid) from public.list_members m where m.user_id = uid and m.role <> 'owner';
  delete from public.item_progress where user_id = uid;
  delete from public.verbs where user_id = uid;   get diagnostics nv = row_count;
  delete from public.words where user_id = uid;   get diagnostics nw = row_count;
  delete from public.phrases where user_id = uid; get diagnostics np = row_count;
  return jsonb_build_object('verbs', nv, 'words', nw, 'phrases', np, 'lists', nl);
end;
$$;

-- ===========================================================================
-- 2026-10-23 — list extras (commit 127)
-- ===========================================================================
-- Follow-ups to live lists (mason: "implement all of the small build
-- suggestions"). Run after pending_2026-10-23_live_lists.sql.
--   1. list_members.added_by: who put you in a list (you, when you join by
--      link or from the Biblioteca; the owner, when they add you). The app
--      uses it to say "Laura te agregó a «Cocina»". It fills itself in from
--      whoever is signed in, so no function had to change. Existing rows
--      stay empty (no notice for them).
--   2. list_new_token(): the owner gives a list a new share link; the old
--      link stops working. People already in the list stay in.
--      (Turning the link off and on is plain lists.share_enabled, which the
--      owner could already change.)
--   3. Backups also keep the shared lists you're in and your Sabido marks
--      on their items (item_progress). vosea_restore_lists() brings them
--      back after a restore. A backup is the person's own data, so it
--      can't grant a role: a list comes back with you as Lector, and only
--      if its link still works or it's in your Biblioteca. An owner can
--      make you Editor again.
-- Safe to run twice.
-- ===========================================================================

-- 1. who added you ------------------------------------------------------------
alter table public.list_members add column if not exists added_by uuid default auth.uid()
  references auth.users(id) on delete set null;

-- 2. a new share link -----------------------------------------------------------
create or replace function public.list_new_token(p_list uuid)
returns text language plpgsql security definer set search_path = public as $$
declare tok text;
begin
  if public.vosea_list_role(p_list) is distinct from 'owner' then return null; end if;
  loop
    tok := encode(gen_random_bytes(16), 'hex');
    exit when not exists (select 1 from public.lists where share_token = tok);
  end loop;
  update public.lists set share_token = tok where id = p_list;
  return tok;
end $$;
revoke execute on function public.list_new_token(uuid) from public, anon;
grant execute on function public.list_new_token(uuid) to authenticated;

-- 3. backups -----------------------------------------------------------------------
create or replace function public.vosea_backup_content()
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v jsonb; w jsonb; p jsonb; l jsonb; c jsonb; pr jsonb; rw jsonb; gr jsonb; ms jsonb; ip jsonb;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into v from public.verbs x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into w from public.words x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'id' - 'user_id' - 'created_at' order by x.created_at), '[]') into p from public.phrases x where x.user_id = uid;
  select coalesce(jsonb_agg(jsonb_build_object(
      'name', x.name, 'owner_label', x.owner_label, 'share_token', x.share_token, 'share_enabled', x.share_enabled,
      'items', coalesce((select jsonb_agg(jsonb_build_object('item_type', i.item_type, 'data', i.data) order by i.created_at)
                         from public.list_items i where i.list_id = x.id), '[]'))
      order by x.created_at), '[]') into l from public.lists x where x.user_id = uid;
  -- progress (2026-10-10): the practice history, the album rewards and the
  -- game records, with their ids so a restore never duplicates a row
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.shown_at), '[]') into pr from public.practice_log x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.earned_at), '[]') into rw from public.rewards x where x.user_id = uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.started_at), '[]') into gr from public.game_records x where x.user_id = uid;
  -- live lists (2026-10-23): the lists shared with you, and your Sabido marks
  -- on items you have through them
  select coalesce(jsonb_agg(jsonb_build_object('list_id', m.list_id, 'name', x.name, 'share_token', x.share_token,
      'role', m.role, 'enabled', m.enabled) order by m.added_at), '[]') into ms
    from public.list_members m join public.lists x on x.id = m.list_id
    where m.user_id = uid and m.role <> 'owner' and x.user_id <> uid;
  select coalesce(jsonb_agg(to_jsonb(x) - 'user_id' order by x.updated_at), '[]') into ip from public.item_progress x where x.user_id = uid;
  c := jsonb_build_object('verbs', jsonb_array_length(v), 'words', jsonb_array_length(w),
                          'phrases', jsonb_array_length(p), 'lists', jsonb_array_length(l),
                          'practice', jsonb_array_length(pr), 'rewards', jsonb_array_length(rw), 'records', jsonb_array_length(gr),
                          'shared', jsonb_array_length(ms), 'progress', jsonb_array_length(ip));
  -- Never replace a backup with an empty one (e.g. backing up right after
  -- deleting everything would otherwise wipe out the only copy).
  if (c->>'verbs')::int + (c->>'words')::int + (c->>'phrases')::int + (c->>'lists')::int + (c->>'practice')::int
     + (c->>'shared')::int = 0 then
    raise exception 'nothing_to_backup';
  end if;
  insert into public.content_backups (user_id, data, counts, created_at)
  values (uid, jsonb_build_object('version', 3, 'verbs', v, 'words', w, 'phrases', p, 'lists', l, 'practice', pr, 'rewards', rw,
                                  'records', gr, 'memberships', ms, 'item_progress', ip), c, now())
  on conflict (user_id) do update set data = excluded.data, counts = excluded.counts, created_at = excluded.created_at;
  return c || jsonb_build_object('created_at', now());
end;
$$;

-- After vosea_restore_content(): the shared lists you were in, and your
-- Sabido marks on their items. p_prefer as in vosea_restore_content():
-- 'backup' replaces marks you have now, 'active' keeps them.
-- Result: { lists_joined, progress_added }.
create or replace function public.vosea_restore_lists(p_prefer text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  b record; r jsonb; l public.lists;
  nj int := 0; np int := 0; n int;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then return jsonb_build_object('lists_joined', 0, 'progress_added', 0); end if;
  for r in select * from jsonb_array_elements(coalesce(b.data->'memberships', '[]'::jsonb)) loop
    begin
      select * into l from public.lists where id = (r->>'list_id')::uuid;
      if not found or l.user_id = uid then continue; end if;
      if exists (select 1 from public.list_members m where m.list_id = l.id and m.user_id = uid) then continue; end if;
      if not ((l.share_enabled and l.share_token = r->>'share_token') or public.vosea_list_visible(l.id)) then continue; end if;
      insert into public.list_members (list_id, user_id, role, enabled, added_by)
      values (l.id, uid, 'reader', coalesce((r->>'enabled')::boolean, true), uid);
      nj := nj + 1;
    exception when others then null; -- a malformed entry is skipped
    end;
  end loop;
  for r in select * from jsonb_array_elements(coalesce(b.data->'item_progress', '[]'::jsonb)) loop
    begin
      insert into public.item_progress (user_id, item_kind, item_key, known, known_forms, updated_at)
      values (uid, r->>'item_kind', r->>'item_key', coalesce((r->>'known')::boolean, false),
              coalesce(r->'known_forms', '{}'::jsonb), coalesce((r->>'updated_at')::timestamptz, now()))
      on conflict (user_id, item_kind, item_key) do update
        set known = excluded.known, known_forms = excluded.known_forms, updated_at = excluded.updated_at
        where p_prefer = 'backup';
      get diagnostics n = row_count;
      np := np + n;
    exception when others then null;
    end;
  end loop;
  return jsonb_build_object('lists_joined', nj, 'progress_added', np);
end $$;
revoke execute on function public.vosea_restore_lists(text) from public, anon;
grant execute on function public.vosea_restore_lists(text) to authenticated;

-- ===========================================================================
-- 2026-10-23 — easier friends (commit 130)
-- ===========================================================================
-- mason: "i've twice now tried to add people with the share link request
-- code ping pong that we do and it's resulted in confusion and stalled out
-- the process." He picked:
--   1. The invite link counts as your yes: whoever opens it and taps
--      Agregar is your friend right away, with no accept step. The link has
--      its own token (profiles.invite_token), separate from the friend code,
--      and you can make a new one (the old link stops working). A typed
--      friend code still sends a request to accept, as before.
--   2. Requests come to you (in the app; no SQL needed).
--   3. Amigos in the account menu and in a list's "Agregar a un amigo" (no
--      SQL needed).
--   4. Add by exact email: sends a request, which they accept. There's
--      still no directory or name search; at most 20 email lookups a day
--      per person (api_usage, like the paid functions), so emails can't be
--      tried in bulk. An unknown email answers not_found.
-- Safe to run twice.
-- ===========================================================================

-- 1. invite tokens ------------------------------------------------------------
alter table public.profiles add column if not exists invite_token text;
update public.profiles set invite_token = encode(gen_random_bytes(12), 'hex') where invite_token is null;
alter table public.profiles alter column invite_token set default encode(gen_random_bytes(12), 'hex');
alter table public.profiles alter column invite_token set not null;
create unique index if not exists profiles_invite_token_idx on public.profiles (invite_token);

-- Who an invite link is from (shown as "Agregar a mason"). { name } or null.
create or replace function public.friend_invite_info(p_token text)
returns json language sql stable security definer set search_path = public as $$
  select case when p.user_id is null then null
    else json_build_object('name', p.display_name, 'self', p.user_id = auth.uid()) end
  from (select 1) one
  left join public.profiles p on p.invite_token = lower(btrim(coalesce(p_token, '')));
$$;

-- Accept an invite link: you're friends right away. { result, name }:
--   friends   you're now friends
--   already   you already were
--   self      it's your own link
--   not_found no such link (or it was replaced by a new one)
create or replace function public.friend_accept_invite(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  other public.profiles;
  f public.friendships;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into other from public.profiles where invite_token = lower(btrim(coalesce(p_token, '')));
  if not found then return json_build_object('result', 'not_found'); end if;
  if other.user_id = me then return json_build_object('result', 'self'); end if;
  select * into f from public.friendships
    where least(requester, addressee) = least(me, other.user_id) and greatest(requester, addressee) = greatest(me, other.user_id);
  if found then
    if f.status = 'accepted' then return json_build_object('result', 'already', 'name', other.display_name); end if;
    update public.friendships set status = 'accepted', responded_at = now() where id = f.id;
    return json_build_object('result', 'friends', 'name', other.display_name);
  end if;
  insert into public.friendships (requester, addressee, status, responded_at) values (other.user_id, me, 'accepted', now());
  return json_build_object('result', 'friends', 'name', other.display_name);
end $$;

-- A new invite link for you; the old one stops working. Returns the token.
create or replace function public.friend_new_invite()
returns text language plpgsql security definer set search_path = public as $$
declare tok text;
begin
  if auth.uid() is null then raise exception 'sign_in_required'; end if;
  loop
    tok := encode(gen_random_bytes(12), 'hex');
    exit when not exists (select 1 from public.profiles where invite_token = tok);
  end loop;
  update public.profiles set invite_token = tok where user_id = auth.uid();
  return tok;
end $$;

-- 4. a request by exact email --------------------------------------------------
-- { result, name } like friend_request(): sent / accepted (they had asked
-- you) / already / self / not_found / too_many (20 waiting) / daily_limit.
create or replace function public.friend_request_email(p_email text)
returns json language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  them uuid;
  nm text;
  f public.friendships;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  if not public.api_usage_bump(me, 'friend-email', 20) then return json_build_object('result', 'daily_limit'); end if;
  select u.id into them from auth.users u where lower(u.email) = lower(btrim(coalesce(p_email, ''))) limit 1;
  if them is null then return json_build_object('result', 'not_found'); end if;
  if them = me then return json_build_object('result', 'self'); end if;
  nm := coalesce((select display_name from public.profiles where user_id = them), split_part(btrim(p_email), '@', 1));
  select * into f from public.friendships
    where least(requester, addressee) = least(me, them) and greatest(requester, addressee) = greatest(me, them);
  if found then
    if f.status = 'pending' and f.addressee = me then
      update public.friendships set status = 'accepted', responded_at = now() where id = f.id;
      return json_build_object('result', 'accepted', 'name', nm);
    end if;
    return json_build_object('result', 'already', 'name', nm);
  end if;
  if (select count(*) from public.friendships where requester = me and status = 'pending') >= 20 then
    return json_build_object('result', 'too_many');
  end if;
  insert into public.friendships (requester, addressee) values (me, them);
  return json_build_object('result', 'sent', 'name', nm);
end $$;

revoke execute on function public.friend_invite_info(text) from public, anon;
revoke execute on function public.friend_accept_invite(text) from public, anon;
revoke execute on function public.friend_new_invite() from public, anon;
revoke execute on function public.friend_request_email(text) from public, anon;
grant execute on function public.friend_invite_info(text) to authenticated;
grant execute on function public.friend_accept_invite(text) to authenticated;
grant execute on function public.friend_new_invite() to authenticated;
grant execute on function public.friend_request_email(text) to authenticated;

-- ===========================================================================
-- 2026-10-23 — push notifications (commit 131)
-- ===========================================================================
-- mason: "let's build it" (web push). First build: events only (the daily
-- reminder comes later). What notifies whom:
--   friend_request  someone sent you a friend request (code or email)
--   friend_accepted someone accepted your request
--   friend_joined   someone used your invite link: you're friends
--   list_added      someone added you to a list (as Editor or Lector)
--   list_role       your role in a list changed
--   list_owner      a list was handed to you
--   reto_new        a friend challenged you
--   reto_done       your friend played the challenge you sent
--
-- How it fits together:
--   * push_subscriptions: one row per device that turned notifications on
--     (the browser's endpoint and keys, the app language, and which groups
--     it wants: friends / lists / retos). Private to each person; written
--     through push_subscribe() / push_unsubscribe() / push_set_prefs().
--   * push_outbox: triggers on friendships, list_members, lists and
--     challenges add a row for each event above. Nobody can read or write it
--     except the push-send Edge Function (service role), so a notification
--     can only come from something that really happened in the database.
--   * The app calls push-send right after it does one of those things (and
--     once at startup); push-send sends that caller's pending rows, plus
--     anyone's rows that have been waiting over a minute, and deletes
--     subscriptions the browser says are gone.
-- Nothing is ever sent for something you did yourself.
-- Safe to run twice.
-- ===========================================================================

create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  device text not null default '',
  lang text not null default 'es',
  prefs jsonb not null default '{"friends": true, "lists": true, "retos": true}',
  created_at timestamptz not null default now(),
  last_ok_at timestamptz,
  fail_count int not null default 0
);
alter table public.push_subscriptions drop constraint if exists push_subscriptions_shape_check;
alter table public.push_subscriptions add constraint push_subscriptions_shape_check
  check (endpoint ~ '^https://' and char_length(endpoint) <= 1000 and char_length(p256dh) between 80 and 100
         and char_length(auth) between 16 and 32 and char_length(device) <= 60 and lang in ('es', 'en')
         and jsonb_typeof(prefs) = 'object');
create index if not exists push_subscriptions_user_idx on public.push_subscriptions (user_id);
alter table public.push_subscriptions enable row level security;
drop policy if exists "select own push" on public.push_subscriptions;
create policy "select own push" on public.push_subscriptions for select using (auth.uid() = user_id);
revoke insert, update, delete on public.push_subscriptions from anon, authenticated;

-- This device's subscription (a browser endpoint belongs to one person at a
-- time: signing in with another account on the same phone moves it).
create or replace function public.push_subscribe(p_endpoint text, p_p256dh text, p_auth text, p_device text, p_lang text, p_prefs jsonb)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'sign_in_required'; end if;
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id <> auth.uid();
  insert into public.push_subscriptions (user_id, endpoint, p256dh, auth, device, lang, prefs)
  values (auth.uid(), p_endpoint, p_p256dh, p_auth, left(coalesce(p_device, ''), 60),
          case when p_lang = 'en' then 'en' else 'es' end,
          coalesce(p_prefs, '{"friends": true, "lists": true, "retos": true}'::jsonb))
  on conflict (endpoint) do update set p256dh = excluded.p256dh, auth = excluded.auth, device = excluded.device,
    lang = excluded.lang, prefs = excluded.prefs, fail_count = 0;
  return true;
end $$;

create or replace function public.push_unsubscribe(p_endpoint text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
  return found;
end $$;

create or replace function public.push_set_prefs(p_endpoint text, p_prefs jsonb, p_lang text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.push_subscriptions
    set prefs = coalesce(p_prefs, prefs), lang = case when p_lang = 'en' then 'en' when p_lang = 'es' then 'es' else lang end
    where endpoint = p_endpoint and user_id = auth.uid();
  return found;
end $$;

revoke execute on function public.push_subscribe(text, text, text, text, text, jsonb) from public, anon;
revoke execute on function public.push_unsubscribe(text) from public, anon;
revoke execute on function public.push_set_prefs(text, jsonb, text) from public, anon;
grant execute on function public.push_subscribe(text, text, text, text, text, jsonb) to authenticated;
grant execute on function public.push_unsubscribe(text) to authenticated;
grant execute on function public.push_set_prefs(text, jsonb, text) to authenticated;

-- The outbox ----------------------------------------------------------------
create table if not exists public.push_outbox (
  id bigint generated always as identity primary key,
  target uuid not null references auth.users(id) on delete cascade,
  actor uuid,
  kind text not null,
  data jsonb not null default '{}',
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index if not exists push_outbox_pending_idx on public.push_outbox (created_at) where sent_at is null;
alter table public.push_outbox enable row level security;
revoke all on public.push_outbox from anon, authenticated;

create or replace function public.vosea_push(p_target uuid, p_kind text, p_data jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_target is null or p_target = auth.uid() then return; end if; -- never for your own doing
  if not exists (select 1 from public.push_subscriptions where user_id = p_target) then return; end if;
  insert into public.push_outbox (target, actor, kind, data) values (p_target, auth.uid(), p_kind, coalesce(p_data, '{}'));
end $$;
revoke execute on function public.vosea_push(uuid, text, jsonb) from public, anon, authenticated;

-- friendships
create or replace function public.vosea_push_friendships()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.status = 'pending' then
      perform public.vosea_push(new.addressee, 'friend_request', jsonb_build_object('who', new.requester));
    elsif new.status = 'accepted' then
      -- an invite link: the inviter is the requester
      perform public.vosea_push(new.requester, 'friend_joined', jsonb_build_object('who', new.addressee));
    end if;
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'accepted' then
    perform public.vosea_push(case when auth.uid() = new.requester then new.addressee else new.requester end,
      'friend_accepted', jsonb_build_object('who', coalesce(auth.uid(), new.addressee)));
  end if;
  return null;
end $$;
drop trigger if exists friendships_push on public.friendships;
create trigger friendships_push after insert or update on public.friendships
  for each row execute function public.vosea_push_friendships();

-- list_members (added, role changed) and lists (handed over)
create or replace function public.vosea_push_list_members()
returns trigger language plpgsql security definer set search_path = public as $$
declare nm text;
begin
  select name into nm from public.lists where id = new.list_id;
  if tg_op = 'INSERT' then
    if new.role in ('editor', 'reader') and new.added_by is not null and new.added_by <> new.user_id then
      perform public.vosea_push(new.user_id, 'list_added', jsonb_build_object('who', new.added_by, 'list', new.list_id, 'name', nm, 'role', new.role));
    end if;
  elsif tg_op = 'UPDATE' and old.role is distinct from new.role and new.role in ('editor', 'reader') and old.role <> 'owner' then
    perform public.vosea_push(new.user_id, 'list_role', jsonb_build_object('list', new.list_id, 'name', nm, 'role', new.role));
  end if;
  return null;
end $$;
drop trigger if exists list_members_push on public.list_members;
create trigger list_members_push after insert or update on public.list_members
  for each row execute function public.vosea_push_list_members();

create or replace function public.vosea_push_lists()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.user_id is distinct from new.user_id then
    perform public.vosea_push(new.user_id, 'list_owner', jsonb_build_object('who', old.user_id, 'list', new.id, 'name', new.name));
  end if;
  return null;
end $$;
drop trigger if exists lists_push on public.lists;
create trigger lists_push after update on public.lists
  for each row execute function public.vosea_push_lists();

-- challenges
create or replace function public.vosea_push_challenges()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform public.vosea_push(new.recipient, 'reto_new', jsonb_build_object('who', new.sender, 'title', new.title));
  elsif tg_op = 'UPDATE' and old.recipient_result is null and new.recipient_result is not null then
    perform public.vosea_push(new.sender, 'reto_done', jsonb_build_object('who', new.recipient, 'title', new.title));
  end if;
  return null;
end $$;
drop trigger if exists challenges_push on public.challenges;
create trigger challenges_push after insert or update on public.challenges
  for each row execute function public.vosea_push_challenges();

revoke execute on function public.vosea_push_friendships() from public, anon, authenticated;
revoke execute on function public.vosea_push_list_members() from public, anon, authenticated;
revoke execute on function public.vosea_push_lists() from public, anon, authenticated;
revoke execute on function public.vosea_push_challenges() from public, anon, authenticated;

-- ===========================================================================
-- 2026-10-24 — the Biblioteca keeps copies (commit 136)
-- ===========================================================================
-- mason: "the idea of publishing is so that there is a repository to gather
-- lists that aren't tied to the account. this way i can clear lists i have
-- and only keep the ones i am actively working on, meanwhile the content
-- from inactive lists is still available." He picked:
--   * a frozen copy: Publicar saves a snapshot of the list to the
--     Biblioteca. Later edits don't reach it until you publish again
--     (Publicar → Listo refreshes it). Deleting your list doesn't touch it.
--   * on a published list, the delete button is "Quitar de mis listas":
--     your list goes, the copy stays.
-- Agregar in the Biblioteca makes you your own list from the copy (its items
-- live only in that list, like an import with "Solo en la lista"; on/off as
-- usual). The publisher can take a copy out of the Biblioteca there, or by
-- setting the list back to "No publicada".
-- Share links (Compartir) are unchanged: they still put people in your
-- live list.
-- Lists published before this (lists.app_wide / friends_can_see) become
-- copies here, and those two flags are cleared; anyone who had already
-- joined one of them stays in it.
-- Run after the 2026-10-23 live-lists SQL. Safe to run twice.
-- ===========================================================================

create table if not exists public.library_entries (
  id uuid primary key default gen_random_uuid(),
  publisher uuid not null default auth.uid() references auth.users(id) on delete cascade,
  source_list uuid references public.lists(id) on delete set null,
  name text not null,
  level text not null,
  items jsonb not null default '[]',
  n_verbs int not null default 0,
  n_words int not null default 0,
  n_phrases int not null default 0,
  published_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.library_entries drop constraint if exists library_entries_shape_check;
alter table public.library_entries add constraint library_entries_shape_check
  check (char_length(name) between 1 and 200 and level in ('all', 'friends') and jsonb_typeof(items) = 'array');
create unique index if not exists library_entries_source_idx on public.library_entries (source_list) where source_list is not null;
create index if not exists library_entries_publisher_idx on public.library_entries (publisher);
alter table public.library_entries enable row level security;
-- You can read your own entries (the app shows each list's level from them);
-- everyone else's come through library_lists().
drop policy if exists "select own library entries" on public.library_entries;
create policy "select own library entries" on public.library_entries for select using (publisher = auth.uid());
revoke insert, update, delete on public.library_entries from anon, authenticated;

-- Which Biblioteca copy a list of yours was made from (Agregar).
alter table public.lists add column if not exists from_entry uuid references public.library_entries(id) on delete set null;

-- Whether you can see an entry: everyone's, or a friend's for friends.
create or replace function public.vosea_entry_visible(p_entry uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.library_entries e
    where e.id = p_entry and (
      e.publisher = auth.uid()
      or e.level = 'all'
      or (e.level = 'friends' and exists (
        select 1 from public.friendships f
        where f.status = 'accepted'
          and ((f.requester = auth.uid() and f.addressee = e.publisher)
            or (f.addressee = auth.uid() and f.requester = e.publisher))))));
$$;

-- The list's items as a copy: [{ item_type, data }], oldest first.
create or replace function public.vosea_list_snapshot(p_list uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('item_type', i.item_type, 'data', i.data) order by i.created_at, i.id), '[]'::jsonb)
  from public.list_items i where i.list_id = p_list;
$$;

-- Publish (or refresh) your list's copy, or take it out ('none').
-- { result }: published / updated / removed / not_owner / not_allowed (Todos
-- needs an app owner) / empty (no items).
create or replace function public.library_publish(p_list uuid, p_level text)
returns json language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  l public.lists;
  snap jsonb;
  e public.library_entries;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into l from public.lists where id = p_list;
  if not found or l.user_id <> me then return json_build_object('result', 'not_owner'); end if;
  if p_level = 'none' then
    delete from public.library_entries where source_list = p_list and publisher = me;
    return json_build_object('result', 'removed');
  end if;
  if p_level not in ('all', 'friends') then raise exception 'bad_level'; end if;
  if p_level = 'all' and not public.vosea_is_publisher() then return json_build_object('result', 'not_allowed'); end if;
  snap := public.vosea_list_snapshot(p_list);
  if jsonb_array_length(snap) = 0 then return json_build_object('result', 'empty'); end if;
  select * into e from public.library_entries where source_list = p_list;
  if found then
    update public.library_entries set name = l.name, level = p_level, items = snap, updated_at = now(),
      n_verbs = (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'verb'),
      n_words = (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'word'),
      n_phrases = (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'phrase')
      where id = e.id;
    return json_build_object('result', 'updated', 'entry', e.id);
  end if;
  insert into public.library_entries (publisher, source_list, name, level, items, n_verbs, n_words, n_phrases)
  values (me, p_list, l.name, p_level, snap,
    (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'verb'),
    (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'word'),
    (select count(*) from jsonb_array_elements(snap) x where x->>'item_type' = 'phrase'))
  returning * into e;
  return json_build_object('result', 'published', 'entry', e.id);
end $$;

-- The Biblioteca: everyone's copies, your friends' copies for friends, and
-- your own. added = you have a list made from it.
drop function if exists public.library_lists();
create function public.library_lists()
returns table (entry_id uuid, name text, owner_name text, source text,
               n_verbs int, n_words int, n_phrases int, mine boolean, added boolean, updated_at timestamptz)
language sql stable security definer set search_path = public as $$
  select e.id, e.name, public.vosea_display_name(e.publisher),
         case when e.level = 'all' then 'app' else 'friend' end,
         e.n_verbs, e.n_words, e.n_phrases, e.publisher = auth.uid(),
         exists (select 1 from public.lists l where l.user_id = auth.uid() and (l.from_entry = e.id or l.id = e.source_list)),
         e.updated_at
  from public.library_entries e
  where auth.uid() is not null and public.vosea_entry_visible(e.id)
  order by (e.level <> 'all'), lower(e.name);
$$;

-- Agregar: a list of your own with the copy's items. { result, list }:
-- added / already / not_found.
create or replace function public.library_add(p_entry uuid)
returns json language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  e public.library_entries;
  nl uuid;
  have uuid;
begin
  if me is null then raise exception 'sign_in_required'; end if;
  select * into e from public.library_entries where id = p_entry;
  if not found or not public.vosea_entry_visible(p_entry) then return json_build_object('result', 'not_found'); end if;
  select id into have from public.lists where user_id = me and (from_entry = e.id or id = e.source_list) limit 1;
  if have is not null then return json_build_object('result', 'already', 'list', have); end if;
  insert into public.lists (user_id, name, owner_label, from_entry)
  values (me, e.name, coalesce(public.vosea_display_name(me), ''), e.id)
  returning id into nl;
  insert into public.list_items (list_id, item_type, data, created_at)
  select nl, x->>'item_type', x->'data', now() + n * interval '1 microsecond'
  from jsonb_array_elements(e.items) with ordinality t(x, n);
  -- your own copy back after you removed your list: it's the source again,
  -- so Publicar refreshes this same copy
  if e.publisher = me and e.source_list is null then
    update public.library_entries set source_list = nl where id = e.id;
  end if;
  return json_build_object('result', 'added', 'list', nl);
end $$;

-- The publisher takes a copy out of the Biblioteca. Lists people made from
-- it stay theirs.
create or replace function public.library_remove(p_entry uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  delete from public.library_entries where id = p_entry and publisher = auth.uid();
  return found;
end $$;

revoke execute on function public.vosea_entry_visible(uuid) from public, anon;
revoke execute on function public.vosea_list_snapshot(uuid) from public, anon, authenticated;
revoke execute on function public.library_publish(uuid, text) from public, anon;
revoke execute on function public.library_lists() from public, anon;
revoke execute on function public.library_add(uuid) from public, anon;
revoke execute on function public.library_remove(uuid) from public, anon;
grant execute on function public.vosea_entry_visible(uuid) to authenticated;
grant execute on function public.library_publish(uuid, text) to authenticated;
grant execute on function public.library_lists() to authenticated;
grant execute on function public.library_add(uuid) to authenticated;
grant execute on function public.library_remove(uuid) to authenticated;

-- Lists published the old way become copies; the old flags are cleared.
insert into public.library_entries (publisher, source_list, name, level, items, n_verbs, n_words, n_phrases)
select l.user_id, l.id, l.name, case when l.app_wide then 'all' else 'friends' end, s.snap,
  (select count(*) from jsonb_array_elements(s.snap) x where x->>'item_type' = 'verb'),
  (select count(*) from jsonb_array_elements(s.snap) x where x->>'item_type' = 'word'),
  (select count(*) from jsonb_array_elements(s.snap) x where x->>'item_type' = 'phrase')
from public.lists l
cross join lateral (select public.vosea_list_snapshot(l.id) as snap) s
where (l.app_wide or l.friends_can_see)
  and jsonb_array_length(s.snap) > 0
  and not exists (select 1 from public.library_entries e where e.source_list = l.id);
update public.lists set app_wide = false, friends_can_see = false where app_wide or friends_can_see;
-- ===========================================================================
-- 2026-11-10 — one verb, with its reflexive use (build 226)
-- ===========================================================================
-- mason: "some verbs are being stored separately for their normal and
-- reflexive versions (for example ir and irse). as the dative and normal
-- verbs are being kept as a single verb … i wonder if reflexive verbs should
-- also be managed this way?" — "yes let's go ahead on those terms".
--
-- What this does:
--   1. adds verbs.reflexive_use, reflexive_definition, reflexive_example:
--      «ir» can have a reflexive use, «irse», with its own meaning and
--      example. Its forms aren't stored: the app builds them from the plain
--      ones (me voy, andate, váyase, vámonos, yéndose). Its cards are keyed
--      "<tense>|<person>|r" (and "gerundio|r") in known_forms, forms_en and
--      practice_log.form_key, like the dative verbs' "|p".
--   2. teaches the restore function the new columns (and not to bring back
--      an «irse» that is already ir's reflexive use);
--   3. merges every pair you already have, in every account: when an
--      account has both «X» and «Xse», X gets the reflexive use with Xse's
--      definition and example, Xse's notes (and its preposition) are added
--      to X's notes, its Sabido marks and its practice history move to X's
--      "|r" keys, and the Xse row is deleted. A verb that only exists with
--      -se (quejarse) is left alone: there's no plain verb to merge it into.
-- Lists aren't changed: an «irse» in a list shows as your «ir» (its
-- reflexive use) once ir has one.
-- Run it BEFORE deploying build 226. Safe to run twice (the second run
-- finds no pairs).
-- ===========================================================================

alter table public.verbs add column if not exists reflexive_use boolean not null default false;
alter table public.verbs add column if not exists reflexive_definition text not null default '';
alter table public.verbs add column if not exists reflexive_example text not null default '';

create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
  padd int := 0; radd int := 0; gadd int := 0;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    -- (2026-11-10) an «irse» from an older backup is already ir's reflexive use
    if n = 0 and vosea_norm(rv.infinitive) ~ '(ar|er|ir)se$' and exists (select 1 from public.verbs x where x.user_id = uid
        and x.reflexive_use and vosea_norm(x.infinitive) || 'se' = vosea_norm(rv.infinitive)) then
      kept := kept + 1;
    elsif n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, personal_definition, personal_example, reflexive_use, reflexive_definition, reflexive_example, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.personal_definition, ''), coalesce(rv.personal_example, ''),
              coalesce(rv.reflexive_use, false), coalesce(rv.reflexive_definition, ''), coalesce(rv.reflexive_example, ''), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), personal_definition = coalesce(rv.personal_definition, ''),
        personal_example = coalesce(rv.personal_example, ''),
        reflexive_use = coalesce(rv.reflexive_use, false), reflexive_definition = coalesce(rv.reflexive_definition, ''),
        reflexive_example = coalesce(rv.reflexive_example, ''),
        known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, register, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.register, 'neutro'), coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), register = coalesce(rw.register, 'neutro'), notes = coalesce(rw.notes, ''),
        example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  -- progress (2026-10-10): history only ever grows, so it's merged by id
  -- whatever p_prefer says: rows the app already has are left alone, the
  -- rest come back. Older backups (version 1) have none of this.
  insert into public.practice_log
    select (jsonb_populate_record(null::public.practice_log, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'practice', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics padd = row_count;
  insert into public.rewards
    select (jsonb_populate_record(null::public.rewards, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'rewards', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics radd = row_count;
  insert into public.game_records
    select (jsonb_populate_record(null::public.game_records, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'records', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics gadd = row_count;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd,
                            'practice_added', padd, 'rewards_added', radd, 'records_added', gadd);
end;
$$;

-- the pairs
do $$
declare
  pr record;
  kf jsonb;
  k text; tn text; pn text; ik text;
  extra text;
  nv int := 0; np int := 0; c int;
  imp_keys constant text[][] := array[array['vos','vos'], array['usted','el'], array['nosotros','nosotros'], array['ustedes','ellos']];
begin
  for pr in
    select x.id as xid, x.user_id as uid, x.infinitive as xinf, x.notes as xnotes, x.preposicion as xprep,
           x.reflexive_use as had, x.reflexive_definition as xrdef, x.reflexive_example as xrex,
           s.id as sid, s.infinitive as sinf, s.definition as sdef, s.example as sex, s.notes as snotes,
           s.preposicion as sprep, s.known as sknown, coalesce(s.known_forms, '{}') as skf, coalesce(s.forms, '{}') as sforms
    from public.verbs x
    join public.verbs s on s.user_id = x.user_id and s.id <> x.id
      and vosea_norm(s.infinitive) = vosea_norm(x.infinitive) || 'se'
    where not coalesce(x.reflexive, false)
      and vosea_norm(x.infinitive) ~ '(ar|er|ir)$'
  loop
    -- Sabido: Xse's marks on X's "|r" keys (the participle is shared)
    kf := '{}';
    for k in select key from jsonb_each(pr.skf) where value = 'true'::jsonb loop
      if k <> 'participio' then kf := kf || jsonb_build_object(k || '|r', true); end if;
    end loop;
    -- Xse marked Sabido as a whole: every one of its forms
    if pr.sknown then
      foreach tn in array array['presente','preterito','imperfecto','futuro','condicional','subjPresente','subjPasado'] loop
        foreach pn in array array['yo','vos','el','nosotros','ellos'] loop
          if coalesce(pr.sforms->tn->>pn, '') <> '' then kf := kf || jsonb_build_object(tn || '|' || pn || '|r', true); end if;
        end loop;
      end loop;
      for c in 1..4 loop
        if coalesce(pr.sforms->'imperativo'->>imp_keys[c][1], '') <> '' then
          kf := kf || jsonb_build_object('imperativo|' || imp_keys[c][2] || '|r', true);
        end if;
      end loop;
      if coalesce(pr.sforms->>'gerundio', '') <> '' then kf := kf || jsonb_build_object('gerundio|r', true); end if;
    end if;

    -- Xse's notes and preposition go into X's notes: "irse: …", "acordarse de"
    extra := '';
    if coalesce(pr.snotes, '') <> '' or (coalesce(pr.sprep, '') <> '' and pr.sprep is distinct from pr.xprep) then
      extra := pr.sinf
        || case when coalesce(pr.sprep, '') <> '' and pr.sprep is distinct from pr.xprep then ' ' || pr.sprep else '' end
        || case when coalesce(pr.snotes, '') <> '' then ': ' || pr.snotes else '' end;
      if position(extra in coalesce(pr.xnotes, '')) > 0 then extra := ''; end if;
    end if;

    update public.verbs set
      reflexive_use = true,
      reflexive_definition = case when pr.had and coalesce(pr.xrdef, '') <> '' then pr.xrdef else coalesce(pr.sdef, '') end,
      reflexive_example = case when pr.had and coalesce(pr.xrex, '') <> '' then pr.xrex else coalesce(pr.sex, '') end,
      known_forms = coalesce(known_forms, '{}') || kf,
      notes = case when extra = '' then notes
                   when coalesce(notes, '') = '' then extra
                   else notes || ' · ' || extra end
    where id = pr.xid;

    -- practice history: «irse» presente|yo → «ir» presente|yo|r
    ik := vosea_norm(pr.xinf);
    update public.practice_log set
      item_key = ik,
      form_key = case when form_key is null or form_key = 'participio' then form_key else form_key || '|r' end
    where user_id = pr.uid and item_kind = 'verb' and item_key = vosea_norm(pr.sinf);
    get diagnostics c = row_count;
    np := np + c;

    delete from public.verbs where id = pr.sid;
    nv := nv + 1;
    raise notice 'merged % into %', pr.sinf, pr.xinf;
  end loop;
  raise notice 'reflexive merge: % pair(s), % practice row(s) moved', nv, np;
end $$;
-- ===========================================================================
-- 2026-11-10 — reflexive uses for the verbs you already have (build 227)
-- ===========================================================================
-- mason: "There are still many verbs that have a normal dative and
-- reflexive form that don't show all three. For example tocar."
-- The first file (pending_2026-11-10_reflexive.sql) only merged pairs an
-- account already had (ir + irse). Verbs you only had as the plain verb got
-- no reflexive use, and the lookup only fills a verb when it's looked up.
-- This gives the reflexive use to 90 everyday verbs (list reviewed by mason:
-- `reflexivos-2026-11-10.csv` in the data folder):
--   1. your own verbs, in every account, that don't have one yet (one you
--      wrote yourself is never replaced; -se-only verbs are left alone);
--   2. the verbs in lists (list_items), so a list shows it too, and a list
--      that has both «lavar» and «lavarse» keeps one «lavar» with the use;
--   3. the copies in the Biblioteca (library_entries), the same way.
-- Nothing moves in practice_log or Sabido: these uses are new.
-- Run AFTER pending_2026-11-10_reflexive.sql. Safe to run twice.
-- ===========================================================================

begin;
create temporary table refl_uses (inf text primary key, rdef text, rex text) on commit drop;
insert into refl_uses (inf, rdef, rex) values
  ('abotonar', 'to button up', 'Abotonate la campera, que hace frío.'),
  ('abrir', 'to open (by itself); to open up (to someone)', 'La puerta se abrió sola.'),
  ('acercar', 'to come closer', 'Acercate, que no te escucho.'),
  ('acostar', 'to go to bed; to lie down', 'Anoche me acosté tarde.'),
  ('afeitar', 'to shave', 'Me afeito todas las mañanas.'),
  ('alejar', 'to move away', 'No te alejes mucho de la orilla.'),
  ('animar', 'to dare; to feel up to', '¿Te animás a probar el mate?'),
  ('apurar', 'to hurry up', 'Apurate, que perdemos el colectivo.'),
  ('aprovechar', 'to take advantage (of someone)', 'No dejes que se aprovechen de vos.'),
  ('arreglar', 'to get ready; to manage', 'Me arreglo y salimos.'),
  ('asegurar', 'to make sure', 'Asegurate de cerrar la puerta.'),
  ('aburrir', 'to get bored', 'Me aburro en las reuniones largas.'),
  ('bajar', 'to get off (a bus, a train)', 'Me bajo en la próxima parada.'),
  ('bañar', 'to take a bath', 'Los domingos me baño a la noche.'),
  ('caer', 'to fall (down)', 'Me caí en la vereda.'),
  ('cambiar', 'to change (clothes)', 'Me cambio y vamos.'),
  ('cansar', 'to get tired', 'Me canso rápido cuando subo escaleras.'),
  ('casar', 'to get married', 'Se casaron el año pasado.'),
  ('cerrar', 'to close (by itself)', 'La ventana se cerró con el viento.'),
  ('comer', 'to eat up', 'Se comió toda la pizza.'),
  ('conocer', 'to meet (for the first time); to know each other', '¿Dónde se conocieron?'),
  ('cortar', 'to cut oneself; to go out (the power)', 'Se cortó la luz en todo el barrio.'),
  ('creer', 'to think one is (something)', 'Se cree el más inteligente.'),
  ('cuidar', 'to take care of oneself', 'Cuidate mucho, ¿eh?'),
  ('dar', 'to realize (darse cuenta)', 'Me di cuenta tarde.'),
  ('decidir', 'to make up one''s mind', 'Decidite, que se hace tarde.'),
  ('dedicar', 'to do for a living', '¿A qué te dedicás?'),
  ('despertar', 'to wake up', 'Me despierto a las siete.'),
  ('detener', 'to stop', 'El colectivo se detuvo en la esquina.'),
  ('dirigir', 'to head (toward); to speak (to someone)', 'Nos dirigimos al centro.'),
  ('divertir', 'to have fun', 'Nos divertimos mucho en el asado.'),
  ('dormir', 'to fall asleep', 'Me dormí en el colectivo.'),
  ('duchar', 'to take a shower', 'Me ducho antes de desayunar.'),
  ('encontrar', 'to meet up; to be (somewhere)', 'Nos encontramos en la plaza a las seis.'),
  ('enfermar', 'to get sick', 'Me enfermé el fin de semana.'),
  ('enojar', 'to get angry', 'No te enojes, era un chiste.'),
  ('enterar', 'to find out', 'Me enteré ayer de la noticia.'),
  ('entender', 'to get along; to understand each other', 'Nos entendemos muy bien.'),
  ('equivocar', 'to make a mistake; to be wrong', 'Perdón, me equivoqué de número.'),
  ('escapar', 'to escape; to sneak out', 'El perro se escapó otra vez.'),
  ('estirar', 'to stretch', 'Me estiro antes de correr.'),
  ('fijar', 'to check; to notice', 'Fijate si queda leche en la heladera.'),
  ('hacer', 'to become; to pretend to be', 'Se hizo el dormido.'),
  ('imaginar', 'to imagine', 'Me imagino que vas a venir.'),
  ('ir', 'to leave', 'Me voy a las ocho.'),
  ('juntar', 'to get together', 'Nos juntamos el sábado en casa.'),
  ('lastimar', 'to hurt oneself', 'Me lastimé la mano jugando al fútbol.'),
  ('lavar', 'to wash (oneself)', 'Lavate las manos antes de comer.'),
  ('levantar', 'to get up', 'Me levanto temprano para ir al laburo.'),
  ('llamar', 'to be called (one''s name)', 'Me llamo Ana, ¿y vos?'),
  ('llevar', 'to take (with you); to get along', 'Me llevo bien con mis vecinos.'),
  ('mejorar', 'to get better', '¡Que te mejores pronto!'),
  ('meter', 'to get into; to meddle', 'No te metas en lo que no te importa.'),
  ('mirar', 'to look at oneself', 'Se miró en el espejo antes de salir.'),
  ('mojar', 'to get wet', 'Me mojé toda la ropa con la lluvia.'),
  ('morir', 'to die; to be dying (to)', 'Me muero de hambre.'),
  ('mover', 'to move (oneself)', 'No te muevas, que te saco una foto.'),
  ('mudar', 'to move (to a new home)', 'Nos mudamos a Palermo en marzo.'),
  ('negar', 'to refuse', 'Se negó a pagar la cuenta.'),
  ('ocupar', 'to take care of (something)', 'Yo me ocupo de las compras.'),
  ('olvidar', 'to forget', 'Me olvidé de comprar pan.'),
  ('parecer', 'to look like (someone)', 'Te parecés mucho a tu mamá.'),
  ('pasar', 'to go too far; to overdo it', 'Te pasaste con la sal.'),
  ('peinar', 'to comb one''s hair', 'Me peino y salgo.'),
  ('perder', 'to get lost; to miss (something)', 'Me perdí en el subte.'),
  ('poner', 'to put on (clothes); to become', 'Ponete el buzo, que hace frío.'),
  ('preocupar', 'to worry', 'No te preocupes, yo te aviso.'),
  ('preparar', 'to get ready', 'Me preparo para el examen.'),
  ('presentar', 'to introduce oneself; to show up', 'Me presento: soy Lucas.'),
  ('probar', 'to try on', '¿Me puedo probar esta remera?'),
  ('quedar', 'to stay', 'Me quedo en casa esta noche.'),
  ('quemar', 'to burn oneself', 'Me quemé con la pava.'),
  ('quitar', 'to take off (clothes)', 'Quitate los zapatos antes de entrar.'),
  ('reír', 'to laugh', 'Nos reímos mucho con esa película.'),
  ('reunir', 'to meet (get together)', 'Nos reunimos los martes.'),
  ('romper', 'to break', 'Se rompió el celular.'),
  ('sacar', 'to take off (clothes); to get (a grade, a photo)', 'Me saqué un ocho en el examen.'),
  ('secar', 'to dry off', 'Secate bien antes de salir.'),
  ('sentar', 'to sit down', 'Sentate, por favor.'),
  ('sentir', 'to feel', 'Hoy me siento mucho mejor.'),
  ('separar', 'to separate; to split up', 'Se separaron hace dos años.'),
  ('servir', 'to help yourself (to food or drink)', 'Servite lo que quieras.'),
  ('subir', 'to get on (a bus, a train)', 'Subite al colectivo, que arranca.'),
  ('tirar', 'to lie down; to jump', 'Me tiro un rato en el sillón.'),
  ('tocar', 'to touch (oneself)', 'No te toques la cara.'),
  ('tomar', 'to take (a bus); to have (a drink)', 'Me tomo el 152 hasta el centro.'),
  ('tratar', 'to be about (tratarse de)', '¿De qué se trata la película?'),
  ('vestir', 'to get dressed', 'Me visto y salimos.'),
  ('ver', 'to look (a certain way); to see each other', 'Te ves muy bien hoy.'),
  ('volver', 'to go back (home); to become', 'Me vuelvo a casa en taxi.');

-- 1. your own verbs
update public.verbs v set reflexive_use = true, reflexive_definition = u.rdef, reflexive_example = u.rex
from refl_uses u
where vosea_norm(v.infinitive) = vosea_norm(u.inf)
  and not coalesce(v.reflexive, false) and not coalesce(v.reflexive_use, false);

-- an items array (list snapshot): «Xse» next to «X» folds into X; then the uses
create or replace function pg_temp.refl_items(items jsonb) returns jsonb language plpgsql as $f$
declare
  out jsonb := '[]'; it jsonb; d jsonb; k text; b jsonb; u record; keys jsonb := '{}';
begin
  if items is null or jsonb_typeof(items) <> 'array' then return items; end if;
  for it in select x from jsonb_array_elements(items) x loop
    if it->>'item_type' = 'verb' then keys := keys || jsonb_build_object(vosea_norm(it->'data'->>'infinitive'), true); end if;
  end loop;
  for it in select x from jsonb_array_elements(items) x loop
    if it->>'item_type' = 'verb' then
      d := it->'data'; k := vosea_norm(d->>'infinitive');
      -- «lavarse» next to «lavar»: dropped here, its meaning goes to lavar below
      if k ~ '(ar|er|ir)se$' and keys ? left(k, -2) then continue; end if;
      if not coalesce((d->>'reflexive')::boolean, false) and not coalesce((d->>'reflexive_use')::boolean, false) then
        select x->'data' into b from jsonb_array_elements(items) x
          where x->>'item_type' = 'verb' and vosea_norm(x->'data'->>'infinitive') = k || 'se' limit 1;
        if b is not null then
          d := d || jsonb_build_object('reflexive_use', true, 'reflexive_definition', coalesce(b->>'definition', ''), 'reflexive_example', coalesce(b->>'example', ''));
        else
          select * into u from refl_uses where vosea_norm(inf) = k;
          if found then d := d || jsonb_build_object('reflexive_use', true, 'reflexive_definition', u.rdef, 'reflexive_example', u.rex); end if;
        end if;
        it := jsonb_set(it, '{data}', d);
      end if;
    end if;
    out := out || jsonb_build_array(it);
  end loop;
  return out;
end $f$;

-- 2. lists: each list's items, rewritten together
do $d$
declare l record; snap jsonb; newsnap jsonb; it record; n int := 0;
begin
  for l in select distinct list_id from public.list_items where item_type = 'verb' loop
    select jsonb_agg(jsonb_build_object('id', i.id, 'item_type', i.item_type, 'data', i.data) order by i.created_at, i.id)
      into snap from public.list_items i where i.list_id = l.list_id;
    newsnap := pg_temp.refl_items(snap);
    if newsnap is distinct from snap then
      delete from public.list_items i where i.list_id = l.list_id and i.item_type = 'verb'
        and not exists (select 1 from jsonb_array_elements(newsnap) x where (x->>'id')::uuid = i.id);
      for it in select x from jsonb_array_elements(newsnap) x loop
        update public.list_items i set data = it.x->'data' where i.id = (it.x->>'id')::uuid and i.data is distinct from it.x->'data';
      end loop;
      n := n + 1;
    end if;
  end loop;
  raise notice 'lists updated: %', n;
end $d$;

-- 3. the Biblioteca's copies
update public.library_entries e set items = pg_temp.refl_items(e.items),
  n_verbs = (select count(*) from jsonb_array_elements(pg_temp.refl_items(e.items)) x where x->>'item_type' = 'verb')
where pg_temp.refl_items(e.items) is distinct from e.items;

commit;
-- ===========================================================================
-- 2026-11-10 — which use a verb opens on (build 228)
-- ===========================================================================
-- mason: "the toggle order should probably be standard/reflexive/dative
-- since that roughly corresponds to their relative frequency. also, it would
-- be good if the tab that corresponds to that verbs typical form
-- standard/reflexive/dative, was that first tab toggled when the card is
-- opened".
--   1. verbs.main_use: '' (not set: a dative verb opens on Dativo, any other
--      on Estándar, as before), 'estandar', 'reflexivo' or 'dativo'. Set in
--      the verb's form («Uso más común»), by the lookup, or below.
--   2. the restore function keeps it;
--   3. the everyday verbs whose most common use isn't the default get it,
--      in every account and in lists (only where it isn't set yet).
-- Run after the two other 2026-11-10 files. Safe to run twice.
-- ===========================================================================

alter table public.verbs add column if not exists main_use text not null default '';
alter table public.verbs drop constraint if exists verbs_main_use_check;
alter table public.verbs add constraint verbs_main_use_check check (main_use in ('', 'estandar', 'reflexivo', 'dativo'));

create or replace function public.vosea_restore_content(p_prefer text)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b record;
  r jsonb; it jsonb;
  rv public.verbs; rw public.words; rp public.phrases;
  ins int := 0; ovw int := 0; kept int := 0;
  lnew int := 0; lmerged int := 0; iadd int := 0;
  lid uuid; tok text; ikey text; n int;
  padd int := 0; radd int := 0; gadd int := 0;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if p_prefer is null or p_prefer not in ('backup', 'active') then raise exception 'bad_prefer'; end if;
  select * into b from public.content_backups where user_id = uid;
  if not found then raise exception 'no_backup'; end if;

  for r in select * from jsonb_array_elements(b.data->'verbs') loop
    rv := jsonb_populate_record(null::public.verbs, r);
    select count(*) into n from public.verbs x where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
    -- (2026-11-10) an «irse» from an older backup is already ir's reflexive use
    if n = 0 and vosea_norm(rv.infinitive) ~ '(ar|er|ir)se$' and exists (select 1 from public.verbs x where x.user_id = uid
        and x.reflexive_use and vosea_norm(x.infinitive) || 'se' = vosea_norm(rv.infinitive)) then
      kept := kept + 1;
    elsif n = 0 then
      insert into public.verbs (user_id, infinitive, definition, notes, example, type, irregularity, pattern, reflexive, transitivity,
                                preposicion, auxiliar, gustar_like, also_personal_use, personal_definition, personal_example, reflexive_use, reflexive_definition, reflexive_example, main_use, known, known_forms, forms_en, forms_en_sig, forms)
      values (uid, rv.infinitive, coalesce(rv.definition, ''), coalesce(rv.notes, ''), coalesce(rv.example, ''), coalesce(rv.type, '-ar'),
              coalesce(rv.irregularity, 'regular'), coalesce(rv.pattern, ''), coalesce(rv.reflexive, false),
              coalesce(rv.transitivity, 'transitivo'), coalesce(rv.preposicion, ''), coalesce(rv.auxiliar, false),
              coalesce(rv.gustar_like, false), coalesce(rv.also_personal_use, false), coalesce(rv.personal_definition, ''), coalesce(rv.personal_example, ''),
              coalesce(rv.reflexive_use, false), coalesce(rv.reflexive_definition, ''), coalesce(rv.reflexive_example, ''), coalesce(rv.main_use, ''), coalesce(rv.known, false),
              coalesce(rv.known_forms, '{}'), coalesce(rv.forms_en, '{}'), coalesce(rv.forms_en_sig, ''), coalesce(rv.forms, '{}'));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.verbs x set definition = coalesce(rv.definition, ''), notes = coalesce(rv.notes, ''),
        example = coalesce(rv.example, ''), type = coalesce(rv.type, '-ar'),
        irregularity = coalesce(rv.irregularity, 'regular'),
        pattern = coalesce(rv.pattern, ''), reflexive = coalesce(rv.reflexive, false),
        transitivity = coalesce(rv.transitivity, 'transitivo'), preposicion = coalesce(rv.preposicion, ''),
        auxiliar = coalesce(rv.auxiliar, false), gustar_like = coalesce(rv.gustar_like, false),
        also_personal_use = coalesce(rv.also_personal_use, false), personal_definition = coalesce(rv.personal_definition, ''),
        personal_example = coalesce(rv.personal_example, ''),
        reflexive_use = coalesce(rv.reflexive_use, false), reflexive_definition = coalesce(rv.reflexive_definition, ''),
        reflexive_example = coalesce(rv.reflexive_example, ''), main_use = coalesce(rv.main_use, ''),
        known = coalesce(rv.known, false),
        known_forms = coalesce(rv.known_forms, '{}'), forms_en = coalesce(rv.forms_en, '{}'),
        forms_en_sig = coalesce(rv.forms_en_sig, ''), forms = coalesce(rv.forms, '{}')
      where x.user_id = uid and vosea_norm(x.infinitive) = vosea_norm(rv.infinitive);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'words') loop
    rw := jsonb_populate_record(null::public.words, r);
    select count(*) into n from public.words x where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
    if n = 0 then
      insert into public.words (user_id, word, definition, part_of_speech, gender, register, notes, example, known)
      values (uid, rw.word, coalesce(rw.definition, ''), coalesce(rw.part_of_speech, 'sustantivo'), coalesce(rw.gender, ''),
              coalesce(rw.register, 'neutro'), coalesce(rw.notes, ''), coalesce(rw.example, ''), coalesce(rw.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.words x set definition = coalesce(rw.definition, ''), part_of_speech = coalesce(rw.part_of_speech, 'sustantivo'),
        gender = coalesce(rw.gender, ''), register = coalesce(rw.register, 'neutro'), notes = coalesce(rw.notes, ''),
        example = coalesce(rw.example, ''), known = coalesce(rw.known, false)
      where x.user_id = uid and vosea_norm(x.word) = vosea_norm(rw.word);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'phrases') loop
    rp := jsonb_populate_record(null::public.phrases, r);
    select count(*) into n from public.phrases x where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
    if n = 0 then
      insert into public.phrases (user_id, phrase, definition, function, register, idiomatic, literal, notes, example, known)
      values (uid, rp.phrase, coalesce(rp.definition, ''), coalesce(rp.function, 'otro'), coalesce(rp.register, 'neutro'),
              coalesce(rp.idiomatic, false), coalesce(rp.literal, ''), coalesce(rp.notes, ''), coalesce(rp.example, ''), coalesce(rp.known, false));
      ins := ins + 1;
    elsif p_prefer = 'backup' then
      update public.phrases x set definition = coalesce(rp.definition, ''), function = coalesce(rp.function, 'otro'),
        register = coalesce(rp.register, 'neutro'), idiomatic = coalesce(rp.idiomatic, false), literal = coalesce(rp.literal, ''),
        notes = coalesce(rp.notes, ''), example = coalesce(rp.example, ''), known = coalesce(rp.known, false)
      where x.user_id = uid and vosea_norm(x.phrase) = vosea_norm(rp.phrase);
      ovw := ovw + 1;
    else
      kept := kept + 1;
    end if;
  end loop;

  for r in select * from jsonb_array_elements(b.data->'lists') loop
    select x.id into lid from public.lists x where x.user_id = uid and vosea_norm(x.name) = vosea_norm(r->>'name') order by x.created_at limit 1;
    if lid is null then
      tok := r->>'share_token';
      if tok is null or exists (select 1 from public.lists x where x.share_token = tok) then
        insert into public.lists (user_id, name, owner_label, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      else
        insert into public.lists (user_id, name, owner_label, share_token, share_enabled)
        values (uid, r->>'name', coalesce(r->>'owner_label', ''), tok, coalesce((r->>'share_enabled')::boolean, true)) returning id into lid;
      end if;
      lnew := lnew + 1;
    else
      lmerged := lmerged + 1;
    end if;
    for it in select * from jsonb_array_elements(coalesce(r->'items', '[]')) loop
      ikey := vosea_norm(coalesce(it->'data'->>'infinitive', it->'data'->>'word', it->'data'->>'phrase'));
      if exists (select 1 from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
                 and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey) then
        if p_prefer = 'backup' then
          delete from public.list_items i where i.list_id = lid and i.item_type = it->>'item_type'
            and vosea_norm(coalesce(i.data->>'infinitive', i.data->>'word', i.data->>'phrase')) = ikey;
          insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        end if;
      else
        insert into public.list_items (list_id, item_type, data) values (lid, it->>'item_type', it->'data');
        iadd := iadd + 1;
      end if;
    end loop;
    lid := null;
  end loop;

  -- progress (2026-10-10): history only ever grows, so it's merged by id
  -- whatever p_prefer says: rows the app already has are left alone, the
  -- rest come back. Older backups (version 1) have none of this.
  insert into public.practice_log
    select (jsonb_populate_record(null::public.practice_log, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'practice', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics padd = row_count;
  insert into public.rewards
    select (jsonb_populate_record(null::public.rewards, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'rewards', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics radd = row_count;
  insert into public.game_records
    select (jsonb_populate_record(null::public.game_records, e.j || jsonb_build_object('user_id', uid))).*
    from jsonb_array_elements(coalesce(b.data->'records', '[]')) as e(j)
  on conflict do nothing;
  get diagnostics gadd = row_count;

  return jsonb_build_object('inserted', ins, 'overwritten', ovw, 'kept', kept,
                            'lists_created', lnew, 'lists_merged', lmerged, 'list_items_added', iadd,
                            'practice_added', padd, 'rewards_added', radd, 'records_added', gadd);
end;
$$;

begin;
create temporary table main_uses (inf text primary key, mu text) on commit drop;
insert into main_uses (inf, mu) values
  ('llamar', 'reflexivo'),
  ('sentar', 'reflexivo'),
  ('acostar', 'reflexivo'),
  ('levantar', 'reflexivo'),
  ('despertar', 'reflexivo'),
  ('afeitar', 'reflexivo'),
  ('duchar', 'reflexivo'),
  ('bañar', 'reflexivo'),
  ('peinar', 'reflexivo'),
  ('vestir', 'reflexivo'),
  ('mudar', 'reflexivo'),
  ('casar', 'reflexivo'),
  ('enojar', 'reflexivo'),
  ('enterar', 'reflexivo'),
  ('equivocar', 'reflexivo'),
  ('apurar', 'reflexivo'),
  ('fijar', 'reflexivo'),
  ('dedicar', 'reflexivo'),
  ('divertir', 'reflexivo'),
  ('animar', 'reflexivo'),
  ('juntar', 'reflexivo'),
  ('reunir', 'reflexivo'),
  ('cansar', 'reflexivo'),
  ('enfermar', 'reflexivo'),
  ('quedar', 'reflexivo'),
  ('caer', 'reflexivo'),
  ('preocupar', 'reflexivo'),
  ('pasar', 'estandar'),
  ('tocar', 'estandar'),
  ('costar', 'estandar');

-- your verbs (only one that has that use, and only when not set)
update public.verbs v set main_use = m.mu
from main_uses m
where vosea_norm(v.infinitive) = vosea_norm(m.inf) and coalesce(v.main_use, '') = ''
  and (m.mu = 'estandar' or (m.mu = 'reflexivo' and v.reflexive_use) or (m.mu = 'dativo' and v.gustar_like));

-- verbs in lists
update public.list_items i set data = i.data || jsonb_build_object('main_use', m.mu)
from main_uses m
where i.item_type = 'verb' and vosea_norm(i.data->>'infinitive') = vosea_norm(m.inf) and coalesce(i.data->>'main_use', '') = ''
  and (m.mu = 'estandar' or (m.mu = 'reflexivo' and coalesce((i.data->>'reflexive_use')::boolean, false))
       or (m.mu = 'dativo' and coalesce((i.data->>'gustar_like')::boolean, false)));
commit;

-- ===========================================================================
-- 2026-12-12 — Frases in the premium voices (commit 225)
-- ===========================================================================
-- mason: "let's build both. i'll do the phrases now and then start through
-- the temas". Each person's phrases are different, so a finished «Frases»
-- unit also keeps the texts it made; the app looks a card's text up there.
-- Only the tts Edge Function writes it (service key). Safe to run twice.
-- ===========================================================================

alter table public.voice_units add column if not exists texts jsonb;

-- ===========================================================================
-- 2026-12-16 — an example sentence for every verb form (commit 231)
-- ===========================================================================
-- mason: "generate examples for every verb that my wife or I get in a
-- practice deck … only do them in stages … All tenses." One row per verb
-- form: the sentence (and its English) the verb-examples Edge Function
-- wrote for it, shared by every account like verb_gloss_canon. Everyone
-- signed in can read it; only the function (service role) writes it.
-- Safe to run twice.
-- ===========================================================================

create table if not exists public.verb_examples (
  infinitive_key text not null check (char_length(infinitive_key) <= 80),
  form_key text not null check (char_length(form_key) <= 40),
  form_es text not null default '' check (char_length(form_es) <= 80),
  es text not null check (char_length(es) <= 200),
  en text not null default '' check (char_length(en) <= 200),
  model text not null default '',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (infinitive_key, form_key)
);
alter table public.verb_examples enable row level security;
drop policy if exists "read all" on public.verb_examples;
create policy "read all" on public.verb_examples for select to authenticated using (true);
revoke all on public.verb_examples from anon;
grant select on public.verb_examples to authenticated;
