#!/bin/bash
# Usage : ./run_spark_tp.sh  (le cluster de environment/ doit etre lance : docker compose up -d)
# TP Spark SQL - Partie 1 : execute toutes les questions et enregistre les resultats
cd "$(dirname "$0")"
export PATH="$HOME/.orbstack/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"
LOG="results.txt"
exec > >(tee "$LOG") 2>&1
titre() { echo; echo "=================================================================="; echo "$1"; echo "=================================================================="; }
H() { docker exec namenode hdfs dfs "$@" 2>&1 | grep -v WARN; }

titre "0. Demarrage de Docker et de HDFS"
orb start 2>/dev/null || true
docker start namenode datanode >/dev/null
docker exec namenode hdfs dfsadmin -safemode wait 2>&1 | grep -v WARN
docker ps --format "{{.Names}}: {{.Status}}" | grep -E "namenode|datanode"

titre "Q0.1 Copie de employee.json dans HDFS"
docker cp data/employee.json namenode:/tmp/employee.json
docker exec -u root namenode chmod 644 /tmp/employee.json
echo "$ hdfs dfs -mkdir -p /user/cloudera/tp_spark"; H -mkdir -p /user/cloudera/tp_spark
echo "$ hdfs dfs -put employee.json /user/cloudera/tp_spark/"; H -put -f /tmp/employee.json /user/cloudera/tp_spark/
echo "$ hdfs dfs -ls /user/cloudera/tp_spark"; H -ls /user/cloudera/tp_spark

titre "Lancement de spark-shell (apache/spark:3.5.6) et execution de Q0.2 a B2"
docker run --rm --user root -e HADOOP_USER_NAME=spark --network hadoop-lab_default \
  -v "$PWD":/work apache/spark:3.5.6 \
  /opt/spark/bin/spark-shell --master "local[*]" -i /work/tp_spark.scala 2>&1 \
  | grep -v -E "WARN|Setting default log level|To adjust logging level|NativeCodeLoader"

titre "Q1.11 Ce que Spark a cree dans HDFS (hdfs dfs -ls)"
H -ls /user/cloudera/tp_spark/sortie/employes

titre "B2 Fichier JSON produit (hdfs dfs -cat)"
H -ls /user/cloudera/tp_spark/sortie/technologies_json
H -cat "/user/cloudera/tp_spark/sortie/technologies_json/part-*.json"

titre "FIN DU TP SPARK - resultats enregistres dans $LOG"
