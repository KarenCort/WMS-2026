# WMS · WMSS

Sistema de gestión de bodega para WMSS: existencias por producto, lote, ubicación y cliente; recepciones validadas contra el aviso del cliente; despachos con orden FEFO y verificación por escaneo; bitácora inalterable.

Proyecto de pasantía SENA (Tecnología en Análisis y Desarrollo de Software) de Karen Valeria Cortés Baquero. Caso de estudio: el repositorio no contiene datos reales.

## Stack

TypeScript · NestJS · React (PWA) · PostgreSQL 16 · DigitalOcean. Las razones están en [ADR-001](docs/adr/ADR-001-arquitectura.md).

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `apps/api` | API REST (NestJS), un módulo por proceso de bodega |
| `apps/web` | Cliente web instalable en el celular |
| `db` | Esquema PostgreSQL y sus pruebas |
| `docs` | Decisiones de arquitectura y enlaces al diseño |

## Empezar

Lee [CLAUDE.md](CLAUDE.md) (contexto, reglas de negocio y comandos) y [CONTRIBUTING.md](CONTRIBUTING.md) (ramas, commits y pull requests).

## Estado

Diseño terminado; construcción en curso (enero–marzo de 2027).
