-- ============================================================================
-- Migration: release36_census_failure_reason
-- Description: record WHY a candidate did not answer.
--
--   The census-wide re-verify (2026-09-30) left 361 candidate URLs, 317 of
--   them noted only "service did not answer". The Illinois run had shown
--   that bucket holding several different facts: a login wall ("Token
--   Required", which ArcGIS returns as HTTP 200), a refused connection, a
--   TLS failure, a service withdrawn from its server. Some are worth
--   asking again tomorrow; a login wall never is, for a census of public
--   data. failure_reason names which, for every candidate the worker
--   writes from now on:
--
--     login_required  forbidden  not_found  server_error  http_error
--     timeout  tls  dns  unreachable  not_json  other
--
--   NULL on verified rows (a row that verifies clears its old reason), and
--   on candidates that answered but offered nothing usable ("no polygon
--   layer at this URL") — those answered; the notes say what they lacked.

ALTER TABLE public.cadastre_sources
    ADD COLUMN failure_reason varchar;

ALTER TABLE public.cadastre_sources
    ADD CONSTRAINT cadastre_sources_failure_reason_check
    CHECK (failure_reason IS NULL OR failure_reason IN (
        'login_required', 'forbidden', 'not_found', 'server_error',
        'http_error', 'timeout', 'tls', 'dns', 'unreachable', 'not_json',
        'other'));

COMMENT ON COLUMN public.cadastre_sources.failure_reason IS
    'Why a candidate did not answer (login_required, not_found, tls, dns, ...). NULL when it answered.';
