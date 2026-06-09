-- =============================================================
-- PORTA PIAZZA — Esquema de base de datos (Supabase / Postgres)
-- Paso 2: estructura + permisos por rol + cantidades del Excel
-- Pegar TODO esto en Supabase → SQL Editor → New query → Run
-- =============================================================

-- ---------- 1. PERFILES (nombre + rol de cada usuario) ----------
create table if not exists public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  nombre     text not null,
  rol        text not null default 'obra'
             check (rol in ('admin','obra','administracion','oficina')),
  created_at timestamptz not null default now()
);

-- Función auxiliar: devuelve el rol del usuario logueado (evita recursión en RLS)
create or replace function public.my_rol()
returns text language sql security definer stable as $$
  select rol from public.profiles where id = auth.uid()
$$;

-- Al crearse un usuario en Auth, se crea su perfil automáticamente
-- (toma nombre y rol desde los metadatos del usuario)
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, nombre, rol)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nombre', new.email),
    coalesce(new.raw_user_meta_data->>'rol', 'obra')
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- 2. TABLAS DE DATOS ----------
-- Avances: una fila por ítem y semana. La semana 0 = cantidades ya
-- ejecutadas hasta hoy (carga inicial del Excel).
create table if not exists public.avances (
  semana   int     not null,
  item_id  int     not null,
  cantidad numeric not null default 0,
  autor    uuid    references auth.users(id),
  updated_at timestamptz not null default now(),
  primary key (semana, item_id)
);

-- Reporte semanal de obra (calidad / seguridad / personal)
create table if not exists public.reportes_obra (
  semana       int primary key,
  fecha        date,
  personal     int,
  obs_nuevas   int,
  obs_cerradas int,
  rfi          int,
  obs_desc     text,
  incidentes   int,
  charla       text,
  notas        text,
  avreal       numeric,
  autor        uuid references auth.users(id),
  updated_at   timestamptz not null default now()
);

-- Reporte semanal de costos
create table if not exists public.reportes_costos (
  semana       int primary key,
  presupuesto  numeric,
  gasto        numeric,
  certificado  numeric,
  materiales   numeric,
  pagos        numeric,
  notas        text,
  autor        uuid references auth.users(id),
  updated_at   timestamptz not null default now()
);

-- Config general (presupuesto vigente, 1 sola fila)
create table if not exists public.config (
  id          int primary key default 1,
  presupuesto numeric default 0
);
insert into public.config (id, presupuesto) values (1, 0)
  on conflict (id) do nothing;

-- ---------- 3. SEGURIDAD (RLS) ----------
alter table public.profiles        enable row level security;
alter table public.avances         enable row level security;
alter table public.reportes_obra   enable row level security;
alter table public.reportes_costos enable row level security;
alter table public.config          enable row level security;

-- PERFILES: cada uno ve el suyo; el admin ve y edita todos (cambiar categoría)
drop policy if exists p_profiles_sel on public.profiles;
create policy p_profiles_sel on public.profiles for select to authenticated
  using (id = auth.uid() or public.my_rol() = 'admin');
drop policy if exists p_profiles_upd on public.profiles;
create policy p_profiles_upd on public.profiles for update to authenticated
  using (public.my_rol() = 'admin') with check (public.my_rol() = 'admin');

-- AVANCES (datos de obra): leen obra/oficina/admin; escriben obra/oficina
drop policy if exists p_av_sel on public.avances;
create policy p_av_sel on public.avances for select to authenticated
  using (public.my_rol() = any (array['obra','oficina','admin']));
drop policy if exists p_av_ins on public.avances;
create policy p_av_ins on public.avances for insert to authenticated
  with check (public.my_rol() = any (array['obra','oficina']));
drop policy if exists p_av_upd on public.avances;
create policy p_av_upd on public.avances for update to authenticated
  using (public.my_rol() = any (array['obra','oficina']))
  with check (public.my_rol() = any (array['obra','oficina']));

-- REPORTES OBRA: igual que avances
drop policy if exists p_ro_sel on public.reportes_obra;
create policy p_ro_sel on public.reportes_obra for select to authenticated
  using (public.my_rol() = any (array['obra','oficina','admin']));
drop policy if exists p_ro_ins on public.reportes_obra;
create policy p_ro_ins on public.reportes_obra for insert to authenticated
  with check (public.my_rol() = any (array['obra','oficina']));
drop policy if exists p_ro_upd on public.reportes_obra;
create policy p_ro_upd on public.reportes_obra for update to authenticated
  using (public.my_rol() = any (array['obra','oficina']))
  with check (public.my_rol() = any (array['obra','oficina']));

-- REPORTES COSTOS: leen administracion/oficina/admin; escriben administracion/oficina
drop policy if exists p_rc_sel on public.reportes_costos;
create policy p_rc_sel on public.reportes_costos for select to authenticated
  using (public.my_rol() = any (array['administracion','oficina','admin']));
drop policy if exists p_rc_ins on public.reportes_costos;
create policy p_rc_ins on public.reportes_costos for insert to authenticated
  with check (public.my_rol() = any (array['administracion','oficina']));
drop policy if exists p_rc_upd on public.reportes_costos;
create policy p_rc_upd on public.reportes_costos for update to authenticated
  using (public.my_rol() = any (array['administracion','oficina']))
  with check (public.my_rol() = any (array['administracion','oficina']));

-- CONFIG: leen administracion/oficina/admin; escriben administracion/oficina
drop policy if exists p_cfg_sel on public.config;
create policy p_cfg_sel on public.config for select to authenticated
  using (public.my_rol() = any (array['administracion','oficina','admin']));
drop policy if exists p_cfg_upd on public.config;
create policy p_cfg_upd on public.config for update to authenticated
  using (public.my_rol() = any (array['administracion','oficina']))
  with check (public.my_rol() = any (array['administracion','oficina']));

-- ---------- 4. CARGA INICIAL: cantidades ejecutadas (Excel) ----------
-- Semana 0 = lo ya ejecutado desde el inicio de obra hasta hoy.
insert into public.avances (semana, item_id, cantidad) values
 (0,3,1),(0,5,1),(0,9,2200),(0,10,206.62),(0,11,688),
 (0,15,61),(0,16,172),(0,17,1),(0,18,1),
 (0,20,43),(0,21,140),(0,22,1),(0,23,1),
 (0,25,43),(0,26,140),(0,27,1),(0,28,1),
 (0,30,43),(0,31,140),(0,32,1),(0,33,1),
 (0,35,43),(0,36,140),(0,37,1),(0,38,1),
 (0,40,43),(0,41,140),(0,42,1),(0,43,1),
 (0,45,43),(0,46,140),(0,47,1),(0,48,1),
 (0,50,43),(0,51,140),(0,52,1),(0,53,1),
 (0,55,33),(0,56,110),(0,57,1),(0,58,1),
 (0,60,15),(0,61,5),(0,62,1),(0,63,1),
 (0,71,1165),(0,72,990),(0,73,990),(0,74,990),(0,75,990),(0,76,481),(0,77,89),
 (0,83,40),(0,84,39),(0,85,30),(0,86,32),
 (0,93,373.62),(0,94,373.62),(0,95,373.62),(0,96,373.62),(0,97,133),
 (0,105,9),(0,114,8),(0,125,10),(0,126,10)
on conflict (semana, item_id) do update set cantidad = excluded.cantidad;

-- LISTO. Si no hubo errores en rojo, el Paso 2 está completo.
