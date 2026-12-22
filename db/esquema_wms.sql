-- WMS-21 · Modelo físico · PostgreSQL 16
-- Caso de estudio para práctica. Ejecutar con el rol dueño del esquema (wms_owner).
-- Zona horaria de la base de datos: ALTER DATABASE <nombre> SET timezone TO 'America/Bogota';

CREATE SCHEMA wms;
SET search_path TO wms;

-- ===== Maestros y seguridad =====

CREATE TABLE cliente (
  id_cliente      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nit             varchar(15)  NOT NULL UNIQUE,
  razon_social    varchar(150) NOT NULL,
  correo_contacto varchar(120) NOT NULL,
  activo          boolean      NOT NULL DEFAULT true,
  creado_en       timestamptz  NOT NULL DEFAULT now()
);

CREATE TABLE usuario (
  id_usuario      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente      integer REFERENCES cliente (id_cliente),
  nombre          varchar(100) NOT NULL,
  correo          varchar(120) NOT NULL UNIQUE,
  hash_contrasena varchar(255) NOT NULL,
  rol             varchar(15)  NOT NULL
                  CHECK (rol IN ('ADMINISTRADOR', 'COORDINADOR', 'AUXILIAR', 'CONSULTA')),
  activo          boolean      NOT NULL DEFAULT true,
  ultimo_acceso   timestamptz,
  creado_en       timestamptz  NOT NULL DEFAULT now(),
  CONSTRAINT ck_usuario_cliente_solo_consulta CHECK (id_cliente IS NULL OR rol = 'CONSULTA')
);

CREATE TABLE autorizacion_datos (
  id_autorizacion integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_usuario      integer     NOT NULL REFERENCES usuario (id_usuario),
  version_aviso   varchar(10) NOT NULL,
  aceptado_en     timestamptz NOT NULL DEFAULT now(),
  ip_origen       inet        NOT NULL,
  UNIQUE (id_usuario, version_aviso)
);

CREATE TABLE producto (
  id_producto   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente    integer       NOT NULL REFERENCES cliente (id_cliente),
  codigo        varchar(30)   NOT NULL,
  codigo_barras varchar(50),
  descripcion   varchar(200)  NOT NULL,
  unidad_medida varchar(10)   NOT NULL,
  stock_minimo  numeric(12,2) NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
  activo        boolean       NOT NULL DEFAULT true,
  UNIQUE (id_cliente, codigo),
  UNIQUE (id_cliente, codigo_barras)
);

CREATE TABLE ubicacion (
  id_ubicacion integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  zona         varchar(5) NOT NULL,
  pasillo      varchar(5) NOT NULL,
  estante      varchar(5) NOT NULL,
  nivel        varchar(5) NOT NULL,
  en_conteo    boolean    NOT NULL DEFAULT false,
  activa       boolean    NOT NULL DEFAULT true,
  UNIQUE (zona, pasillo, estante, nivel)
);

-- ===== Inventario =====

CREATE TABLE lote (
  id_lote           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_producto       integer     NOT NULL REFERENCES producto (id_producto),
  numero_lote       varchar(30) NOT NULL,
  fecha_vencimiento date        NOT NULL,
  UNIQUE (id_producto, numero_lote)
);

CREATE TABLE existencia (
  id_lote        integer       NOT NULL REFERENCES lote (id_lote),
  id_ubicacion   integer       NOT NULL REFERENCES ubicacion (id_ubicacion),
  cantidad       numeric(12,2) NOT NULL CHECK (cantidad >= 0),
  actualizada_en timestamptz   NOT NULL DEFAULT now(),
  PRIMARY KEY (id_lote, id_ubicacion)
);

CREATE TABLE movimiento (
  id_movimiento        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tipo                 varchar(10)   NOT NULL
                       CHECK (tipo IN ('ENTRADA', 'SALIDA', 'TRASLADO', 'AJUSTE')),
  id_lote              integer       NOT NULL REFERENCES lote (id_lote),
  id_ubicacion_origen  integer       REFERENCES ubicacion (id_ubicacion),
  id_ubicacion_destino integer       REFERENCES ubicacion (id_ubicacion),
  cantidad             numeric(12,2) NOT NULL CHECK (cantidad > 0),
  motivo               varchar(200),
  id_usuario           integer       NOT NULL REFERENCES usuario (id_usuario),
  fecha_hora           timestamptz   NOT NULL DEFAULT now(),
  documento_tipo       varchar(15),
  documento_id         bigint,
  CONSTRAINT ck_movimiento_ubicaciones CHECK (
       (tipo = 'ENTRADA'  AND id_ubicacion_origen IS NULL     AND id_ubicacion_destino IS NOT NULL)
    OR (tipo = 'SALIDA'   AND id_ubicacion_origen IS NOT NULL AND id_ubicacion_destino IS NULL)
    OR (tipo = 'TRASLADO' AND id_ubicacion_origen IS NOT NULL AND id_ubicacion_destino IS NOT NULL
                          AND id_ubicacion_origen <> id_ubicacion_destino)
    OR (tipo = 'AJUSTE'   AND (id_ubicacion_origen IS NULL) <> (id_ubicacion_destino IS NULL))
  ),
  CONSTRAINT ck_movimiento_motivo_ajuste CHECK (
    tipo <> 'AJUSTE' OR (motivo IS NOT NULL AND length(trim(motivo)) > 0)
  )
);

-- ===== Recepción =====

CREATE TABLE aviso_llegada (
  id_aviso       integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente     integer     NOT NULL REFERENCES cliente (id_cliente),
  numero_aviso   varchar(30) NOT NULL,
  fecha_esperada date        NOT NULL,
  creado_en      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id_cliente, numero_aviso)
);

CREATE TABLE linea_aviso (
  id_aviso          integer       NOT NULL REFERENCES aviso_llegada (id_aviso) ON DELETE CASCADE,
  id_producto       integer       NOT NULL REFERENCES producto (id_producto),
  cantidad_esperada numeric(12,2) NOT NULL CHECK (cantidad_esperada > 0),
  PRIMARY KEY (id_aviso, id_producto)
);

CREATE TABLE recepcion (
  id_recepcion   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_aviso       integer     NOT NULL REFERENCES aviso_llegada (id_aviso),
  id_coordinador integer     NOT NULL REFERENCES usuario (id_usuario),
  estado         varchar(12) NOT NULL DEFAULT 'ABIERTA' CHECK (estado IN ('ABIERTA', 'CONFIRMADA')),
  abierta_en     timestamptz NOT NULL DEFAULT now(),
  confirmada_en  timestamptz,
  CONSTRAINT ck_recepcion_confirmada CHECK ((estado = 'CONFIRMADA') = (confirmada_en IS NOT NULL))
);

CREATE TABLE linea_recepcion (
  id_linea_recepcion integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_recepcion       integer       NOT NULL REFERENCES recepcion (id_recepcion) ON DELETE CASCADE,
  id_lote            integer       NOT NULL REFERENCES lote (id_lote),
  id_ubicacion       integer       NOT NULL REFERENCES ubicacion (id_ubicacion),
  cantidad_recibida  numeric(12,2) NOT NULL CHECK (cantidad_recibida > 0)
);

-- ===== Despacho =====

CREATE TABLE pedido (
  id_pedido      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente     integer     NOT NULL REFERENCES cliente (id_cliente),
  numero_pedido  varchar(30) NOT NULL,
  origen         varchar(8)  NOT NULL CHECK (origen IN ('DIGITADO', 'EXCEL')),
  estado         varchar(16) NOT NULL DEFAULT 'REGISTRADO'
                 CHECK (estado IN ('REGISTRADO', 'EN_ALISTAMIENTO', 'DESPACHADO')),
  id_coordinador integer     NOT NULL REFERENCES usuario (id_usuario),
  creado_en      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id_cliente, numero_pedido)
);

CREATE TABLE linea_pedido (
  id_linea_pedido integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_pedido       integer       NOT NULL REFERENCES pedido (id_pedido) ON DELETE CASCADE,
  id_producto     integer       NOT NULL REFERENCES producto (id_producto),
  cantidad        numeric(12,2) NOT NULL CHECK (cantidad > 0),
  UNIQUE (id_pedido, id_producto)
);

CREATE TABLE orden_alistamiento (
  id_orden    integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_pedido   integer     NOT NULL UNIQUE REFERENCES pedido (id_pedido),
  estado      varchar(16) NOT NULL DEFAULT 'GENERADA'
              CHECK (estado IN ('GENERADA', 'EN_VERIFICACION', 'CERRADA')),
  generada_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE linea_alistamiento (
  id_linea_alistamiento integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_orden              integer       NOT NULL REFERENCES orden_alistamiento (id_orden) ON DELETE CASCADE,
  id_linea_pedido       integer       NOT NULL REFERENCES linea_pedido (id_linea_pedido),
  id_lote               integer       NOT NULL REFERENCES lote (id_lote),
  id_ubicacion          integer       NOT NULL REFERENCES ubicacion (id_ubicacion),
  cantidad_sugerida     numeric(12,2) NOT NULL CHECK (cantidad_sugerida > 0),
  cantidad_verificada   numeric(12,2) NOT NULL DEFAULT 0 CHECK (cantidad_verificada >= 0)
);

CREATE TABLE despacho (
  id_despacho     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_orden        integer     NOT NULL UNIQUE REFERENCES orden_alistamiento (id_orden),
  numero_remision varchar(20) NOT NULL UNIQUE,
  cerrado_por     integer     NOT NULL REFERENCES usuario (id_usuario),
  cerrado_en      timestamptz NOT NULL DEFAULT now()
);

-- ===== Conteo, alertas, bitácora e importación =====

CREATE TABLE conteo_ciclico (
  id_conteo      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_responsable integer     NOT NULL REFERENCES usuario (id_usuario),
  estado         varchar(8)  NOT NULL DEFAULT 'ABIERTO' CHECK (estado IN ('ABIERTO', 'CERRADO')),
  iniciado_en    timestamptz NOT NULL DEFAULT now(),
  cerrado_en     timestamptz,
  CONSTRAINT ck_conteo_cerrado CHECK ((estado = 'CERRADO') = (cerrado_en IS NOT NULL))
);

CREATE TABLE linea_conteo (
  id_linea_conteo  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_conteo        integer       NOT NULL REFERENCES conteo_ciclico (id_conteo) ON DELETE CASCADE,
  id_ubicacion     integer       NOT NULL REFERENCES ubicacion (id_ubicacion),
  id_lote          integer       NOT NULL REFERENCES lote (id_lote),
  cantidad_sistema numeric(12,2) NOT NULL CHECK (cantidad_sistema >= 0),
  cantidad_contada numeric(12,2) CHECK (cantidad_contada >= 0),
  UNIQUE (id_conteo, id_ubicacion, id_lote)
);

CREATE TABLE alerta (
  id_alerta   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tipo        varchar(12) NOT NULL CHECK (tipo IN ('STOCK_MINIMO', 'VENCIMIENTO')),
  id_producto integer     NOT NULL REFERENCES producto (id_producto),
  id_lote     integer     REFERENCES lote (id_lote),
  generada_en timestamptz NOT NULL DEFAULT now(),
  activa      boolean     NOT NULL DEFAULT true,
  CONSTRAINT ck_alerta_lote CHECK ((tipo = 'VENCIMIENTO') = (id_lote IS NOT NULL))
);

CREATE TABLE bitacora (
  id_bitacora bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_usuario  integer     NOT NULL REFERENCES usuario (id_usuario),
  fecha_hora  timestamptz NOT NULL DEFAULT now(),
  accion      varchar(40) NOT NULL,
  entidad     varchar(40) NOT NULL,
  id_entidad  bigint,
  detalle     jsonb
);

CREATE TABLE importacion_inventario (
  id_importacion integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_usuario     integer      NOT NULL REFERENCES usuario (id_usuario),
  nombre_archivo varchar(200) NOT NULL,
  importado_en   timestamptz  NOT NULL DEFAULT now(),
  filas_cargadas integer      NOT NULL DEFAULT 0 CHECK (filas_cargadas >= 0)
);

CREATE TABLE error_importacion (
  id_importacion integer      NOT NULL REFERENCES importacion_inventario (id_importacion) ON DELETE CASCADE,
  numero_fila    integer      NOT NULL CHECK (numero_fila > 0),
  motivo         varchar(300) NOT NULL,
  PRIMARY KEY (id_importacion, numero_fila)
);

-- ===== Índices (RNF-02) =====

CREATE INDEX ix_lote_fefo               ON lote (id_producto, fecha_vencimiento);
CREATE INDEX ix_existencia_ubicacion    ON existencia (id_ubicacion);
CREATE INDEX ix_movimiento_lote         ON movimiento (id_lote);
CREATE INDEX ix_movimiento_fecha        ON movimiento (fecha_hora);
CREATE INDEX ix_bitacora_usuario_fecha  ON bitacora (id_usuario, fecha_hora);
CREATE INDEX ix_alerta_activa           ON alerta (id_producto) WHERE activa;

-- ===== Vistas: lo que se calcula en vez de guardarse =====

CREATE VIEW v_diferencia_recepcion AS
SELECT r.id_recepcion,
       la.id_producto,
       la.cantidad_esperada,
       COALESCE(SUM(lr.cantidad_recibida), 0)                        AS cantidad_recibida,
       COALESCE(SUM(lr.cantidad_recibida), 0) - la.cantidad_esperada AS diferencia  -- negativo = faltante
FROM recepcion r
JOIN linea_aviso la          ON la.id_aviso = r.id_aviso
LEFT JOIN lote l             ON l.id_producto = la.id_producto
LEFT JOIN linea_recepcion lr ON lr.id_recepcion = r.id_recepcion AND lr.id_lote = l.id_lote
GROUP BY r.id_recepcion, la.id_producto, la.cantidad_esperada;

CREATE VIEW v_reporte_mensual AS
SELECT p.id_cliente,
       date_trunc('month', m.fecha_hora)                         AS mes,
       COALESCE(SUM(m.cantidad) FILTER (WHERE m.tipo = 'ENTRADA'), 0) AS entradas,
       COALESCE(SUM(m.cantidad) FILTER (WHERE m.tipo = 'SALIDA'), 0)  AS salidas,
       COUNT(*)                                                  AS movimientos
FROM movimiento m
JOIN lote l     ON l.id_lote = m.id_lote
JOIN producto p ON p.id_producto = l.id_producto
GROUP BY p.id_cliente, date_trunc('month', m.fecha_hora);

-- ===== Bitácora inalterable (RF-15) =====

CREATE FUNCTION fn_bitacora_inalterable() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'La bitácora no se puede modificar ni borrar';
END;
$$;

CREATE TRIGGER tg_bitacora_sin_cambios BEFORE UPDATE OR DELETE ON bitacora
  FOR EACH ROW EXECUTE FUNCTION fn_bitacora_inalterable();
CREATE TRIGGER tg_bitacora_sin_truncate BEFORE TRUNCATE ON bitacora
  FOR EACH STATEMENT EXECUTE FUNCTION fn_bitacora_inalterable();

-- ===== Roles de base de datos (RF-14, RF-16) =====
-- Las contraseñas de los roles se asignan fuera de este script.

CREATE ROLE wms_app      LOGIN;  -- la API: lee y escribe
CREATE ROLE wms_portal   LOGIN;  -- consultas de usuarios de clientes (HU-16)
CREATE ROLE wms_reportes LOGIN;  -- reporte mensual

GRANT USAGE ON SCHEMA wms TO wms_app, wms_portal, wms_reportes;

GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA wms TO wms_app;
REVOKE UPDATE ON bitacora, movimiento, autorizacion_datos FROM wms_app;
GRANT DELETE ON linea_recepcion, linea_pedido, linea_alistamiento, linea_conteo TO wms_app;

GRANT SELECT ON cliente, producto, lote, existencia, ubicacion TO wms_portal;
GRANT SELECT ON v_reporte_mensual TO wms_reportes;

-- ===== Aislamiento por cliente con seguridad a nivel de fila (RF-16) =====
-- Antes de cada consulta del portal, la API ejecuta: SET LOCAL app.id_cliente = '<id del cliente del usuario>';

ALTER TABLE cliente    ENABLE ROW LEVEL SECURITY;
ALTER TABLE producto   ENABLE ROW LEVEL SECURITY;
ALTER TABLE lote       ENABLE ROW LEVEL SECURITY;
ALTER TABLE existencia ENABLE ROW LEVEL SECURITY;

CREATE POLICY p_app ON cliente    TO wms_app USING (true) WITH CHECK (true);
CREATE POLICY p_app ON producto   TO wms_app USING (true) WITH CHECK (true);
CREATE POLICY p_app ON lote       TO wms_app USING (true) WITH CHECK (true);
CREATE POLICY p_app ON existencia TO wms_app USING (true) WITH CHECK (true);

CREATE POLICY p_portal ON cliente TO wms_portal
  USING (id_cliente = NULLIF(current_setting('app.id_cliente', true), '')::integer);
CREATE POLICY p_portal ON producto TO wms_portal
  USING (id_cliente = NULLIF(current_setting('app.id_cliente', true), '')::integer);
CREATE POLICY p_portal ON lote TO wms_portal
  USING (EXISTS (SELECT 1 FROM producto p WHERE p.id_producto = lote.id_producto));
CREATE POLICY p_portal ON existencia TO wms_portal
  USING (EXISTS (SELECT 1 FROM lote l WHERE l.id_lote = existencia.id_lote));
