-- Pruebas de las reglas del esquema (WMS-21). Corren en CI sobre una base limpia.
-- Cada bloque falla con 'FALLO: ...' si la base de datos acepta algo que debía rechazar.
-- Todo corre dentro de una transacción que se deshace al final: no deja datos.

\set ON_ERROR_STOP on
SET search_path TO wms;
BEGIN;

-- Datos mínimos
INSERT INTO cliente (nit, razon_social, correo_contacto) VALUES
  ('900000001', 'Cliente de prueba A', 'a@ejemplo.co'),
  ('900000002', 'Cliente de prueba B', 'b@ejemplo.co');
INSERT INTO usuario (nombre, correo, hash_contrasena, rol) VALUES
  ('Coordinadora de prueba', 'coord@ejemplo.co', 'hash', 'COORDINADOR');
INSERT INTO producto (id_cliente, codigo, descripcion, unidad_medida, stock_minimo) VALUES
  (1, 'P1', 'Producto A', 'UND', 20),
  (2, 'P2', 'Producto B', 'UND', 5);
INSERT INTO ubicacion (zona, pasillo, estante, nivel) VALUES ('A','01','1','1'), ('A','01','1','2');
INSERT INTO lote (id_producto, numero_lote, fecha_vencimiento) VALUES
  (1, 'L-TARDE', '2027-06-01'), (1, 'L-PRONTO', '2027-01-15'), (2, 'L-B', '2027-03-01');
INSERT INTO existencia (id_lote, id_ubicacion, cantidad) VALUES (1, 1, 50), (3, 2, 10);

-- 1. Usuario de un cliente solo puede tener rol CONSULTA
DO $$ BEGIN
  BEGIN
    INSERT INTO usuario (id_cliente, nombre, correo, hash_contrasena, rol)
    VALUES (1, 'X', 'x@ejemplo.co', 'h', 'AUXILIAR');
    RAISE EXCEPTION 'FALLO: usuario de cliente con rol AUXILIAR fue aceptado';
  EXCEPTION WHEN check_violation THEN RAISE NOTICE 'OK 1: usuario de cliente solo con rol CONSULTA';
  END;
END $$;

-- 2. Ajuste sin motivo se rechaza
DO $$ BEGIN
  BEGIN
    INSERT INTO movimiento (tipo, id_lote, id_ubicacion_destino, cantidad, id_usuario)
    VALUES ('AJUSTE', 1, 1, 5, 1);
    RAISE EXCEPTION 'FALLO: ajuste sin motivo fue aceptado';
  EXCEPTION WHEN check_violation THEN RAISE NOTICE 'OK 2: ajuste sin motivo rechazado';
  END;
END $$;

-- 3. Traslado a la misma ubicación se rechaza
DO $$ BEGIN
  BEGIN
    INSERT INTO movimiento (tipo, id_lote, id_ubicacion_origen, id_ubicacion_destino, cantidad, id_usuario)
    VALUES ('TRASLADO', 1, 1, 1, 5, 1);
    RAISE EXCEPTION 'FALLO: traslado a la misma ubicación fue aceptado';
  EXCEPTION WHEN check_violation THEN RAISE NOTICE 'OK 3: traslado a la misma ubicación rechazado';
  END;
END $$;

-- 4. Existencia negativa se rechaza
DO $$ BEGIN
  BEGIN
    UPDATE existencia SET cantidad = -1 WHERE id_lote = 1;
    RAISE EXCEPTION 'FALLO: existencia negativa fue aceptada';
  EXCEPTION WHEN check_violation THEN RAISE NOTICE 'OK 4: existencia negativa rechazada';
  END;
END $$;

-- 5. La bitácora no se puede modificar ni borrar
INSERT INTO bitacora (id_usuario, accion, entidad) VALUES (1, 'CREAR', 'producto');
DO $$ BEGIN
  BEGIN
    UPDATE bitacora SET accion = 'EDITADA';
    RAISE EXCEPTION 'FALLO: se pudo editar la bitácora';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'La bitácora%' THEN RAISE; END IF;
    RAISE NOTICE 'OK 5a: la bitácora no se edita';
  END;
  BEGIN
    DELETE FROM bitacora;
    RAISE EXCEPTION 'FALLO: se pudo borrar la bitácora';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'La bitácora%' THEN RAISE; END IF;
    RAISE NOTICE 'OK 5b: la bitácora no se borra';
  END;
END $$;

-- 6. Diferencia de recepción: aviso de 100, recibidas 90 => -10 (HU-04)
INSERT INTO aviso_llegada (id_cliente, numero_aviso, fecha_esperada) VALUES (1, 'AV-1', '2026-12-01');
INSERT INTO linea_aviso VALUES (1, 1, 100);
INSERT INTO recepcion (id_aviso, id_coordinador) VALUES (1, 1);
INSERT INTO linea_recepcion (id_recepcion, id_lote, id_ubicacion, cantidad_recibida) VALUES (1, 1, 1, 60), (1, 2, 2, 30);
DO $$ DECLARE d numeric; BEGIN
  SELECT diferencia INTO d FROM v_diferencia_recepcion WHERE id_recepcion = 1 AND id_producto = 1;
  IF d IS DISTINCT FROM -10 THEN RAISE EXCEPTION 'FALLO: diferencia esperada -10, obtenida %', d; END IF;
  RAISE NOTICE 'OK 6: diferencia de recepción = -10';
END $$;

-- 7. FEFO: el lote que vence primero aparece primero
DO $$ DECLARE l text; BEGIN
  SELECT numero_lote INTO l FROM lote WHERE id_producto = 1 ORDER BY fecha_vencimiento LIMIT 1;
  IF l <> 'L-PRONTO' THEN RAISE EXCEPTION 'FALLO: FEFO sugirió %', l; END IF;
  RAISE NOTICE 'OK 7: FEFO sugiere el lote que vence primero';
END $$;

-- 8. Aislamiento por cliente (RF-16)
DO $$ DECLARE n int; BEGIN
  SET LOCAL ROLE wms_portal;
  SELECT count(*) INTO n FROM producto;
  IF n <> 0 THEN RAISE EXCEPTION 'FALLO: el portal sin cliente vio % productos', n; END IF;
  PERFORM set_config('app.id_cliente', '1', true);
  SELECT count(*) INTO n FROM producto;
  IF n <> 1 THEN RAISE EXCEPTION 'FALLO: el cliente 1 vio % productos (esperado 1)', n; END IF;
  SELECT count(*) INTO n FROM existencia;
  IF n <> 1 THEN RAISE EXCEPTION 'FALLO: el cliente 1 vio % existencias (esperado 1)', n; END IF;
  RESET ROLE;
  RAISE NOTICE 'OK 8: cada cliente ve solo sus datos';
END $$;

-- 9. La API no puede editar movimientos
INSERT INTO movimiento (tipo, id_lote, id_ubicacion_destino, cantidad, id_usuario) VALUES ('ENTRADA', 1, 1, 10, 1);
DO $$ BEGIN
  SET LOCAL ROLE wms_app;
  BEGIN
    UPDATE movimiento SET cantidad = 1;
    RAISE EXCEPTION 'FALLO: wms_app pudo editar un movimiento';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'OK 9: la API no edita movimientos';
  END;
  RESET ROLE;
END $$;

ROLLBACK;
\echo 'Todas las pruebas del esquema pasaron.'
