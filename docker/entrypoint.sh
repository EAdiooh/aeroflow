#!/bin/sh
# Runs AeroFlow as PUID:PGID (like linuxserver.io images) so converted files
# belong to the same user as Sonarr / Radarr. PUID=0 keeps root.
set -eu
PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
umask "${UMASK:-002}"

if [ "$PUID" = "0" ]; then
    exec "$@"
fi

mkdir -p "$AEROFLOW_DATA_DIR"
chown "$PUID:$PGID" "$AEROFLOW_DATA_DIR"
find "$AEROFLOW_DATA_DIR" -maxdepth 1 -exec chown "$PUID:$PGID" {} + 2>/dev/null || true

# Keep access to the GPU: join the groups that own /dev/dri (render/video).
groups="$PGID"
for dev in /dev/dri/renderD* /dev/dri/card*; do
    [ -e "$dev" ] || continue
    gid="$(stat -c %g "$dev")"
    case ",$groups," in *",$gid,"*) ;; *) groups="$groups,$gid" ;; esac
done

echo "aeroflow: utilisateur $PUID:$PGID, groupes $groups, umask $(umask)"
exec setpriv --reuid="$PUID" --regid="$PGID" --groups="$groups" --inh-caps=-all "$@"
