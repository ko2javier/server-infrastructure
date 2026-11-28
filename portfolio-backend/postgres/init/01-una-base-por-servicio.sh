#!/bin/sh
# Crea una base y un usuario por servicio. Lo ejecuta la imagen oficial de
# Postgres UNA sola vez: la primera vez que arranca con el volumen vacio. Con
# el volumen ya inicializado, este fichero no se vuelve a leer, asi que anadir
# un servicio despues es hacerlo a mano con psql (las mismas cuatro lineas).
#
# Por que una base por servicio y no una compartida, como era weatherdb en
# Aiven: si un servicio se ve comprometido, sus credenciales no abren los datos
# de los demas. REVOKE CONNECT ... FROM PUBLIC es lo que lo hace cierto -- sin
# el, cualquier usuario puede conectarse a cualquier base y listar sus tablas.
#
# Las contrasenas NO estan aqui: este repositorio es publico. Llegan como
# variables desde .env.postgres, que vive solo en el servidor.
set -eu

crear() {
  base="$1"; usuario="$2"; clave="$3"
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
       -v usuario="$usuario" -v clave="$clave" -v base="$base" <<'SQL'
CREATE ROLE :"usuario" LOGIN PASSWORD :'clave';
CREATE DATABASE :"base" OWNER :"usuario";
REVOKE CONNECT ON DATABASE :"base" FROM PUBLIC;
\c :"base"
-- citext: texto que compara sin distinguir mayusculas, como la collation de
-- MySQL que tenian estas tablas. Es "trusted" desde Postgres 13, pero se crea
-- aqui como superusuario para que ningun servicio dependa de ese detalle.
CREATE EXTENSION IF NOT EXISTS citext;
-- En Postgres 15+ el esquema public ya no deja crear tablas a cualquiera;
-- se lo damos al dueno de la base, que es el unico que debe hacerlo.
ALTER SCHEMA public OWNER TO :"usuario";
SQL
}

crear pharma       pharma_app       "$PHARMA_DB_PASSWORD"
crear auth         auth_app         "$AUTH_DB_PASSWORD"
crear currency     currency_app     "$CURRENCY_DB_PASSWORD"
crear kafka_events kafka_events_app "$KAFKA_EVENTS_DB_PASSWORD"
