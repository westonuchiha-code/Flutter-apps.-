# pokeville_app

Pokéville standalone (`packages/pokeville`): the PC's Pokémon Box.

- **Android**: opens the XMB Frontend's `Pokeville` folder and syncs it with
  Cross-Save itself (`pokeville/` plus only the Pokémon game saves it found
  under `saves/retroarch`). It uses the XMB Frontend's GitHub sign-in when
  there is one.
- **Windows**: opens the PC menu's own folder (XMB Pokemon Box); the PC XMB
  Frontend does the syncing.

## When it syncs (Android)

Always a full two-way sync (cross_save's `AutoSync`; never two at once),
deletes included (PROTOCOL.md's delete rows: backed up first, held when a
folder looks missing or too much would go at once):

- **Opening Pokéville** (start, and coming back to it).
- **Closing it** (B out of Pokéville) and **going to the background**
  (`hidden`): what changed here is on the PC right away. Writes are temp
  files swapped in, so Android stopping the app mid-sync loses nothing.
- **Sync now** (and signing in).
