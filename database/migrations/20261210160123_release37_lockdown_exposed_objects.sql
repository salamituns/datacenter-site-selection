-- ============================================================================
-- Migration: release37_lockdown_exposed_objects
-- Description: close what the security advisor flagged on 2026-12-10.
--   Applied live 2026-12-10 (version 20261210160123); this file records it.
--
--   Three objects had drifted open to the anon and authenticated roles,
--   each because a later migration recreated it and Supabase's default
--   privileges re-granted the API roles:
--
--   * promote_ingestion_run(uuid, boolean) — release28 dropped the
--     one-argument function and created this signature without the
--     REVOKE/GRANT pair, so PUBLIC, anon and authenticated could publish
--     (or force a coverage regression for) any 'running' run. The worker
--     publishes with the service role; rls_tests.sql §3 already expects
--     anon to be denied.
--
--   * v_transmission_lines, v_substations, v_observation_wells,
--     v_power_parcel_evidence — release10/release14 recreated them
--     without security_invoker. As simple one-table views they are
--     auto-updatable, anon held INSERT/UPDATE/DELETE on them, and the
--     owner (postgres) bypasses RLS, so the anon key could edit or delete
--     base rows through them. The client and worker only SELECT; the base
--     tables already grant anon SELECT with a read policy, so reads return
--     the same rows (checked live as anon and authenticated).
--
--   * tmp_dc_apps — ad-hoc table, never in a migration, RLS off, every
--     privilege granted to anon/authenticated. Unused by the app; closed
--     to the API here rather than dropped.
--
--   decision_author keeps its anon EXECUTE (deliberate, see release13).
-- ============================================================================

-- 1. promote_ingestion_run: service role only.
REVOKE ALL ON FUNCTION public.promote_ingestion_run(uuid, boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.promote_ingestion_run(uuid, boolean) TO service_role;

-- 2. Map views: run as the caller again, read-only for API roles.
ALTER VIEW public.v_transmission_lines    SET (security_invoker = true);
ALTER VIEW public.v_substations           SET (security_invoker = true);
ALTER VIEW public.v_observation_wells     SET (security_invoker = true);
ALTER VIEW public.v_power_parcel_evidence SET (security_invoker = true);
REVOKE ALL ON public.v_transmission_lines, public.v_substations,
              public.v_observation_wells, public.v_power_parcel_evidence
  FROM anon, authenticated;
GRANT SELECT ON public.v_transmission_lines, public.v_substations,
                public.v_observation_wells, public.v_power_parcel_evidence
  TO anon, authenticated;

-- 3. tmp_dc_apps: closed to the API.
REVOKE ALL ON public.tmp_dc_apps FROM anon, authenticated;
ALTER TABLE public.tmp_dc_apps ENABLE ROW LEVEL SECURITY;
