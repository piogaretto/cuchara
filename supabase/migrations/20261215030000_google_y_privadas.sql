-- Entrar con Google: el perfil toma el nombre de la cuenta de Google
-- (full_name / name) cuando la app no mandó uno propio.
create or replace function public.crear_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  nombre text := left(btrim(coalesce(
    nullif(btrim(new.raw_user_meta_data ->> 'nombre'), ''),
    nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(btrim(new.raw_user_meta_data ->> 'name'), ''),
    split_part(coalesce(new.email, ''), '@', 1)
  )), 40);
begin
  if char_length(nombre) < 2 then
    nombre := 'Cocinero ' || left(new.id::text, 4);
  end if;
  insert into public.perfiles (id, nombre) values (new.id, nombre);
  return new;
end $$;

revoke execute on function public.crear_perfil() from public, anon, authenticated;

-- Recetas privadas (estado 'borrador'): solo las ve y toca quien las creó.
-- Moderación ve lo que se compartió (en revisión, publicado o rechazado),
-- nunca lo privado.
drop policy "ver recetas" on public.recetas;
create policy "ver recetas" on public.recetas
  for select using (
    estado = 'publicada' or autor_id = auth.uid() or (estado <> 'borrador' and public.es_moderador()));

drop policy "editar recetas" on public.recetas;
create policy "editar recetas" on public.recetas
  for update to authenticated
  using (autor_id = auth.uid() or (estado <> 'borrador' and public.es_moderador()))
  with check ((autor_id = auth.uid() and public.puede_publicar()) or public.es_moderador());

drop policy "borrar recetas" on public.recetas;
create policy "borrar recetas" on public.recetas
  for delete to authenticated using (autor_id = auth.uid() or (estado <> 'borrador' and public.es_moderador()));
