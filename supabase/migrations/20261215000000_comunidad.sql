-- Comunidad: cuentas, recetas de usuarios, me gusta, guardadas, reportes y moderación.
--
-- Se corre una sola vez en el SQL Editor de Supabase (o con `supabase db push`).
-- Todo lo que se puede o no se puede hacer lo decide la base (RLS + triggers):
-- la app no es de confianza, cualquiera puede llamar a la API con la anon key.

-- ─── Perfiles ────────────────────────────────────────────────────────────────

create table public.perfiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nombre text not null check (char_length(btrim(nombre)) between 2 and 40),
  es_moderador boolean not null default false,
  bloqueado boolean not null default false,
  creado_en timestamptz not null default now()
);

alter table public.perfiles enable row level security;

-- Los nombres son públicos (se muestran como autor de las recetas).
create policy "perfiles visibles" on public.perfiles
  for select using (true);

-- Cada uno cambia solo su nombre; moderador y bloqueado se tocan desde el panel.
create policy "editar mi perfil" on public.perfiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

revoke insert, update, delete on public.perfiles from anon, authenticated;
grant update (nombre) on public.perfiles to authenticated;

-- Al crear la cuenta se crea el perfil, con el nombre que mandó la app.
create function public.crear_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  nombre text := left(btrim(coalesce(
    nullif(btrim(new.raw_user_meta_data ->> 'nombre'), ''),
    split_part(coalesce(new.email, ''), '@', 1)
  )), 40);
begin
  if char_length(nombre) < 2 then
    nombre := 'Cocinero ' || left(new.id::text, 4);
  end if;
  insert into public.perfiles (id, nombre) values (new.id, nombre);
  return new;
end $$;

create trigger crear_perfil after insert on auth.users
  for each row execute function public.crear_perfil();

create function public.es_moderador() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select es_moderador from public.perfiles where id = auth.uid()), false)
$$;

create function public.puede_publicar() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select not bloqueado from public.perfiles where id = auth.uid()), false)
$$;

-- Borrar la cuenta y todo lo que subió (lo pide Google Play para apps con cuentas).
create function public.borrar_mi_cuenta() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid()
$$;

revoke execute on function public.borrar_mi_cuenta() from public, anon;
grant execute on function public.borrar_mi_cuenta() to authenticated;

-- ─── Recetas ─────────────────────────────────────────────────────────────────

create table public.recetas (
  id uuid primary key default gen_random_uuid(),
  autor_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  titulo text not null check (char_length(btrim(titulo)) between 3 and 80),
  descripcion text not null default '' check (char_length(descripcion) <= 400),
  tipo_comida text not null check (tipo_comida in ('desayuno', 'almuerzo', 'merienda', 'cena', 'snack')),
  tiempo_minutos int check (tiempo_minutos between 1 and 600),
  -- Porciones que da la receta entera; las cantidades de `ingredientes` son del total.
  rinde int not null default 1 check (rinde between 1 and 50),
  etiquetas text[] not null default '{}' check (cardinality(etiquetas) <= 8),
  -- [{ "alimento": "<id del catálogo de la app>", "cantidad": 120, "ajustable"?, "opcional"?, "minimo"?, "maximo"? }]
  ingredientes jsonb not null,
  pasos text[] not null check (cardinality(pasos) between 1 and 30),
  estado text not null default 'borrador'
    check (estado in ('borrador', 'pendiente', 'publicada', 'rechazada')),
  motivo_rechazo text check (char_length(motivo_rechazo) <= 300),
  me_gusta int not null default 0,
  guardados int not null default 0,
  reportes int not null default 0,
  creada_en timestamptz not null default now(),
  actualizada_en timestamptz not null default now(),
  publicada_en timestamptz
);

create index recetas_publicadas_recientes on public.recetas (publicada_en desc) where estado = 'publicada';
create index recetas_publicadas_populares on public.recetas (me_gusta desc) where estado = 'publicada';
create index recetas_por_autor on public.recetas (autor_id);
create index recetas_pendientes on public.recetas (actualizada_en) where estado = 'pendiente';

create function public.ingredientes_validos(i jsonb) returns boolean
language sql immutable as $$
  select jsonb_typeof(i) = 'array'
    and jsonb_array_length(i) between 1 and 30
    and not exists (
      select 1 from jsonb_array_elements(i) e
      where jsonb_typeof(e -> 'alimento') is distinct from 'string'
         or char_length(e ->> 'alimento') not between 1 and 60
         or jsonb_typeof(e -> 'cantidad') is distinct from 'number'
         or (e ->> 'cantidad')::numeric not between 0.1 and 20000
    )
$$;

alter table public.recetas add constraint ingredientes_validos check (public.ingredientes_validos(ingredientes));

alter table public.recetas enable row level security;

-- Publicadas: las ve cualquiera, con o sin cuenta. Las demás, su autor y moderación.
create policy "ver recetas" on public.recetas
  for select using (estado = 'publicada' or autor_id = auth.uid() or public.es_moderador());

create policy "crear recetas" on public.recetas
  for insert to authenticated with check (autor_id = auth.uid() and public.puede_publicar());

create policy "editar recetas" on public.recetas
  for update to authenticated
  using (autor_id = auth.uid() or public.es_moderador())
  with check ((autor_id = auth.uid() and public.puede_publicar()) or public.es_moderador());

create policy "borrar recetas" on public.recetas
  for delete to authenticated using (autor_id = auth.uid() or public.es_moderador());

-- Reglas que RLS no expresa: quién puede publicar, contadores, re-moderación.
-- Solo se aplican a pedidos de la app (rol anon/authenticated); los triggers
-- internos (security definer) actualizan los contadores sin pasar por acá.
create function public.controlar_receta() returns trigger
language plpgsql set search_path = '' as $$
declare
  moderador boolean := public.es_moderador();
begin
  if current_user not in ('anon', 'authenticated') then
    return new;
  end if;

  new.actualizada_en := now();

  if tg_op = 'INSERT' then
    new.autor_id := auth.uid();
    new.me_gusta := 0;
    new.guardados := 0;
    new.reportes := 0;
    new.motivo_rechazo := null;
    new.publicada_en := null;
    new.creada_en := now();
    if new.estado not in ('borrador', 'pendiente') then
      new.estado := 'pendiente';
    end if;
    if (select count(*) from public.recetas
        where autor_id = auth.uid() and creada_en > now() - interval '1 day') >= 10 then
      raise exception 'Llegaste al máximo de 10 recetas nuevas por día' using errcode = 'P0001';
    end if;
    return new;
  end if;

  -- UPDATE
  new.id := old.id;
  new.autor_id := old.autor_id;
  new.creada_en := old.creada_en;
  new.me_gusta := old.me_gusta;
  new.guardados := old.guardados;
  new.reportes := old.reportes;

  if moderador and new.estado is distinct from old.estado and new.estado in ('publicada', 'rechazada') then
    if new.estado = 'publicada' then
      new.motivo_rechazo := null;
      new.publicada_en := coalesce(old.publicada_en, now());
      new.reportes := 0; -- revisada: arranca de cero
    end if;
    return new;
  end if;

  if moderador and old.autor_id <> auth.uid() then
    -- Moderación tocando una receta ajena sin cambiar el estado (p. ej. corregir un typo).
    return new;
  end if;

  -- El autor: solo borrador o pendiente, y cualquier cambio de contenido de una
  -- receta ya publicada o rechazada vuelve a revisión.
  new.motivo_rechazo := old.motivo_rechazo;
  new.publicada_en := old.publicada_en;
  if new.estado not in ('borrador', 'pendiente') then
    if (new.titulo, new.descripcion, new.tipo_comida, new.tiempo_minutos, new.rinde, new.etiquetas, new.ingredientes, new.pasos)
       is not distinct from
       (old.titulo, old.descripcion, old.tipo_comida, old.tiempo_minutos, old.rinde, old.etiquetas, old.ingredientes, old.pasos)
       and new.estado = old.estado then
      return new;
    end if;
    new.estado := 'pendiente';
  end if;
  return new;
end $$;

create trigger controlar_receta before insert or update on public.recetas
  for each row execute function public.controlar_receta();

-- ─── Me gusta y guardadas ────────────────────────────────────────────────────

create table public.me_gusta (
  usuario_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  receta_id uuid not null references public.recetas (id) on delete cascade,
  creado_en timestamptz not null default now(),
  primary key (usuario_id, receta_id)
);

create table public.guardadas (
  usuario_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  receta_id uuid not null references public.recetas (id) on delete cascade,
  creado_en timestamptz not null default now(),
  primary key (usuario_id, receta_id)
);

create index me_gusta_receta on public.me_gusta (receta_id);
create index guardadas_receta on public.guardadas (receta_id);

alter table public.me_gusta enable row level security;
alter table public.guardadas enable row level security;

create policy "mis me gusta" on public.me_gusta
  for select to authenticated using (usuario_id = auth.uid());
create policy "dar me gusta" on public.me_gusta
  for insert to authenticated with check (
    usuario_id = auth.uid()
    and exists (select 1 from public.recetas r where r.id = receta_id and r.estado = 'publicada'));
create policy "sacar me gusta" on public.me_gusta
  for delete to authenticated using (usuario_id = auth.uid());

create policy "mis guardadas" on public.guardadas
  for select to authenticated using (usuario_id = auth.uid());
create policy "guardar" on public.guardadas
  for insert to authenticated with check (
    usuario_id = auth.uid()
    and exists (select 1 from public.recetas r where r.id = receta_id and r.estado = 'publicada'));
create policy "dejar de guardar" on public.guardadas
  for delete to authenticated using (usuario_id = auth.uid());

revoke update on public.me_gusta, public.guardadas from anon, authenticated;

create function public.contar_interaccion() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  delta int := case when tg_op = 'INSERT' then 1 else -1 end;
  rid uuid := case when tg_op = 'INSERT' then new.receta_id else old.receta_id end;
begin
  if tg_table_name = 'me_gusta' then
    update public.recetas set me_gusta = greatest(me_gusta + delta, 0) where id = rid;
  else
    update public.recetas set guardados = greatest(guardados + delta, 0) where id = rid;
  end if;
  return null;
end $$;

create trigger contar after insert or delete on public.me_gusta
  for each row execute function public.contar_interaccion();
create trigger contar after insert or delete on public.guardadas
  for each row execute function public.contar_interaccion();

-- ─── Reportes ────────────────────────────────────────────────────────────────

create table public.reportes (
  id bigint generated always as identity primary key,
  receta_id uuid not null references public.recetas (id) on delete cascade,
  usuario_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  motivo text not null check (motivo in ('spam', 'ofensiva', 'peligrosa', 'incorrecta', 'otro')),
  detalle text check (char_length(detalle) <= 300),
  resuelto boolean not null default false,
  creado_en timestamptz not null default now(),
  unique (receta_id, usuario_id)
);

alter table public.reportes enable row level security;

create policy "reportar" on public.reportes
  for insert to authenticated with check (
    usuario_id = auth.uid()
    and exists (select 1 from public.recetas r where r.id = receta_id and r.estado = 'publicada'));
create policy "ver reportes" on public.reportes
  for select to authenticated using (usuario_id = auth.uid() or public.es_moderador());
create policy "resolver reportes" on public.reportes
  for update to authenticated using (public.es_moderador()) with check (public.es_moderador());

revoke update on public.reportes from anon, authenticated;
grant update (resuelto) on public.reportes to authenticated;

-- Con 3 reportes distintos una receta publicada sale de Explorar y vuelve a revisión.
create function public.contar_reporte() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.recetas
     set reportes = reportes + 1,
         estado = case when estado = 'publicada' and reportes + 1 >= 3 then 'pendiente' else estado end
   where id = new.receta_id;
  return null;
end $$;

create trigger contar_reporte after insert on public.reportes
  for each row execute function public.contar_reporte();

-- Las funciones auxiliares no se exponen como RPC.
revoke execute on function public.crear_perfil(), public.contar_interaccion(), public.contar_reporte(),
  public.controlar_receta() from public, anon, authenticated;
