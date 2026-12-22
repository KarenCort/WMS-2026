# ADR-001 · Arquitectura y stack del WMS

- **Estado:** propuesto en WMS-22, para aprobación en la revisión de alcance (WMS-25)
- **Documento completo:** adjunto en el ticket WMS-22 de Jira

## Decisión

Monolito modular web: una sola aplicación en TypeScript (API NestJS y cliente React instalable como PWA) sobre PostgreSQL 16, desplegada en DigitalOcean (App Platform y base de datos administrada).

## Por qué esta y no las otras

1. Es la única que cabe en el plazo: una persona, unas 10 semanas efectivas. Microservicios y app nativa duplican el trabajo para el mismo resultado.
2. Cumple los requisitos no funcionales sin piezas extra: el navegador lee códigos con la cámara, un contenedor pequeño atiende 20 usuarios y la base administrada trae respaldos diarios.
3. Respeta el modelo de datos ya diseñado, que usa disparadores y seguridad a nivel de fila de PostgreSQL.
4. Todo el stack es software libre; el costo es solo la nube, unos USD 34 al mes.
5. TypeScript, React y PostgreSQL son comunes en el mercado colombiano, así que WMSS puede conseguir soporte después.

## Opciones descartadas

| Opción | Razón |
| --- | --- |
| Microservicios | 9 despliegues para 20 usuarios; multiplica el trabajo sin resolver ningún problema |
| App móvil nativa | Dos códigos (Android y web) y publicación en tienda |
| WMS comprado (SaaS) | La pasantía exige construir el software; no trae FEFO ni verificación por escaneo como los pidió WMSS |
| Python, Java o PHP en el backend | Obligan a un segundo lenguaje, porque el cliente web necesita JavaScript de todas formas |
| AWS o servidor propio | Más administración, o respaldos y parches a mano |

## Cuándo revisarla

Al cerrar el Sprint 7, si la curva de NestJS, la lectura con cámara o Prisma con políticas de fila dan problemas; y al terminar M6, si WMSS crece a otra bodega o a más de 50 usuarios.
