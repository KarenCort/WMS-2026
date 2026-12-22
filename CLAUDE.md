# CLAUDE.md · WMS de WMSS

Guía para quien trabaje en este repositorio, persona o Claude Code. Léela completa antes del primer cambio.

## Qué es

Sistema de gestión de bodega (WMS) para WMSS. Reemplaza un Excel compartido y remisiones en papel: controla existencias por **producto, lote, ubicación y cliente**, valida cada recepción contra el aviso de llegada del cliente y cada despacho contra su pedido.

- Usuarios: administrador, coordinadora de bodega, jefe de operaciones, auxiliares (desde el celular, en el pasillo), área administrativa. Hasta 20 simultáneos.
- Proyecto de pasantía SENA (Tecnología en Análisis y Desarrollo de Software). Caso de estudio: **no hay datos reales en este repositorio y no deben subirse nunca**.

## Estado actual

| Parte | Estado | Ticket |
| --- | --- | --- |
| Requisitos, diseño UML, modelo de datos, ADR | Terminado (fuera del repo, ver `docs/`) | WMS-14 a WMS-25 |
| Esquema de base de datos `db/esquema_wms.sql` | Terminado y probado en CI | WMS-21 |
| Repositorio, ramas, flujo de PR, CI | Terminado | WMS-28 |
| API (`apps/api`) | Por construir | WMS-30, WMS-31 |
| Cliente web (`apps/web`) | Por construir | WMS-34 |

Actualiza esta tabla en el mismo PR que cambie el estado.

## Stack (decidido en ADR-001, `docs/adr/ADR-001-arquitectura.md`)

- **Monolito modular**: un repositorio, un despliegue. No proponer microservicios ni app nativa.
- API: **NestJS** sobre **Node.js 22**, en **TypeScript** estricto.
- Cliente: **React + Vite**, app web progresiva (PWA) usable en 360 px de ancho.
- Base de datos: **PostgreSQL 16**. Acceso con **Prisma**; SQL propio para disparadores y políticas de fila.
- Lectura de códigos: ZXing en el navegador. PDF: pdfmake. Excel: ExcelJS.
- Pruebas: Vitest (unitarias) y Playwright (punta a punta).
- Despliegue: DigitalOcean App Platform + PostgreSQL administrado.

Agregar una dependencia nueva exige explicar en el PR para qué sirve y su licencia (solo MIT, Apache 2.0, BSD o PostgreSQL License).

## Estructura

```
apps/api/        API NestJS: un módulo por módulo de negocio
apps/web/        Cliente React (PWA)
db/              esquema_wms.sql (fuente de verdad del modelo) y pruebas/
docs/            ADR y enlaces a la documentación de diseño
.github/         plantilla de PR y CI
```

Módulos de la API (uno por carpeta en `apps/api/src/`): `seguridad`, `maestros`, `recepcion`, `despacho`, `inventario`, `alertas`, `bitacora`, `importacion`, `reportes`. Un módulo no lee las tablas de otro: le pide al servicio del otro módulo.

## Comandos

Base de datos (funciona hoy, requiere PostgreSQL 16 local o Docker):

```bash
docker run -d --name wms-pg -e POSTGRES_PASSWORD=dev -p 5432:5432 postgres:16
psql "postgresql://postgres:dev@localhost:5432/postgres" -v ON_ERROR_STOP=1 -f db/esquema_wms.sql
psql "postgresql://postgres:dev@localhost:5432/postgres" -v ON_ERROR_STOP=1 -f db/pruebas/pruebas_esquema.sql
```

Aplicación (se crean en WMS-30 y WMS-31; cuando existan, documéntalos aquí con su salida esperada): `npm install`, `npm run dev`, `npm test`, `npm run lint`.

## Reglas de negocio que el código nunca puede romper

1. **Las existencias solo cambian con un movimiento.** Nunca `UPDATE existencia` suelto: se inserta un `movimiento` (ENTRADA, SALIDA, TRASLADO o AJUSTE) y se actualiza `existencia` **en la misma transacción**, junto con su registro en `bitacora`.
2. **Los movimientos y la bitácora no se editan ni se borran.** Un error se corrige con un AJUSTE nuevo, con motivo. La base de datos ya lo impide; no intentes saltarlo.
3. **Ajuste sin motivo no existe.** Y solo lo hacen jefe de operaciones o administrador; el auxiliar no.
4. **FEFO**: la orden de alistamiento sugiere primero el lote con `fecha_vencimiento` más próxima; una línea de pedido puede repartirse en varios lotes.
5. **El despacho no se cierra** si lo escaneado no coincide con la orden (producto y cantidad). Las existencias se descuentan al cerrar, no al alistar.
6. **La recepción se confirma aunque haya diferencias**, y la diferencia queda visible (vista `v_diferencia_recepcion`). Lote y vencimiento son obligatorios.
7. **Aislamiento por cliente**: un usuario de cliente solo ve sus datos. Las consultas del portal corren con el rol `wms_portal` y `SET LOCAL app.id_cliente`, tomado de la sesión, nunca de la petición.
8. Contraseñas solo con bcrypt. Sesión de 30 minutos de inactividad. Ningún dato personal fuera de nombre y correo.

## Base de datos

- `db/esquema_wms.sql` es la fuente de verdad. Si cambias el modelo, cambia ese archivo, agrega la prueba en `db/pruebas/` y actualiza el diccionario de datos (WMS-21) en el mismo PR.
- Nombres en español y `snake_case`; tablas en singular (`lote`, `linea_pedido`).
- No guardes lo que se puede calcular (3FN). Las dos excepciones aceptadas están documentadas: `existencia.cantidad` y `linea_conteo.cantidad_sistema`.
- La app se conecta como `wms_app`; nunca como superusuario.

## Convenciones de código

- Dominio en español (`Recepcion`, `confirmarRecepcion`, `stockMinimo`); términos técnicos en inglés cuando son estándar (`controller`, `service`, `dto`).
- TypeScript: clases y tipos en PascalCase, variables y funciones en camelCase, sin `any`.
- Los enums del dominio (TipoMovimiento, Rol, estados) se definen una vez y los comparten API y cliente.
- Cada regla de negocio de la lista de arriba tiene al menos una prueba que falla si se rompe.

## Flujo de trabajo con git

Detalle en `CONTRIBUTING.md`. Lo esencial:

- `main` está protegida: solo entra por pull request con el CI en verde.
- Una rama por ticket: `tipo/WMS-<n>-descripcion-corta` (ej. `feat/WMS-31-recepcion-con-diferencias`).
- Commits y títulos de PR: `tipo(WMS-<n>): qué cambia`, en presente y minúscula. Tipos: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `ci`.
- El PR usa la plantilla y enlaza el ticket de Jira. Se fusiona con *squash*.

## Definición de terminado

Un ticket está terminado cuando: cumple sus criterios de aceptación en Jira, tiene pruebas, el CI pasa, este archivo y la documentación quedaron al día y el PR está fusionado en `main`.

## Qué no hacer

- No subir datos reales de WMSS, archivos `.env`, contraseñas ni el Excel de inventario.
- No cambiar el stack ni la arquitectura sin un ADR nuevo en `docs/adr/`.
- No desactivar disparadores, políticas de fila ni pruebas para que algo pase.
- No guardar el repositorio en OneDrive ni carpetas sincronizadas: disco local y GitHub.

## Dónde está lo demás

Requisitos, historias, casos de uso, diagramas UML, modelo de datos, ADR, propuesta técnica y acta de alcance: ver `docs/README.md`. Tablero del proyecto: Jira, proyecto **WMS**.
