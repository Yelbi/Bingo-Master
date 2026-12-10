#!/bin/sh
# Todo lo que hace falta para trabajar con Studio (Vinegar): Rojo y el puente MCP para Claude Code.
# Déjalo abierto en una terminal; se cierra con Ctrl+C.
#
# El puente "host" (el que abre el puerto 13469 para Studio) se arranca aquí y no desde Claude Code:
# Claude Code reinicia sus servidores MCP al arrancar, y si muere el host el puerto queda colgado y
# Studio se congela. Así los puentes de Claude Code siempre son clientes. El host vive lo que viva Studio.
cd "$(dirname "$0")" || exit 1

main=$$
instance="" # sandbox de flatpak del Studio abierto
while kill -0 "$main" 2>/dev/null; do
	pid=$(pgrep -f '^[^ ]*RobloxStudioBeta\.exe' | head -1) # sin espacios: no confunde a los WebView2
	now=""
	[ -n "$pid" ] && now=$(sed -n 's/^instance-id=//p' "/proc/$pid/root/.flatpak-info" 2>/dev/null)
	if [ -n "$instance" ] && [ "$instance" != "$now" ]; then
		# El Wine de un Studio cerrado sigue vivo (y el host con él): se cierra entero para que el
		# próximo Studio no herede un puerto colgado ni comparta el prefijo con otro wineserver.
		echo "dev.sh: Studio se cerró, cierro su Wine y el puente MCP"
		flatpak kill "$instance" 2>/dev/null
	fi
	instance=$now
	if [ -n "$pid" ] && ! ss -ltn | grep -q '127\.0\.0\.1:13469 '; then
		echo "dev.sh: Studio está abierto, arranco el puente MCP"
		# stdin = FIFO abierto en lectura/escritura: nunca da EOF, así el host no se cierra solo.
		setsid -f sh -c 'f=$(mktemp -u); mkfifo "$f"; exec <>"$f"; rm "$f"; exec "$HOME/.local/bin/rbxmcp" serve' \
			>/dev/null 2>&1
	fi
	sleep 3
done &

exec rojo serve
