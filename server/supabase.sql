-- Cuentas de jugadores de Advance EX TCG en Supabase.
--
-- Cómo usarlo: en el proyecto de Supabase, SQL Editor → New query → pegar este archivo
-- entero → Run. Se puede volver a correr: no borra datos, solo crea lo que falta y
-- actualiza las funciones.
--
-- Qué hay:
--   profiles      el nombre de cada jugador (único, sin importar mayúsculas)
--   saves         lo que se guarda en la nube: mazos, campaña y opciones (un JSON por cosa)
--   stats         victorias, derrotas y empates
--   banned_words  las palabras que no puede contener un nombre (se edita desde Table Editor)
--
-- Cómo entra un jugador: el juego crea la cuenta con nombre + contraseña. Supabase pide un
-- correo, así que el juego usa uno armado con el nombre sobre la casilla del juego
-- ("advanceextcg+ash_92@gmail.com": Supabase rechaza dominios sin correo de verdad) y no se le
-- manda nada; por eso hay que apagar "Confirm email" en
-- Authentication → Providers → Email. El nombre de verdad va en los datos del usuario.
--
-- Seguridad (Row Level Security): cada jugador solo puede leer y escribir sus propios
-- guardados; los nombres y las estadísticas se pueden leer (para una tabla de posiciones),
-- pero nadie puede cambiar su nombre ni el de otro.
-- Ojo: por ahora las victorias y derrotas las informa el juego, así que se podrían falsear.
-- Para el ladder hará falta que las valide un servidor.


-- ===========================================================================
-- Palabras prohibidas en los nombres
-- ===========================================================================
create table if not exists public.banned_words (
  word text primary key,
  -- 'any': prohibida en cualquier parte del nombre; 'edge': solo si el nombre empieza con
  -- ella (para palabras cortas que aparecen dentro de otras inocentes, como "pedo" en
  -- "torpedo" o "cono" en "conocer")
  mode text not null default 'any' check (mode in ('any', 'edge')),
  note text
);
alter table public.banned_words add column if not exists mode text not null default 'any';

-- Lista inicial (español e inglés). Se compara contra el nombre "normalizado" (ver abajo), así
-- que alcanza con escribir cada palabra una vez, en minúsculas y sin números.
insert into public.banned_words (word, note) values -- (las de mode 'edge' van más abajo)
  -- reservados (que nadie se haga pasar por el juego o por moderadores)
  ('admin', 'reservado'), ('moderador', 'reservado'), ('moderator', 'reservado'),
  ('staff', 'reservado'), ('oficial', 'reservado'), ('official', 'reservado'),
  ('soporte', 'reservado'), ('support', 'reservado'), ('sistema', 'reservado'),
  ('system', 'reservado'), ('nintendo', 'reservado'), ('gamefreak', 'reservado'),
  ('creatures', 'reservado'), ('pokemoncompany', 'reservado'),
  -- insultos y groserías en español
  ('pendejo', null), ('pendeja', null), ('boludo', null),
  ('boluda', null), ('pelotudo', null), ('pelotuda', null),
  ('chota', null), ('verga', null), ('poronga', null),
  ('mierda', null), ('carajo', null), ('cojud', null), ('huevon', null), ('weon', null),
  ('gilipollas', null), ('cabron', null), ('cabrona', null), ('joder', null), ('coño', null),
   ('maricon', null), ('marica', null), ('putita', null),
  ('zorra', null), ('perra', null), ('hdp', null), ('hijodeputa', null), ('ctm', null),
  ('conchatumadre', null), ('chinga', null), ('pinche', null), ('mamaguevo', null),
  ('mogolico', null), ('retrasado', null), ('subnormal', null), ('nazi', null), ('hitler', null),
  ('violar', null), ('violador', null), ('pedofilo', null),
  -- insultos y groserías en inglés
  ('fuck', null), ('shit', null), ('bitch', null), ('cunt', null), 
   ('pussy', null), ('asshole', null), ('bastard', null), ('whore', null),
  ('slut', null), ('fag', null), ('nigg', null), ('nigga', null), ('retard', null),
  ('rape', null), ('rapist', null), ('porn', null),
  ('penis', null), ('vagina', null), ('killyourself', null),
  ('kkk', null)
on conflict (word) do nothing;

insert into public.banned_words (word, mode, note) values
  ('puta', 'edge', null), ('puto', 'edge', null), ('culo', 'edge', null), ('concha', 'edge', null),
  ('trolo', 'edge', null), ('forro', 'edge', null),
  ('pedo', 'edge', null), ('cp', 'edge', null),
  ('dick', 'edge', null), ('cock', 'edge', null)
on conflict (word) do nothing;


-- Normaliza un nombre para compararlo: minúsculas, sin "_", números y símbolos que se usan
-- como letras ("4" por "a", "0" por "o", "$" por "s"...) y sin letras repetidas
-- ("puuutttaaa" -> "puta").
create or replace function public.normalize_name(t text)
returns text language sql immutable as $$
  select regexp_replace(
           translate(lower(coalesce(t, '')), '0134578@$!|_', 'oieastbasii'),   -- ("_" se borra)
           '(.)\1+', '\1', 'g')
$$;


-- ¿Sirve este nombre? Devuelve null si sirve, o el motivo si no:
--   'length' (3 a 12 caracteres), 'chars' (solo letras, números y _), 'banned', 'taken'.
create or replace function public.username_problem(name text)
returns text language plpgsql stable security definer set search_path = public as $$
declare
  n text := public.normalize_name(name);
begin
  if name is null or char_length(name) < 3 or char_length(name) > 12 then
    return 'length';
  end if;
  if name !~ '^[A-Za-z0-9_]+$' then
    return 'chars';
  end if;
  if exists (select 1 from public.banned_words b, lateral (select public.normalize_name(b.word) as w) x
             -- (la versión normalizada de la palabra solo se usa si le quedan 4 letras o más:
             --  "kkk" normalizada sería "k", y prohibiría cualquier nombre con k)
             where (b.mode = 'any' and ((length(x.w) >= 4 and position(x.w in n) > 0)
                                        or position(b.word in lower(name)) > 0))
                or (b.mode = 'edge' and left(n, length(x.w)) = x.w)) then
    return 'banned';
  end if;
  if exists (select 1 from public.profiles p where lower(p.username) = lower(name)) then
    return 'taken';
  end if;
  return null;
end $$;

-- El juego la llama antes de crear la cuenta, para mostrar el motivo en pantalla.
create or replace function public.check_username(name text)
returns text language sql stable security definer set search_path = public as $$
  select public.username_problem(name)
$$;


-- ===========================================================================
-- Tablas
-- ===========================================================================
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null,
  created_at timestamptz not null default now()
);
create unique index if not exists profiles_username_lower on public.profiles (lower(username));

create table if not exists public.saves (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('decks', 'campaign', 'options')),
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind)
);

create table if not exists public.stats (
  user_id uuid primary key references auth.users (id) on delete cascade,
  wins integer not null default 0 check (wins >= 0),
  losses integer not null default 0 check (losses >= 0),
  draws integer not null default 0 check (draws >= 0),
  updated_at timestamptz not null default now()
);


-- Al crearse un usuario: el nombre se vuelve a revisar acá (el filtro no se puede saltear
-- modificando el juego) y se crean su perfil y sus estadísticas en cero.
create or replace function public.on_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  name text := new.raw_user_meta_data ->> 'username';
  problem text := public.username_problem(name);
begin
  if problem is not null then
    raise exception 'username_%', problem;
  end if;
  insert into public.profiles (id, username) values (new.id, name);
  insert into public.stats (user_id) values (new.id);
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.on_new_user();

-- La fecha de cada guardado la pone el servidor
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists saves_touch on public.saves;
create trigger saves_touch before insert or update on public.saves
  for each row execute function public.touch_updated_at();
drop trigger if exists stats_touch on public.stats;
create trigger stats_touch before insert or update on public.stats
  for each row execute function public.touch_updated_at();


-- ===========================================================================
-- Permisos (Row Level Security)
-- ===========================================================================
alter table public.profiles enable row level security;
alter table public.saves enable row level security;
alter table public.stats enable row level security;
alter table public.banned_words enable row level security;   -- sin políticas: nadie la lee desde el juego

drop policy if exists "nombres visibles" on public.profiles;
create policy "nombres visibles" on public.profiles for select using (true);
-- (sin políticas de insert/update/delete: el perfil lo crea el disparador y el nombre no cambia)

drop policy if exists "leer lo mío" on public.saves;
create policy "leer lo mío" on public.saves for select using (auth.uid() = user_id);
drop policy if exists "guardar lo mío" on public.saves;
create policy "guardar lo mío" on public.saves for insert with check (auth.uid() = user_id);
drop policy if exists "cambiar lo mío" on public.saves;
create policy "cambiar lo mío" on public.saves for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "borrar lo mío" on public.saves;
create policy "borrar lo mío" on public.saves for delete using (auth.uid() = user_id);

drop policy if exists "estadísticas visibles" on public.stats;
create policy "estadísticas visibles" on public.stats for select using (true);
drop policy if exists "mis estadísticas" on public.stats;
create policy "mis estadísticas" on public.stats for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

grant execute on function public.check_username(text) to anon, authenticated;

-- Los proyectos nuevos de Supabase no dejan usar las tablas desde la API sin permiso explícito
-- (las reglas de arriba deciden después qué filas ve cada uno). banned_words no se da: solo la
-- usan las funciones de arriba.
grant usage on schema public to anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant select, insert, update, delete on public.saves to authenticated;
grant select on public.stats to anon, authenticated;
grant update on public.stats to authenticated;

-- Ícono del jugador: solo el id (la imagen está en el juego). Cada uno cambia solo el suyo.
alter table public.profiles add column if not exists avatar text
  check (avatar is null or avatar ~ '^[a-z0-9_]{1,24}$');
drop policy if exists "mi ícono" on public.profiles;
create policy "mi ícono" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);
grant update (avatar) on public.profiles to authenticated;
revoke execute on function public.username_problem(text) from anon, authenticated;
