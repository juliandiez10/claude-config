-- =============================================================
-- PORTA PIAZZA — Paso 3: crear los usuarios
-- Crea los 11 usuarios con su categoría y la contraseña portap2026.
-- Pegar en Supabase → SQL Editor → New query → Run
-- Es seguro correrlo más de una vez (no duplica usuarios).
-- =============================================================
create extension if not exists pgcrypto;

do $$
declare
  u   record;
  uid uuid;
begin
  for u in
    select * from (values
      ('facundo.puertas@portapiazza.app',  'Facundo Puertas',  'obra'),
      ('agustin.soria@portapiazza.app',    'Agustin Soria',    'obra'),
      ('carolina.gomez@portapiazza.app',   'Carolina Gomez',   'obra'),
      ('agustina.avila@portapiazza.app',   'Agustina Avila',   'oficina'),
      ('camila.lopez@portapiazza.app',     'Camila Lopez',     'oficina'),
      ('geronimo.dolso@portapiazza.app',   'Geronimo Dolso',   'oficina'),
      ('franco.moretta@portapiazza.app',   'Franco Moretta',   'administracion'),
      ('sofia.manzetti@portapiazza.app',   'Sofia Manzetti',   'administracion'),
      ('javier.ferrario@portapiazza.app',  'Javier Ferrario',  'administracion'),
      ('julian.diez@portapiazza.app',      'Julian Diez',      'admin'),
      ('antonella.pasero@portapiazza.app', 'Antonella Pasero', 'admin')
    ) as t(email, nombre, rol)
  loop
    if not exists (select 1 from auth.users where email = u.email) then
      uid := gen_random_uuid();

      insert into auth.users (
        instance_id, id, aud, role, email, encrypted_password,
        email_confirmed_at, created_at, updated_at,
        raw_app_meta_data, raw_user_meta_data, is_super_admin,
        confirmation_token, recovery_token, email_change_token_new, email_change
      ) values (
        '00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated',
        u.email, crypt('portap2026', gen_salt('bf')),
        now(), now(), now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('nombre', u.nombre, 'rol', u.rol),
        false, '', '', '', ''
      );

      insert into auth.identities (
        provider_id, user_id, identity_data, provider,
        last_sign_in_at, created_at, updated_at
      ) values (
        u.email, uid,
        jsonb_build_object('sub', uid::text, 'email', u.email, 'email_verified', true),
        'email', now(), now(), now()
      );
    end if;
  end loop;
end $$;

-- Verificación: deberías ver 11 usuarios con su categoría
select p.nombre, p.rol, u.email
from public.profiles p
join auth.users u on u.id = p.id
order by p.rol, p.nombre;
