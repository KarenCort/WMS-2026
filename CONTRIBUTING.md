# Cómo contribuir

Este repositorio sigue un flujo simple tipo GitHub Flow: `main` siempre está desplegable y todo cambio entra por pull request.

## 1. Crear la rama

Una rama por ticket de Jira, desde `main` actualizada:

```bash
git switch main
git pull
git switch -c feat/WMS-31-recepcion-con-diferencias
```

Formato: `tipo/WMS-<n>-descripcion-corta`, en minúscula y con guiones.

| Tipo | Para qué |
| --- | --- |
| `feat` | Funcionalidad nueva |
| `fix` | Corrección de un error |
| `docs` | Solo documentación |
| `test` | Solo pruebas |
| `refactor` | Cambio interno sin cambiar comportamiento |
| `chore` | Configuración, dependencias, estructura |
| `ci` | Integración continua |

## 2. Hacer commits legibles

```
tipo(WMS-<n>): qué cambia, en presente
```

Ejemplos:

```
feat(WMS-31): calcula la diferencia entre aviso y recepción
fix(WMS-31): no permite guardar recepción sin lote
docs(WMS-27): agrega CLAUDE.md del proyecto
```

- Un commit = un cambio con sentido. Nada de "cambios" o "arreglos varios".
- Si hace falta explicar el porqué, deja una línea en blanco y escríbelo debajo.

## 3. Abrir el pull request

```bash
git push -u origin feat/WMS-31-recepcion-con-diferencias
```

En GitHub, abre el PR hacia `main`:

- El **título** sigue el mismo formato que los commits; el CI lo valida.
- Llena la **plantilla** completa: qué cambia, ticket de Jira, cómo se probó y la lista de revisión.
- Si el PR no está listo, ábrelo como borrador (*Draft*).

## 4. Revisión

- El CI tiene que pasar: valida el título del PR y crea la base de datos y sus pruebas en un PostgreSQL limpio.
- Revisión propia con la lista de la plantilla, leyendo el diff completo en GitHub.
- Revisión de código con Claude Code (`/review`) o, desde WMS-35, con el subagente de revisión. Los hallazgos se responden en el PR: se corrigen o se explica por qué no.
- Cuando el revisor del proyecto (Andrés) deba ver el cambio, se le asigna como *reviewer*.

## 5. Fusionar

- Se fusiona con **Squash and merge**: un PR = un commit en `main` con el título del PR.
- Se borra la rama después de fusionar.
- Se mueve el ticket de Jira a "En revisión" o "Finalizada" y se pega el enlace del PR en el ticket.

## Reglas de `main`

- Requiere pull request para cualquier cambio.
- Requiere que pasen los chequeos `titulo-pr` y `esquema-bd`.
- No permite *force push* ni borrar la rama.
