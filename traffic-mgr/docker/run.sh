#!/usr/bin/env bash
# Start Oracle AI Database 26ai Free with archive logging and data mount
docker run -d --name tm-oracle \
  -p 1521:1521 \
  -e ORACLE_PWD='ChangeMe_123' \
  -e ENABLE_ARCHIVELOG=true \
  -v tm-oradata:/opt/oracle/oradata \
  -v "$PWD/data":/opt/oracle/tmdata \
  container-registry.oracle.com/database/free:latest

echo "Waiting for database..."
docker logs -f tm-oracle | grep -m1 "DATABASE IS READY TO USE"
echo "Ready."
