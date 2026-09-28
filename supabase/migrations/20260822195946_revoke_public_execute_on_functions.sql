-- Corrige los REVOKE ineficaces de 20260822195834_security_hardening.sql.
--
-- En Postgres, toda función nace con EXECUTE concedido a PUBLIC. El rol `anon`
-- hereda de PUBLIC, así que `REVOKE EXECUTE ... FROM anon` no quita nada: hay
-- que revocar a PUBLIC y conceder explícitamente a quien sí debe llamar.
--
-- Comprobación:
--   select proname,
--          has_function_privilege('anon', oid, 'EXECUTE') as anon_puede
--     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public';

-- ── RPCs de usuario: sólo autenticados (y service_role para el backend) ──────
REVOKE EXECUTE ON FUNCTION public.register_payment(uuid, numeric, text, text, text, text, jsonb) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.confirm_transaction(uuid)        FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.reject_transaction(uuid, text)   FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.dispute_transaction(uuid, text)  FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.request_payment(uuid)            FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.get_user_summary()               FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.get_loan_with_transactions(uuid) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.search_user_by_phone(text)       FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.register_payment(uuid, numeric, text, text, text, text, jsonb) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.confirm_transaction(uuid)        TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.reject_transaction(uuid, text)   TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.dispute_transaction(uuid, text)  TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.request_payment(uuid)            TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_user_summary()               TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_loan_with_transactions(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.search_user_by_phone(text)       TO authenticated, service_role;

-- ── Funciones de trigger: no invocables como RPC por nadie ──────────────────
-- Los triggers se disparan internamente y no dependen de estos permisos.
REVOKE EXECUTE ON FUNCTION public.handle_new_user()                  FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.handle_loan_created()              FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.handle_transaction_status_change() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.notify_on_transaction()            FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.set_updated_at()                   FROM PUBLIC;
