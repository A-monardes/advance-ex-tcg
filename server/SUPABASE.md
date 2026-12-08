# Cuentas de jugadores (Supabase)

Las cuentas guardan en la nube los mazos propios, la campaña, las opciones y las
victorias/derrotas. Sin cuenta, el juego sigue guardando todo solo en el equipo.

## Puesta en marcha (una sola vez)

1. Crear una cuenta en https://supabase.com y un proyecto nuevo (por ejemplo
   `advance-ex-tcg`), en la región más cercana a los jugadores.
2. **Authentication → Providers → Email**: apagar **Confirm email**. El juego no pide
   correo: arma uno con el nombre del jugador sobre la casilla del juego
   (`advanceextcg+nombre@gmail.com`) y no se le manda nada. Tiene que ser un dominio que
   reciba correo de verdad: Supabase rechaza los que no tienen registros MX.
3. **SQL Editor → New query**: pegar `server/supabase.sql` entero y apretar **Run**.
   Se puede volver a correr cuando se actualice: no borra datos.
4. **Project Settings → API**: copiar la **Project URL** y la clave **anon public** y
   pasárselas a Claude para ponerlas en el juego.
   - La clave *anon* es pública por diseño (va dentro del juego); lo que protege los datos
     son las reglas del archivo SQL.
   - La clave **service_role** no se comparte con nadie ni va en el juego.

## Filtro de nombres

- 3 a 12 caracteres: letras, números y `_`.
- El servidor lo revisa al crear la cuenta (no se puede saltear modificando el juego) y el
  juego lo consulta antes, para mostrar el motivo.
- Las palabras prohibidas están en la tabla **banned_words** (Table Editor): se agregan o
  sacan filas sin tocar el juego.
  - `mode = any`: prohibida en cualquier parte del nombre.
  - `mode = edge`: solo si el nombre empieza con ella (palabras cortas que aparecen dentro
    de otras inocentes: "pedo" en "torpedo").
- Antes de comparar, el nombre se normaliza: minúsculas, sin `_`, números como letras
  (`4`→a, `0`→o, `1`→i, `3`→e, `5`→s, `7`→t, `8`→b) y sin letras repetidas
  (`fuuuck` → `fuck`).

## Qué se guarda

| Tabla | Contenido | Quién la lee | Quién la escribe |
|---|---|---|---|
| `profiles` | nombre de cada jugador | todos | solo el servidor, al crear la cuenta |
| `saves` | `decks`, `campaign`, `options` (un JSON cada uno) | su dueño | su dueño |
| `stats` | victorias, derrotas, empates | todos | su dueño |

Las estadísticas las informa el juego, así que por ahora se podrían falsear; para un
ladder competitivo hará falta que las valide un servidor.
