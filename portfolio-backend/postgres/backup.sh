#!/bin/sh
# Copia nocturna de todas las bases del contenedor ko2-postgres.
#
# La lanza el cron de root en el servidor (crontab -l). Deja una carpeta por
# dia en /root/pg-backups y borra las de mas de 7 dias. Esas copias estan en el
# MISMO disco que la base, asi que por si solas no protegen de perder el
# servidor: el PC de casa se las trae con scp cuando esta encendido.
#
# Formato custom de pg_dump (-Fc): comprimido y restaurable tabla a tabla con
# pg_restore. Los roles y sus contrasenas (hasheadas) no van en pg_dump; van
# aparte en globals.sql, que hace falta para restaurar en un Postgres nuevo.
set -eu

DESTINO=/root/pg-backups
HOY=$(date +%F)
umask 077
mkdir -p "$DESTINO/$HOY"

docker exec ko2-postgres pg_dumpall -U postgres --globals-only > "$DESTINO/$HOY/globals.sql"

for base in $(docker exec ko2-postgres psql -U postgres -Atc \
    "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'"); do
  docker exec ko2-postgres pg_dump -U postgres -Fc "$base" > "$DESTINO/$HOY/$base.dump"
done

# Una copia vacia o a medias es peor que ninguna, porque parece buena. Si algun
# fichero sale de 0 bytes, el script falla y cron lo deja en el log.
find "$DESTINO/$HOY" -type f -size 0 | grep -q . && { echo "copia vacia en $DESTINO/$HOY" >&2; exit 1; }

find "$DESTINO" -mindepth 1 -maxdepth 1 -type d -mtime +7 -exec rm -rf {} +
