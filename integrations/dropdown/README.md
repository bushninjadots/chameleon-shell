# Dropdown terminal + Cham fetch

The Command Deck and the installer's Super+` key call `dropdown.sh` here. A `~/.config/hypr/backends/dropdown.sh` of your
own (or a symlink to this one) goes first in the Command Deck:

- `dropdown.sh` — the kitty dropdown terminal (Super+` toggle, Super+Shift+` tall, `run CMD` for the Command Deck,
  `popout` = Ctrl+Shift+O in the dropdown). A kitty panel hung right under the bar strip (`TOP_PX`), with splits
  (Ctrl+Shift+\\ side by side, Ctrl+Shift+Enter stacked, Alt+arrows, Ctrl+Shift+Z zoom).
- `cham-fetch.py` — fastfetch with Cham, the desk pet, as an animated ASCII logo (he grins and fades into the Cheshire
  chameleon). The fish greeting runs it in every terminal:

```fish
function fish_greeting
    python3 -I ~/.config/hypr/backends/cham-fetch.py
end
```

For the greeting: `mkdir -p ~/.config/hypr/backends; ln -s $PWD/integrations/dropdown/cham-fetch.py ~/.config/hypr/backends/`.
