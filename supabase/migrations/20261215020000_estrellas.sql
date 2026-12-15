-- Estrellas: de 1 a 5, para cualquier receta (oficiales y de la comunidad).
-- Reemplaza a "me gusta".
--
-- Las recetas oficiales viven en la app (assets/recetas.json), no en la base,
-- así que la calificación apunta a una referencia de texto:
--   'oficial:<id>'  para una receta oficial (bowl-pollo-arroz…)
--   '<uuid>'        para una receta de la comunidad

drop table if exists public.me_gusta;
drop function if exists public.contar_interaccion() cascade;
alter table public.recetas drop column if exists me_gusta;

-- Guardadas sigue contando con su propio trigger.
create function public.contar_guardada() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  delta int := case when tg_op = 'INSERT' then 1 else -1 end;
  rid uuid := case when tg_op = 'INSERT' then new.receta_id else old.receta_id end;
begin
  update public.recetas set guardados = greatest(guardados + delta, 0) where id = rid;
  return null;
end $$;

drop trigger if exists contar on public.guardadas;
create trigger contar after insert or delete on public.guardadas
  for each row execute function public.contar_guardada();

-- ─── Calificaciones ──────────────────────────────────────────────────────────

create table public.calificaciones (
  usuario_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  receta_ref text not null
    check (receta_ref ~ '^(oficial:[a-z0-9-]{1,60}|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$'),
  estrellas smallint not null check (estrellas between 1 and 5),
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now(),
  primary key (usuario_id, receta_ref)
);

-- Promedio público de cada receta (una fila por receta calificada).
create table public.puntajes (
  receta_ref text primary key,
  suma int not null default 0,
  cantidad int not null default 0
);

alter table public.calificaciones enable row level security;
alter table public.puntajes enable row level security;

create policy "puntajes visibles" on public.puntajes for select using (true);
revoke insert, update, delete on public.puntajes from anon, authenticated;

-- Se puede calificar una oficial, o una de la comunidad publicada y ajena.
create function public.se_puede_calificar(ref text) returns boolean
language sql stable security definer set search_path = '' as $$
  select ref like 'oficial:%'
      or exists (
        select 1 from public.recetas r
        where r.id::text = ref and r.estado = 'publicada' and r.autor_id <> auth.uid())
$$;

create policy "mis calificaciones" on public.calificaciones
  for select to authenticated using (usuario_id = auth.uid());
create policy "calificar" on public.calificaciones
  for insert to authenticated
  with check (usuario_id = auth.uid() and public.se_puede_calificar(receta_ref));
create policy "cambiar calificacion" on public.calificaciones
  for update to authenticated
  using (usuario_id = auth.uid())
  with check (usuario_id = auth.uid() and public.se_puede_calificar(receta_ref));
create policy "sacar calificacion" on public.calificaciones
  for delete to authenticated using (usuario_id = auth.uid());

revoke update on public.calificaciones from anon, authenticated;
-- PostgREST, al hacer upsert, reescribe todas las columnas que manda.
grant update (usuario_id, receta_ref, estrellas, actualizado_en) on public.calificaciones to authenticated;

create function public.contar_estrellas() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op in ('UPDATE', 'DELETE') then
    update public.puntajes set suma = suma - old.estrellas, cantidad = cantidad - 1
     where receta_ref = old.receta_ref;
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    insert into public.puntajes (receta_ref, suma, cantidad) values (new.receta_ref, new.estrellas, 1)
    on conflict (receta_ref) do update
      set suma = public.puntajes.suma + excluded.suma, cantidad = public.puntajes.cantidad + 1;
  end if;
  return null;
end $$;

create trigger contar_estrellas after insert or update or delete on public.calificaciones
  for each row execute function public.contar_estrellas();

-- Al borrar una receta de la comunidad se van sus calificaciones y su puntaje.
create function public.limpiar_puntaje() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.calificaciones where receta_ref = old.id::text;
  delete from public.puntajes where receta_ref = old.id::text;
  return null;
end $$;

create trigger limpiar_puntaje after delete on public.recetas
  for each row execute function public.limpiar_puntaje();

-- El trigger de control de recetas ya no toca me_gusta.
create or replace function public.controlar_receta() returns trigger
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

  new.id := old.id;
  new.autor_id := old.autor_id;
  new.creada_en := old.creada_en;
  new.guardados := old.guardados;
  new.reportes := old.reportes;

  if moderador and new.estado is distinct from old.estado and new.estado in ('publicada', 'rechazada') then
    if new.estado = 'publicada' then
      new.motivo_rechazo := null;
      new.publicada_en := coalesce(old.publicada_en, now());
      new.reportes := 0;
    end if;
    return new;
  end if;

  if moderador and old.autor_id <> auth.uid() then
    return new;
  end if;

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

revoke execute on function public.contar_guardada(), public.contar_estrellas(), public.limpiar_puntaje()
  from public, anon, authenticated;
