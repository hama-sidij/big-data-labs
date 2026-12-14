# Big Data Labs — Hadoop, Hive et Spark avec Docker

Travaux pratiques Big Data (ISGA) réalisés sur un cluster Hadoop local sous Docker : un environnement reproductible, et des scripts qui exécutent chaque TP de bout en bout en enregistrant les résultats.

| Dossier | Contenu |
|---|---|
| [`environment/`](environment) | Cluster Docker : HDFS, YARN, Hive Metastore, HiveServer2 |
| [`hive-tp/`](hive-tp) | TP Hive : tables internes et externes, HiveQL, jobs MapReduce, `DROP TABLE` |
| [`spark-tp/`](spark-tp) | TP Spark SQL : JSON imbriqué, `explode`, nettoyage, Spark SQL, Parquet |

![Architecture du cluster](docs/architecture.png)

## Environnement

| Service | Image | Rôle |
|---|---|---|
| namenode, datanode | `ghcr.io/apache/hadoop:3.5.0` | HDFS |
| resourcemanager, nodemanager | `ghcr.io/apache/hadoop:3.5.0` | YARN |
| hive-metastore, hive4 | `apache/hive:4.0.0` | Metastore et HiveServer2 |
| spark (lancé à la demande) | `apache/spark:3.5.6` | spark-shell en mode local |

```bash
cd environment
docker compose up -d
docker ps        # 6 conteneurs "Up"
```

Interfaces : HDFS sur `http://localhost:9870`, YARN sur `http://localhost:8088`, HiveServer2 sur `localhost:10000`.

![Requête Spark SQL et son résultat](docs/spark-sql.png)

## TP Hive — tables internes et externes

Création d'une base, d'une table interne (`vol1`) et d'une table externe (`vol2`) sur un fichier de vols aériens, requêtes analytiques, observation des jobs MapReduce, puis expérience `DROP TABLE`.

```bash
cd hive-tp
./run_hive_tp.sh          # résultats dans results.txt
```

**Ce que montre le TP :**
- `CREATE TABLE` n'écrit que le schéma dans le Metastore ; `LOAD DATA` copie le fichier sans job MapReduce.
- Une table externe lit directement tout fichier déposé dans son dossier HDFS (`hdfs dfs -put`).
- `SELECT *` s'exécute sans job, alors qu'un `GROUP BY` lance un job MapReduce (1 mapper, 1 reducer).
- Après `DROP TABLE`, les données de la table interne sont supprimées, celles de la table externe restent.

Adaptations pour Hive 4 : connexion par `beeline`, moteur MapReduce activé par session (`SET hive.execution.engine=mr`), et transformation automatique des tables internes en externes désactivée dans `hive-site.xml`.

## TP Spark SQL — du JSON imbriqué à une table

Lecture d'un fichier JSON écrit sur plusieurs lignes, aplatissement avec `explode`, nettoyage de données irrégulières, requêtes Spark SQL et sauvegarde en Parquet et en JSON.

```bash
cd spark-tp
./run_spark_tp.sh         # résultats dans results.txt
```

**Ce que montre le TP :**
- Une lecture ligne par ligne d'un JSON multi-lignes donne une seule colonne `_corrupt_record` ; `wholeTextFiles` (ou `multiLine`) corrige le problème.
- `explode` passe de 1 ligne à 3 employés, puis à 13 couples (employé, technologie).
- Sans mise en minuscules, `Node` et `node` sont comptés séparément : la requête « technologies connues par au moins 2 employés » oublie node.
- Spark écrit un dossier (`part-*.parquet` + `_SUCCESS`) et du JSON au format JSON Lines.

## Technologies

Hadoop (HDFS, YARN, MapReduce) · Hive 4 · HiveQL · Spark 3.5 · Scala · Docker · Bash

## Auteur

Sidi Ould Jekani Hama — étudiant à l'ISGA
