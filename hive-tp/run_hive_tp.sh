#!/bin/bash
# Usage : ./run_hive_tp.sh  (le cluster de environment/ doit etre lance : docker compose up -d)
# TP Hive - Atelier 1 : exécute toutes les questions et enregistre les résultats
cd "$(dirname "$0")"
export PATH="$HOME/.orbstack/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"
LOG="results.txt"
exec > >(tee "$LOG") 2>&1

titre() { echo; echo "=================================================================="; echo "$1"; echo "=================================================================="; }
URL="jdbc:hive2://localhost:10000"
B()  { docker exec -i hive4 beeline -u "$URL/$1" --silent=false --showHeader=true --outputformat=table -e "$2" 2>&1 | grep -v -E "^SLF4J|Failed to create directory|No such file or directory$|^Beeline version|Transaction isolation|^Driver:|^Connected to|^Closing"; }
H()  { docker exec namenode hdfs dfs "$@" 2>&1 | grep -v WARN; }

titre "0. Démarrage de Docker, Hadoop et Hive"
orb start 2>/dev/null || true
docker start namenode datanode resourcemanager nodemanager >/dev/null
docker restart hive-metastore >/dev/null
sleep 20
docker restart hive4 >/dev/null
echo "Attente de HiveServer2..."
for i in $(seq 1 30); do
  docker exec hive4 beeline -u "$URL/" -e "select 1;" >/dev/null 2>&1 && break
  sleep 5
done
docker ps --format "{{.Names}}: {{.Status}}"

titre "0bis. Copie de vol.csv dans les conteneurs + nettoyage des essais précédents"
docker cp data/vol.csv hive4:/tmp/vol.csv
docker cp data/vol.csv namenode:/tmp/vol.csv
docker exec -u root hive4 chmod 644 /tmp/vol.csv
docker exec -u root namenode chmod 644 /tmp/vol.csv
B "" "CREATE DATABASE IF NOT EXISTS analyse; USE analyse; DROP TABLE IF EXISTS vol1; DROP TABLE IF EXISTS vol2; DROP TABLE IF EXISTS vol1_bak;" >/dev/null
H -rm -r -f -skipTrash /user/cloudera/hive/data/db >/dev/null
echo "Fichier local (dans le conteneur hive4) :"; docker exec hive4 ls -l /tmp/vol.csv

titre "Q2. CREATE DATABASE analyse"
B "" "CREATE DATABASE IF NOT EXISTS analyse COMMENT 'TP vols aeriens';"

titre "Q3. Warehouse dans HDFS"
H -ls /opt/hive/data/warehouse

titre "Q4. SHOW DATABASES / USE / DESCRIBE DATABASE"
B "" "SHOW DATABASES; USE analyse; DESCRIBE DATABASE analyse;"

titre "Q5. CREATE TABLE vol1 (interne)"
B analyse "CREATE TABLE vol1 (year INT, month INT, day INT, fl STRING, dep STRING, arr STRING, distance INT) ROW FORMAT DELIMITED FIELDS TERMINATED BY '\073' STORED AS TEXTFILE;"
echo "--- Contenu de analyse.db après CREATE TABLE :"; H -ls /opt/hive/data/warehouse/analyse.db
echo "--- Contenu du dossier vol1 (vide) :"; H -ls /opt/hive/data/warehouse/analyse.db/vol1

titre "Q6. SHOW TABLES"
B analyse "SHOW TABLES;"

titre "Q7. DESCRIBE / DESCRIBE FORMATTED / SHOW CREATE TABLE vol1"
B analyse "DESCRIBE vol1; DESCRIBE FORMATTED vol1; SHOW CREATE TABLE vol1;"

titre "Q8. LOAD DATA LOCAL INPATH ... OVERWRITE INTO TABLE vol1"
B analyse "LOAD DATA LOCAL INPATH '/tmp/vol.csv' OVERWRITE INTO TABLE vol1;"
echo "--- Dossier vol1 dans HDFS :"; H -ls /opt/hive/data/warehouse/analyse.db/vol1
echo "--- Le fichier local existe-t-il toujours ?"; docker exec hive4 ls -l /tmp/vol.csv

titre "Q9. Premières requêtes (moteur MapReduce)"
echo ">>> SELECT * FROM vol1 LIMIT 10;"
B analyse "SET hive.execution.engine=mr; SELECT * FROM vol1 LIMIT 10;"
echo ">>> SELECT COUNT(*) FROM vol1;"
B analyse "SET hive.execution.engine=mr; SELECT COUNT(*) FROM vol1;"
echo ">>> SELECT year, dep, COUNT(fl) AS nb_vols FROM vol1 GROUP BY year, dep;"
B analyse "SET hive.execution.engine=mr; SELECT year, dep, COUNT(fl) AS nb_vols FROM vol1 GROUP BY year, dep;"

titre "Q10. Schema-on-read : distance IS NULL"
B analyse "SET hive.execution.engine=mr; SELECT COUNT(*) FROM vol1 WHERE distance IS NULL;"

titre "Q11. Création du dossier HDFS /user/cloudera/hive/data/db"
H -mkdir -p /user/cloudera/hive/data/db
H -chmod -R 777 /user/cloudera
H -ls /user/cloudera/hive/data

titre "Q12. CREATE EXTERNAL TABLE vol2"
B analyse "CREATE EXTERNAL TABLE vol2 (year INT, month INT, day INT, fl STRING, dep STRING, arr STRING, distance INT) ROW FORMAT DELIMITED FIELDS TERMINATED BY '\073' STORED AS TEXTFILE LOCATION '/user/cloudera/hive/data/db';"

titre "Q13. SELECT COUNT(*) FROM vol2 (table vide)"
B analyse "SET hive.execution.engine=mr; SELECT COUNT(*) FROM vol2;"

titre "Q14. hdfs dfs -put puis requêtes sur vol2"
H -put /tmp/vol.csv /user/cloudera/hive/data/db/
H -ls /user/cloudera/hive/data/db
B analyse "SET hive.execution.engine=mr; SELECT COUNT(*) FROM vol2;"
B analyse "SELECT * FROM vol2 WHERE dep = 'IAD' LIMIT 10;"

titre "Q15. LOAD DATA LOCAL sans OVERWRITE dans vol2"
B analyse "LOAD DATA LOCAL INPATH '/tmp/vol.csv' INTO TABLE vol2;"
H -ls /user/cloudera/hive/data/db
B analyse "SET hive.execution.engine=mr; SELECT COUNT(*) FROM vol2;"

titre "Q16. DESCRIBE FORMATTED vol2"
B analyse "DESCRIBE FORMATTED vol2;"

titre "Q17. Requête simple vs agrégation"
echo ">>> SELECT * FROM vol2;"
B analyse "SET hive.execution.engine=mr; SELECT * FROM vol2 LIMIT 5;"
echo ">>> SELECT year, dep, COUNT(fl) FROM vol1 GROUP BY year, dep;"
B analyse "SET hive.execution.engine=mr; SELECT year, dep, COUNT(fl) FROM vol1 GROUP BY year, dep;"

titre "Q18. Sauvegarde CTAS vol1_bak"
B analyse "SET hive.execution.engine=mr; CREATE TABLE vol1_bak AS SELECT * FROM vol1; SELECT COUNT(*) FROM vol1_bak;"

titre "Q19. DROP TABLE vol1 et vol2, puis observation de HDFS"
B analyse "DROP TABLE vol1; DROP TABLE vol2; SHOW TABLES;"
echo "--- /opt/hive/data/warehouse/analyse.db :"; H -ls /opt/hive/data/warehouse/analyse.db
echo "--- /user/cloudera/hive/data/db :"; H -ls /user/cloudera/hive/data/db
echo "--- Corbeille :"; H -ls /user/hive/.Trash; H -ls /user/cloudera/.Trash
echo "--- fs.trash.interval :"; docker exec namenode hdfs getconf -confKey fs.trash.interval 2>/dev/null

titre "FIN DU TP - résultats enregistrés dans $LOG"
