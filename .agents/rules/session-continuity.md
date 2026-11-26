---
trigger: always_on
---

# Session Continuity Protocol

Este repositorio mantiene continuidad entre sesiones (PC local y entorno Cloud) dentro de `.agents/context/`:

- `.agents/context/CURRENT_CONTEXT.md`: Estado vivo del proyecto, decisiones vigentes y próximos pasos.
- `.agents/context/plans/`: PDIs (`implementation_plan.md`) aprobados, nombrados como `YYYY-MM-DD_<tema>.md`.
- `.agents/context/sessions/`: Bitácoras resumidas por sesión, nombradas como `YYYY-MM-DD.md`.

## Reglas de Uso

1. **Al retomar trabajo o iniciar una conversación nueva:** Si el usuario pide continuar, retomar el hilo o pregunta en qué estábamos, lee `.agents/context/CURRENT_CONTEXT.md` (y la última sesión en `.agents/context/sessions/` si hace falta más detalle) antes de responder.
2. **Al cerrar o sincronizar una sesión** (cuando el usuario diga `/sync_context`, "guarda el contexto", "actualiza la bitácora" o similar):
   - Actualiza `.agents/context/CURRENT_CONTEXT.md` con el estado actual y próximos pasos.
   - Crea o actualiza la bitácora del día en `.agents/context/sessions/YYYY-MM-DD.md`.
   - Si se aprobó un PDI relevante en la sesión, guárdalo en `.agents/context/plans/YYYY-MM-DD_<tema>.md`.
   - Ofrece hacer `git commit` y `git push` para sincronizarlo con GitHub.
3. **Seguridad:** Nunca escribas tokens, claves API, contraseñas ni datos sensibles de clientes en los archivos de `.agents/context/`.
