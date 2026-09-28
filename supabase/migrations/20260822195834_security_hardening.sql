-- ═══════════════════════════════════════════════════════════════════════════
-- Wayqui — Endurecimiento de seguridad e integridad
-- 2026-08-22
--
-- Corrige, en orden de gravedad:
--   B1  Doble descuento de saldo por parte del acreedor (CRÍTICO)
--   B2  Cualquiera podía insertar notificaciones a cualquier usuario (ALTO)
--   B3  search_path mutable en funciones SECURITY DEFINER
--   B4  RPCs ejecutables por el rol `anon`
--   B5  Políticas RLS duplicadas
--   B6  auth.uid() reevaluado por fila
--   B7  Claves foráneas sin índice
--
-- Sólo toca políticas, permisos, funciones e índices. NO modifica ninguna fila.
-- ═══════════════════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────────────────
-- B1. Doble descuento de saldo (CRÍTICO)
--
-- La política UPDATE del acreedor sobre `loan_transactions` tenía USING pero
-- ningún WITH CHECK ni restricción de columnas. El trigger sólo reacciona a
-- 'pending' -> 'confirmed', así que vía PostgREST el acreedor podía:
--
--   1. PATCH status='pending'   sobre una transacción confirmada
--      -> ninguna rama del trigger coincide, el saldo NO se revierte
--   2. PATCH status='confirmed'
--      -> la rama sí dispara y descuenta remaining_amount OTRA VEZ
--
-- Repetible hasta dejar el préstamo en 'paid' sin un solo pago real. También
-- permitía editar `amount` antes de confirmar.
--
-- Solución en dos capas:
--   (a) quitar la UPDATE directa: el estado sólo cambia por los RPC
--       SECURITY DEFINER, que validan al acreedor y el estado de partida;
--   (b) un guard en el propio trigger, para que la máquina de estados siga
--       protegida aunque alguien reintroduzca una política permisiva.
-- ───────────────────────────────────────────────────────────────────────────

DROP POLICY IF EXISTS creditor_update_transaction ON public.loan_transactions;
DROP POLICY IF EXISTS txn_update                  ON public.loan_transactions;

CREATE OR REPLACE FUNCTION public.handle_transaction_status_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
DECLARE
  v_loan            public.loans%ROWTYPE;
  v_new_remaining   NUMERIC(12,2);
  v_new_loan_status TEXT;
BEGIN
  -- Guard de máquina de estados.
  -- Transiciones permitidas:
  --   pending   -> confirmed | rejected | disputed
  --   confirmed -> disputed
  -- Todo lo demás (en especial confirmed -> pending) queda prohibido: era el
  -- primer paso del doble descuento.
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF NOT (
         (OLD.status = 'pending'   AND NEW.status IN ('confirmed','rejected','disputed'))
      OR (OLD.status = 'confirmed' AND NEW.status =  'disputed')
    ) THEN
      RAISE EXCEPTION
        'Transicion de estado no permitida en la transaccion %: % -> %',
        NEW.id, OLD.status, NEW.status
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  -- Columnas financieras inmutables.
  -- El monto, el prestamo y el pagador quedan fijados al registrarse el pago.
  -- Permitir editarlos dejaba al acreedor cambiar el importe antes de
  -- confirmar y descontar una cantidad distinta de la que pago el deudor.
  IF NEW.amount   IS DISTINCT FROM OLD.amount
  OR NEW.loan_id  IS DISTINCT FROM OLD.loan_id
  OR NEW.payer_id IS DISTINCT FROM OLD.payer_id THEN
    RAISE EXCEPTION
      'No se pueden modificar monto, prestamo ni pagador de una transaccion'
      USING ERRCODE = 'check_violation';
  END IF;

  -- CONFIRMED (pending -> confirmed unicamente)
  IF NEW.status = 'confirmed' AND OLD.status = 'pending' THEN

    NEW.confirmed_at := now();
    NEW.confirmed_by := auth.uid();

    SELECT * INTO v_loan FROM public.loans WHERE id = NEW.loan_id FOR UPDATE;

    v_new_remaining   := GREATEST(0, v_loan.remaining_amount - NEW.amount);
    v_new_loan_status := CASE WHEN v_new_remaining = 0 THEN 'paid' ELSE 'partially_paid' END;

    UPDATE public.loans
       SET remaining_amount = v_new_remaining,
           status           = v_new_loan_status,
           updated_at       = now()
     WHERE id = NEW.loan_id;

    UPDATE public.profiles
       SET total_owed         = GREATEST(0, total_owed - NEW.amount),
           balance_updated_at = now()
     WHERE id = v_loan.creditor_id;

    IF v_loan.debtor_id IS NOT NULL THEN
      UPDATE public.profiles
         SET total_debt         = GREATEST(0, total_debt - NEW.amount),
             balance_updated_at = now()
       WHERE id = v_loan.debtor_id;
    END IF;

  -- REJECTED (pending -> rejected unicamente)
  ELSIF NEW.status = 'rejected' AND OLD.status = 'pending' THEN
    NEW.rejected_at := now();

  -- DISPUTED
  ELSIF NEW.status = 'disputed' AND OLD.status IN ('pending', 'confirmed') THEN
    NEW.disputed_at := now();

    IF OLD.status = 'confirmed' THEN
      SELECT * INTO v_loan FROM public.loans WHERE id = NEW.loan_id FOR UPDATE;

      UPDATE public.loans
         SET remaining_amount = LEAST(v_loan.amount, v_loan.remaining_amount + NEW.amount),
             status           = CASE
               WHEN v_loan.remaining_amount + NEW.amount >= v_loan.amount THEN 'active'
               ELSE 'partially_paid'
             END,
             updated_at = now()
       WHERE id = NEW.loan_id;

      UPDATE public.profiles
         SET total_owed         = total_owed + NEW.amount,
             balance_updated_at = now()
       WHERE id = v_loan.creditor_id;

      IF v_loan.debtor_id IS NOT NULL THEN
        UPDATE public.profiles
           SET total_debt         = total_debt + NEW.amount,
               balance_updated_at = now()
         WHERE id = v_loan.debtor_id;
      END IF;
    END IF;

    UPDATE public.loans
       SET status = 'disputed', updated_at = now()
     WHERE id = NEW.loan_id;

  END IF;

  RETURN NEW;
END;
$function$;

-- ───────────────────────────────────────────────────────────────────────────
-- B2. Suplantación de notificaciones (ALTO)
--
-- `service_insert_notifications` tenía WITH CHECK (true) para el rol `public`:
-- cualquier usuario autenticado —o anónimo— podía crear una notificación con
-- cualquier user_id, título y cuerpo. Vector de phishing directo dentro de una
-- app de dinero ("Tu pago fue confirmado, envía S/ 500 a...").
--
-- Los triggers que generan notificaciones son SECURITY DEFINER y corren como
-- `postgres`, así que no necesitan ninguna política para insertar.
-- ───────────────────────────────────────────────────────────────────────────

DROP POLICY IF EXISTS service_insert_notifications ON public.notifications;

CREATE POLICY service_insert_notifications
  ON public.notifications FOR INSERT
  TO service_role
  WITH CHECK (true);

-- ───────────────────────────────────────────────────────────────────────────
-- B5 + B6. Políticas duplicadas y auth.uid() por fila
--
-- `loan_transactions` tenía pares idénticos de políticas (cada una evaluada en
-- cada consulta). Se deja un único nombre canónico por acción y se envuelve
-- auth.uid() en un subselect para que Postgres lo evalúe una sola vez
-- (initplan) en lugar de una vez por fila.
--
-- Además se acotan al rol `authenticated`: antes eran `public`, que incluye a
-- `anon`.
-- ───────────────────────────────────────────────────────────────────────────

DROP POLICY IF EXISTS debtor_insert_transaction        ON public.loan_transactions;
DROP POLICY IF EXISTS txn_insert                       ON public.loan_transactions;
DROP POLICY IF EXISTS loan_parties_select_transactions ON public.loan_transactions;
DROP POLICY IF EXISTS txn_select                       ON public.loan_transactions;

CREATE POLICY txn_select ON public.loan_transactions FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.loans l
     WHERE l.id = loan_transactions.loan_id
       AND ((SELECT auth.uid()) IN (l.creditor_id, l.debtor_id))
  ));

CREATE POLICY txn_insert ON public.loan_transactions FOR INSERT TO authenticated
  WITH CHECK (
    payer_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.loans l
       WHERE l.id = loan_transactions.loan_id
         AND l.debtor_id = (SELECT auth.uid())
         AND l.status IN ('active','partially_paid')
    )
  );

-- loans
DROP POLICY IF EXISTS loans_select ON public.loans;
DROP POLICY IF EXISTS loans_insert ON public.loans;
DROP POLICY IF EXISTS loans_update ON public.loans;
DROP POLICY IF EXISTS loans_delete ON public.loans;

CREATE POLICY loans_select ON public.loans FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) IN (creditor_id, debtor_id));
CREATE POLICY loans_insert ON public.loans FOR INSERT TO authenticated
  WITH CHECK (creditor_id = (SELECT auth.uid()));
CREATE POLICY loans_update ON public.loans FOR UPDATE TO authenticated
  USING (creditor_id = (SELECT auth.uid()))
  WITH CHECK (creditor_id = (SELECT auth.uid()));
CREATE POLICY loans_delete ON public.loans FOR DELETE TO authenticated
  USING (creditor_id = (SELECT auth.uid()));

-- profiles
DROP POLICY IF EXISTS profiles_select ON public.profiles;
DROP POLICY IF EXISTS profiles_update ON public.profiles;

CREATE POLICY profiles_select ON public.profiles FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()));
CREATE POLICY profiles_update ON public.profiles FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid()))
  WITH CHECK (id = (SELECT auth.uid()));

-- payment_proofs
DROP POLICY IF EXISTS proofs_select ON public.payment_proofs;
DROP POLICY IF EXISTS proofs_insert ON public.payment_proofs;

CREATE POLICY proofs_select ON public.payment_proofs FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.loan_transactions lt
      JOIN public.loans l ON l.id = lt.loan_id
     WHERE lt.id = payment_proofs.transaction_id
       AND ((SELECT auth.uid()) IN (l.creditor_id, l.debtor_id))
  ));

CREATE POLICY proofs_insert ON public.payment_proofs FOR INSERT TO authenticated
  WITH CHECK (
    uploaded_by = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.loan_transactions lt
       WHERE lt.id = payment_proofs.transaction_id
         AND lt.payer_id = (SELECT auth.uid())
         AND lt.status = 'pending'
    )
  );

-- notifications (lectura y marcado propio)
DROP POLICY IF EXISTS users_read_own_notifications   ON public.notifications;
DROP POLICY IF EXISTS users_update_own_notifications ON public.notifications;

CREATE POLICY users_read_own_notifications ON public.notifications FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));
CREATE POLICY users_update_own_notifications ON public.notifications FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

-- ───────────────────────────────────────────────────────────────────────────
-- B3. search_path mutable en funciones SECURITY DEFINER
--
-- Sin un search_path fijo, quien pueda crear objetos en un esquema del path
-- puede secuestrar una referencia no cualificada y ejecutar código como el
-- dueño de la función (postgres). Vector clásico de escalada de privilegios.
-- ───────────────────────────────────────────────────────────────────────────

ALTER FUNCTION public.register_payment(uuid, numeric, text, text, text, text, jsonb)
  SET search_path = public;
ALTER FUNCTION public.confirm_transaction(uuid)              SET search_path = public;
ALTER FUNCTION public.reject_transaction(uuid, text)         SET search_path = public;
ALTER FUNCTION public.dispute_transaction(uuid, text)        SET search_path = public;
ALTER FUNCTION public.request_payment(uuid)                  SET search_path = public;
ALTER FUNCTION public.notify_on_transaction()                SET search_path = public;
ALTER FUNCTION public.set_updated_at()                       SET search_path = public;
ALTER FUNCTION public.handle_loan_created()                  SET search_path = public;
ALTER FUNCTION public.handle_new_user()                      SET search_path = public;
ALTER FUNCTION public.get_loan_with_transactions(uuid)       SET search_path = public;

-- ───────────────────────────────────────────────────────────────────────────
-- B4. RPCs alcanzables sin iniciar sesión
--
-- Todas fallan por auth.uid() NULL, pero exponerlas en /rest/v1/rpc/ al rol
-- `anon` es superficie de ataque gratuita. Las funciones de trigger no deberían
-- ser invocables como RPC por nadie.
--
-- OJO: estos REVOKE ... FROM anon resultaron INEFICACES. En Postgres las
-- funciones nacen con EXECUTE concedido a PUBLIC y `anon` hereda de PUBLIC, asi
-- que revocar solo a `anon` no quita nada. Lo corrige la migracion siguiente,
-- 20260822195946_revoke_public_execute_on_functions.sql. Se conservan aqui por
-- fidelidad con lo que se aplico realmente.
-- ───────────────────────────────────────────────────────────────────────────

REVOKE EXECUTE ON FUNCTION public.register_payment(uuid, numeric, text, text, text, text, jsonb) FROM anon;
REVOKE EXECUTE ON FUNCTION public.confirm_transaction(uuid)        FROM anon;
REVOKE EXECUTE ON FUNCTION public.reject_transaction(uuid, text)   FROM anon;
REVOKE EXECUTE ON FUNCTION public.dispute_transaction(uuid, text)  FROM anon;
REVOKE EXECUTE ON FUNCTION public.request_payment(uuid)            FROM anon;
REVOKE EXECUTE ON FUNCTION public.get_user_summary()               FROM anon;
REVOKE EXECUTE ON FUNCTION public.get_loan_with_transactions(uuid) FROM anon;
REVOKE EXECUTE ON FUNCTION public.search_user_by_phone(text)       FROM anon;

REVOKE EXECUTE ON FUNCTION public.handle_new_user()                  FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_loan_created()              FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_transaction_status_change() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.notify_on_transaction()            FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.set_updated_at()                   FROM anon, authenticated;

-- ───────────────────────────────────────────────────────────────────────────
-- B7. Claves foráneas sin índice
-- ───────────────────────────────────────────────────────────────────────────

CREATE INDEX IF NOT EXISTS idx_txn_confirmed_by
  ON public.loan_transactions (confirmed_by);
CREATE INDEX IF NOT EXISTS idx_notifications_loan
  ON public.notifications (loan_id);
CREATE INDEX IF NOT EXISTS idx_notifications_transaction
  ON public.notifications (transaction_id);
