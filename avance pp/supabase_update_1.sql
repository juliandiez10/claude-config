-- =============================================================
-- PORTA PIAZZA — Update 1
-- (a) Lista de nombres para el desplegable del login
-- (b) Admin puede EDITAR en todas las pestañas (no solo ver)
-- Pegar en Supabase → SQL Editor → New query → Run
-- =============================================================

-- (a) Función pública que devuelve solo los NOMBRES (para el login)
create or replace function public.lista_usuarios()
returns table(nombre text) language sql security definer stable as $$
  select nombre from public.profiles order by nombre
$$;
grant execute on function public.lista_usuarios() to anon, authenticated;

-- (b) Sumar 'admin' a los permisos de escritura
-- AVANCES
drop policy if exists p_av_ins on public.avances;
create policy p_av_ins on public.avances for insert to authenticated
  with check (public.my_rol() = any (array['obra','oficina','admin']));
drop policy if exists p_av_upd on public.avances;
create policy p_av_upd on public.avances for update to authenticated
  using (public.my_rol() = any (array['obra','oficina','admin']))
  with check (public.my_rol() = any (array['obra','oficina','admin']));

-- REPORTES OBRA
drop policy if exists p_ro_ins on public.reportes_obra;
create policy p_ro_ins on public.reportes_obra for insert to authenticated
  with check (public.my_rol() = any (array['obra','oficina','admin']));
drop policy if exists p_ro_upd on public.reportes_obra;
create policy p_ro_upd on public.reportes_obra for update to authenticated
  using (public.my_rol() = any (array['obra','oficina','admin']))
  with check (public.my_rol() = any (array['obra','oficina','admin']));

-- REPORTES COSTOS
drop policy if exists p_rc_ins on public.reportes_costos;
create policy p_rc_ins on public.reportes_costos for insert to authenticated
  with check (public.my_rol() = any (array['administracion','oficina','admin']));
drop policy if exists p_rc_upd on public.reportes_costos;
create policy p_rc_upd on public.reportes_costos for update to authenticated
  using (public.my_rol() = any (array['administracion','oficina','admin']))
  with check (public.my_rol() = any (array['administracion','oficina','admin']));

-- CONFIG
drop policy if exists p_cfg_upd on public.config;
create policy p_cfg_upd on public.config for update to authenticated
  using (public.my_rol() = any (array['administracion','oficina','admin']))
  with check (public.my_rol() = any (array['administracion','oficina','admin']));
